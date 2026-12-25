import Foundation
import IOKit

public enum ClosedLidMode: String, Codable, CaseIterable {
  case off, curtain
  case hour = "1h"
  case twoHours = "2h"
  case fourHours = "4h"
  public var seconds: Int? {
    switch self {
    case .off, .curtain: return nil
    case .hour: return 3600
    case .twoHours: return 7200
    case .fourHours: return 14400
    }
  }
  public init?(argument: String) {
    self.init(rawValue: argument == "always" ? "curtain" : argument)
  }
}

public enum Lid {
  public static let label = "dev.agentcurtain.clamshell-helper"
  public static let socketPath = "/var/run/dev.agentcurtain.clamshell.sock"
  public static let directory = "/Library/Application Support/AgentCurtain"
  public static let binary = "agent-curtain-clamshell-helper"
  public static let plist = "/Library/LaunchDaemons/" + label + ".plist"
  public static let stateFile = directory + "/lease-state.json"
  public static let app = "/Applications/AgentCurtain.app"
  public static let executable = app + "/Contents/MacOS/AgentCurtain"
  public static let version = "0.5.0"
  public static var uptime: UInt64 { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) }

  public static func property(_ key: String) -> Bool? {
    let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
    guard root != 0 else { return nil }
    defer { IOObjectRelease(root) }
    return IORegistryEntryCreateCFProperty(root, key as CFString, kCFAllocatorDefault, 0)?
      .takeRetainedValue() as? Bool
  }

  public static func pause(closed: Bool, external: Bool) -> Bool { closed && !external }

  public static func shouldRemove(appPresent: Bool, clientPath: String?, clientPresent: Bool)
    -> Bool
  {
    if appPresent { return false }
    guard let path = clientPath, clientPresent else { return true }
    return path.split(separator: "/").contains { $0 == ".Trash" || $0 == ".Trashes" }
  }
}

public struct LeaseRequest: Codable {
  public enum Action: String, Codable { case acquire, release, guardPercent }
  public let action: Action
  public let id: UUID
  public let mode: ClosedLidMode
  public let guardPercent: Int
  public init(_ action: Action, id: UUID, mode: ClosedLidMode = .off, guardPercent: Int = 20) {
    self.action = action
    self.id = id
    self.mode = mode
    self.guardPercent = guardPercent
  }
}

public struct LeaseStatus: Codable, Equatable {
  public var active: Bool
  public var owned: Bool
  public var expires: UInt64?
  public var reason: String
  public var minutes: Int? {
    expires.map { Int(ceil(Double($0 - min($0, Lid.uptime)) / 60_000_000_000)) }
  }
  public init(
    _ reason: String = "inactive", active: Bool = false, owned: Bool = false, expires: UInt64? = nil
  ) {
    self.reason = reason
    self.active = active
    self.owned = owned
    self.expires = expires
  }
}

public struct PowerSnapshot: Equatable {
  public let disabled: Bool?
  public let fingerprint: String
  public let stamp: String
  public let explicit: Bool
  public init(disabled: Bool?, fingerprint: String, stamp: String, explicit: Bool = true) {
    self.explicit = explicit
    self.disabled = disabled
    self.fingerprint = fingerprint
    self.stamp = stamp
  }
}

public struct LeaseState: Codable {
  public fileprivate(set) var lease_id: UUID?
  public fileprivate(set) var owned_by_us = false
  public fileprivate(set) var baseline_non_sleep_settings_hash: String?
  public fileprivate(set) var file_stamp: String?
  public fileprivate(set) var explicit_setting: Bool?
  public fileprivate(set) var expires_at_uptime_ns: UInt64?
  public fileprivate(set) var low_battery_guard_percent = 20
  public fileprivate(set) var yield_reason: String?
  public var helper_version = Lid.version
  public init() {}
  public var status: LeaseStatus {
    LeaseStatus(
      yield_reason ?? (lease_id == nil ? "inactive" : "active"),
      active: lease_id != nil && (owned_by_us || yield_reason == "pre_existing_user_setting"),
      owned: owned_by_us, expires: expires_at_uptime_ns)
  }
}

