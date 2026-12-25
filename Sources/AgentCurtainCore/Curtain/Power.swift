import AppKit
@_exported import LidCore

public struct DeviceStatus {
  public let power: PowerReading
  public let maximumFPS: Int?
  public let lowPower: Bool
  public init(power: PowerReading = PowerReading(), maximumFPS: Int? = nil, lowPower: Bool = false)
  {
    self.power = power
    self.maximumFPS = maximumFPS
    self.lowPower = lowPower
  }
  public static func current() -> Self {
    Self(
      power: .current(), maximumFPS: NSScreen.screens.first?.maximumFramesPerSecond,
      lowPower: ProcessInfo.processInfo.isLowPowerModeEnabled)
  }
}

public enum AwakeReason: String, Codable {
  case inactive, disabled, active, expired, unavailable
  case lowBattery = "low_battery"
  case locking = "lock_pending"
}

public enum IdleTarget: CaseIterable { case display, system }

public protocol AssertionDriver {
  func create(_ target: IdleTarget) -> UInt32?
  func release(_ id: UInt32) -> Bool
}

/// Both assertions must succeed. Retain any unreleased IDs so cleanup can retry.
public final class PairedAssertions: DisplaySleepPreventing {
  private let driver: AssertionDriver
  private var ids: [UInt32] = []
  public init(driver: AssertionDriver) { self.driver = driver }
  public var active: Bool { ids.count == IdleTarget.allCases.count }
  public var hasAssertions: Bool { !ids.isEmpty }

  public func acquire() {
    guard !active else { return }
    if hasAssertions { release() }
    guard !hasAssertions else { return }
    for target in IdleTarget.allCases {
      guard let id = driver.create(target) else {
        release()
        return
      }
      ids.append(id)
    }
  }

  public func release() {
    ids.removeAll { driver.release($0) }
  }
  deinit { release() }
}
