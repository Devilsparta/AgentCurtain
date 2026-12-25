import Foundation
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