// The caller serializes events. All reads and effects are injected, including durable writes.
// A pending acquisition is journaled before the first write. A failed restore leaves it armed.
public struct ClamshellLeaseStateMachine {
  public enum Failure: Error { case busy, invalid, notApplied }
  public enum Write {
    case enable, restore
    public var arguments: [String] { ["-a", "disablesleep", self == .enable ? "1" : "0"] }
  }
  public private(set) var state: LeaseState
  private let snapshot: () throws -> PowerSnapshot
  private let persist: (LeaseState) throws -> Void
  private let write: (Write) throws -> Void

  public init(
    state: LeaseState = LeaseState(), snapshot: @escaping () throws -> PowerSnapshot,
    persist: @escaping (LeaseState) throws -> Void, write: @escaping (Write) throws -> Void
  ) {
    self.state = state
    self.snapshot = snapshot
    self.persist = persist
    self.write = write
  }

  private mutating func commit(_ new: LeaseState) throws {
    try persist(new)
    state = new
  }

  public mutating func acquire(_ request: LeaseRequest, now: UInt64, battery: PowerReading) throws {
    guard state.lease_id == nil && !state.owned_by_us else { throw Failure.busy }
    guard request.action == .acquire, request.mode != .off, (0...100).contains(request.guardPercent)
    else { throw Failure.invalid }
    var next = LeaseState()
    next.low_battery_guard_percent = request.guardPercent
    if battery.triggersGuard(request.guardPercent) {
      next.yield_reason = "low_battery"
      try commit(next)
      return
    }
    next.lease_id = request.id
    next.expires_at_uptime_ns = request.mode.seconds.map { now + UInt64($0) * 1_000_000_000 }
    if try snapshot().disabled == true {
      next.yield_reason = "pre_existing_user_setting"
      try commit(next)
      return
    }
    next.owned_by_us = true
    try commit(next)
    // Self-write window: the serial event loop cannot observe our own rename until S0 is stored.
    try write(.enable)
    let baseline = try snapshot()
    guard baseline.disabled == true else { throw Failure.notApplied }
    next.baseline_non_sleep_settings_hash = baseline.fingerprint
    next.file_stamp = baseline.stamp
    next.explicit_setting = baseline.explicit
    try commit(next)
  }

  public mutating func observe() throws {
    guard state.owned_by_us, state.file_stamp != nil else { return }
    let sample = try snapshot()
    var next = state
    if sample.disabled != true || (state.explicit_setting == true && !sample.explicit) {
      next.yield_reason = "external_disabled"
    } else if sample.fingerprint != state.baseline_non_sleep_settings_hash {
      next.baseline_non_sleep_settings_hash = sample.fingerprint
      next.file_stamp = sample.stamp
      next.explicit_setting = sample.explicit
      try commit(next)
      return
    } else if sample.stamp != state.file_stamp {
      next.yield_reason = "external_reasserted"
    } else {
      return
    }
    next.owned_by_us = false
    next.expires_at_uptime_ns = nil
    try commit(next)
  }

  public mutating func updateGuard(_ percent: Int, id: UUID) throws {
    guard state.lease_id == id, (0...100).contains(percent) else { throw Failure.invalid }
    var next = state
    next.low_battery_guard_percent = percent
    try commit(next)
  }

  public mutating func tick(now: UInt64, battery: PowerReading) throws {
    guard let id = state.lease_id else { return }
    try observe()
    guard state.status.active else { return }
    if let expiry = state.expires_at_uptime_ns, now >= expiry {
      try release(id, reason: "expired")
    } else if battery.triggersGuard(state.low_battery_guard_percent) {
      try release(id, reason: "low_battery")
    }
  }

  public mutating func release(_ id: UUID, reason: String = "released") throws {
    guard state.lease_id == id else { return }
    // Catch an external write even if EOF arrived ahead of the file event.
    try observe()
    try finish(reason)
  }

  public mutating func recover() throws {
    if state.owned_by_us || state.lease_id != nil { try finish("recovered") }
  }

  private mutating func finish(_ reason: String) throws {
    if state.owned_by_us { try write(.restore) }
    var next = LeaseState()
    next.yield_reason = reason
    try commit(next)
  }
}
