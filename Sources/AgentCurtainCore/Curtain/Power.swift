import AppKit
import IOKit.ps

public struct PowerReading: Codable, Equatable {
  public enum Source: String, Codable { case ac, battery, unknown }
  public let source: Source
  public let percent: Int?

  public init(source: Source = .unknown, percent: Int? = nil) {
    self.source = source
    self.percent = percent
  }

  public func triggersGuard(_ threshold: Int) -> Bool {
    guard threshold > 0, source == .battery, let percent else { return false }
    return percent <= threshold
  }

  public static func current() -> Self {
    guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
      let provider = IOPSGetProvidingPowerSourceType(info)?.takeUnretainedValue()
    else { return Self() }
    let source: Source
    switch provider as String {
    case kIOPSACPowerValue: source = .ac
    case kIOPSBatteryPowerValue: source = .battery
    default: source = .unknown
    }
    if let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] {
      for item in sources {
        guard
          let data = IOPSGetPowerSourceDescription(info, item)?.takeUnretainedValue()
            as? [String: Any],
          data[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
          let current = data[kIOPSCurrentCapacityKey] as? Int,
          let max = data[kIOPSMaxCapacityKey] as? Int, max > 0, (0...max).contains(current)
        else { continue }
        return Self(source: source, percent: Int(100 * Double(current) / Double(max)))
      }
    }
    return Self(source: source)
  }
}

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
