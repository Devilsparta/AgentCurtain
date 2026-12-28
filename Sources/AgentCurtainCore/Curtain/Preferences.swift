import Foundation

public enum MotionSpeed: String, Codable, CaseIterable {
  case still, slow, normal, brisk

  public var multiplier: Double {
    switch self {
    case .still: return 0
    case .slow: return 0.5
    case .normal: return 1
    case .brisk: return 1.5
    }
  }
}

public enum FrameRate: String, Codable, CaseIterable {
  case auto
  case promotion = "120"
  case smooth = "60"
  case balanced = "30"
  case efficient = "15"
  case `static`

  public func target(lowPower: Bool) -> Int {
    Int(rawValue) ?? (lowPower ? 30 : 60)
  }
}

public enum PowerMode: String, Codable {
  case curtain, timed, off
}

public enum PowerPreset: String, Codable, CaseIterable {
  case curtain
  case halfHour = "30m"
  case hour = "1h"
  case twoHours = "2h"
  case fourHours = "4h"
  case off

  public var minutes: Int? {
    switch self {
    case .halfHour: return 30
    case .hour: return 60
    case .twoHours: return 120
    case .fourHours: return 240
    case .curtain, .off: return nil
    }
  }
}

/// A single setting per request avoids overwriting unrelated preferences from a stale client.
public enum PreferenceChange: Codable, Equatable {
  case speed(MotionSpeed)
  case fps(FrameRate)
  case power(PowerPreset)
  case guardPercent(Int)
  case hudMode(PromptHUDMode)
  case hudStyle(PromptHUDStyle)
  case hudPosition(PromptHUDPosition)
  case notificationMode(NotificationHUDMode)
  case notificationPosition(PromptHUDPosition)
  case lid(ClosedLidMode)

  public func applying(to config: CurtainConfig) throws -> CurtainConfig {
    var next = config
    switch self {
    case .hudMode(let value): next.prompt_hud_mode = value
    case .hudStyle(let value): next.prompt_hud_style = value
    case .hudPosition(let value): next.prompt_hud_position = value
    case .notificationMode(let value): next.notification_hud_mode = value
    case .notificationPosition(let value): next.notification_hud_position = value
    case .lid(let value): next.closed_lid_mode = value
    case .speed(let value): next.motion_speed = value
    case .fps(let value): next.frame_rate = value
    case .power(let preset):
      next.power_mode = preset.minutes != nil ? .timed : (preset == .off ? .off : .curtain)
      next.keep_awake_while_active = preset != .off
      if let minutes = preset.minutes { next.keep_awake_minutes = minutes }
    case .guardPercent(let percent):
      next.low_battery_guard_percent = percent
    }
    return try next.validated()
  }
}

extension CurtainConfig {
  public var powerPreset: PowerPreset {
    switch power_mode {
    case .off: return .off
    case .curtain: return .curtain
    case .timed: return PowerPreset.allCases.first { $0.minutes == keep_awake_minutes } ?? .hour
    }
  }
}
