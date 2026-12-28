import Foundation

public struct CurtainConfig: Codable, Equatable {
  public private(set) var enabled: Bool
  public let additional: String?
  public let key: String?
  public var theme: Theme
  public var prompt_hud_mode = PromptHUDMode.redacted
  public var prompt_hud_style = PromptHUDStyle.pill
  public var prompt_hud_position = PromptHUDPosition.topRight
  public var notification_hud_mode = NotificationHUDMode.count
  public var notification_hud_position = PromptHUDPosition.topLeft
  public var closed_lid_mode = ClosedLidMode.off
  public internal(set) var keep_awake_while_active: Bool
  public internal(set) var motion_speed: MotionSpeed
  public internal(set) var frame_rate: FrameRate
  public internal(set) var power_mode: PowerMode
  public internal(set) var keep_awake_minutes: Int
  public internal(set) var low_battery_guard_percent: Int
  public init(
    enabled: Bool = true, additional: String? = nil, key: String? = nil, theme: Theme = .aurelia,
    keepAwake: Bool = true, motionSpeed: MotionSpeed = .normal, frameRate: FrameRate = .auto,
    powerMode: PowerMode? = nil, keepAwakeMinutes: Int = 60, guardPercent: Int = 20
  ) {
    self.theme = theme
    motion_speed = motionSpeed
    frame_rate = frameRate
    power_mode = powerMode ?? (keepAwake ? .curtain : .off)
    keep_awake_while_active = power_mode != .off
    keep_awake_minutes = keepAwakeMinutes
    low_battery_guard_percent = guardPercent
    self.key = key
    self.enabled = enabled
    self.additional = additional
  }
  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      enabled: try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? true,
      additional: try values.decodeIfPresent(String.self, forKey: .additional),
      key: try values.decodeIfPresent(String.self, forKey: .key),
      theme: try values.decodeIfPresent(Theme.self, forKey: .theme) ?? .aurelia,
      keepAwake: try values.decodeIfPresent(Bool.self, forKey: .keep_awake_while_active) ?? true,
      motionSpeed: try values.decodeIfPresent(MotionSpeed.self, forKey: .motion_speed) ?? .normal,
      frameRate: try values.decodeIfPresent(FrameRate.self, forKey: .frame_rate) ?? .auto,
      powerMode: try values.decodeIfPresent(PowerMode.self, forKey: .power_mode),
      keepAwakeMinutes: try values.decodeIfPresent(Int.self, forKey: .keep_awake_minutes) ?? 60,
      guardPercent: try values.decodeIfPresent(Int.self, forKey: .low_battery_guard_percent) ?? 20)
    prompt_hud_mode =
      try values.decodeIfPresent(PromptHUDMode.self, forKey: .prompt_hud_mode) ?? .redacted
    prompt_hud_style =
      try values.decodeIfPresent(PromptHUDStyle.self, forKey: .prompt_hud_style) ?? .pill
    prompt_hud_position =
      try values.decodeIfPresent(PromptHUDPosition.self, forKey: .prompt_hud_position) ?? .topRight
    notification_hud_mode =
      try values.decodeIfPresent(NotificationHUDMode.self, forKey: .notification_hud_mode) ?? .count
    notification_hud_position =
      try values.decodeIfPresent(PromptHUDPosition.self, forKey: .notification_hud_position)
      ?? .topLeft
    closed_lid_mode =
      try values.decodeIfPresent(ClosedLidMode.self, forKey: .closed_lid_mode) ?? .off
  }
  public var letters: [String] {
    [(key ?? "L").uppercased()] + (additional.map { [$0.uppercased()] } ?? [])
  }
  public func validated() throws -> Self {
    guard PowerPreset.allCases.contains(where: { $0.minutes == keep_awake_minutes }),
      (0...100).contains(low_battery_guard_percent)
    else {
      throw CurtainError(
        "invalid_power", "Expected 30, 60, 120 or 240 minutes and a guard from 0 to 100%.")
    }
    for key in [key, additional].compactMap({ $0 }) {
      guard key.utf8.count == 1, let byte = key.utf8.first,
        (65...90).contains(byte) || (97...122).contains(byte),
        key.uppercased() != "Q", Set(letters).count == letters.count
      else {
        throw CurtainError(
          "invalid_shortcut", "Use distinct ASCII letters. Q is reserved for macOS.",
          "Check ~/.config/agent-curtain/config.json.")
      }
    }
    return self
  }
  public func withEnabled(_ enabled: Bool) -> Self {
    var next = self
    next.enabled = enabled
    return next
  }
}

public protocol ConfigStore {
  func load() throws -> CurtainConfig
  func save(_ value: CurtainConfig) throws
}
public struct FileConfig: ConfigStore {
  private let file: URL
  private let defaults: UserDefaults?
  public init() {
    self.init(
      file: FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/agent-curtain/config.json"),
      defaults: UserDefaults(suiteName: "dev.agentcurtain.app"))
  }
  init(file: URL, defaults: UserDefaults?) {
    self.file = file
    self.defaults = defaults
  }
  public func load() throws -> CurtainConfig {
    var value =
      try FileManager.default.fileExists(atPath: file.path)
      ? decode(CurtainConfig.self, Data(contentsOf: file)).validated() : CurtainConfig()
    if let defaults {
      value.prompt_hud_mode =
        defaults.string(forKey: "prompt_hud_mode").flatMap(PromptHUDMode.init(rawValue:))
        ?? value.prompt_hud_mode
      value.prompt_hud_style =
        defaults.string(forKey: "prompt_hud_style").flatMap(PromptHUDStyle.init(rawValue:))
        ?? value.prompt_hud_style
      value.prompt_hud_position =
        defaults.string(forKey: "prompt_hud_position").flatMap(PromptHUDPosition.init(rawValue:))
        ?? value.prompt_hud_position
      value.notification_hud_mode =
        defaults.string(forKey: "notification_hud_mode").flatMap(
          NotificationHUDMode.init(argument:))
        ?? value.notification_hud_mode
      value.notification_hud_position =
        defaults.string(forKey: "notification_hud_position").flatMap(
          PromptHUDPosition.init(rawValue:))
        ?? value.notification_hud_position
      value.closed_lid_mode =
        defaults.string(forKey: "closed_lid_mode").flatMap(ClosedLidMode.init(rawValue:))
        ?? value.closed_lid_mode
    }
    return value
  }
  public func save(_ value: CurtainConfig) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try encode(value.validated(), pretty: true).write(to: file, options: .atomic)
    if let defaults {
      defaults.set(value.prompt_hud_mode.rawValue, forKey: "prompt_hud_mode")
      defaults.set(value.prompt_hud_style.rawValue, forKey: "prompt_hud_style")
      defaults.set(value.prompt_hud_position.rawValue, forKey: "prompt_hud_position")
      defaults.set(value.notification_hud_mode.rawValue, forKey: "notification_hud_mode")
      defaults.set(value.notification_hud_position.rawValue, forKey: "notification_hud_position")
      defaults.set(value.closed_lid_mode.rawValue, forKey: "closed_lid_mode")
    }
  }
}

public protocol ShortcutRegistering: AnyObject {
  func register(letter: String) throws
  func unregisterAll()
}

public struct HotkeyStatus: Codable {
  public let hotkey_hijacked: Bool
  public let configured: [String]
  public let enabled: Bool
  public let registered: Bool
  public let issue: String?
  public init(config: CurtainConfig, registered: Bool, issue: String? = nil) {
    hotkey_hijacked = false
    configured = config.letters.map { "⌃⌘" + $0 }
    enabled = config.enabled
    self.registered = registered
    self.issue = issue
  }
}

// Only this application's shortcuts are registered. All changes roll back as a group.
public final class HotkeyManager {
  let store: ConfigStore
  private let registry: ShortcutRegistering
  private var config = CurtainConfig(enabled: false)
  private var registered = false
  public private(set) var issue: String?
  public init(store: ConfigStore, registry: ShortcutRegistering) {
    self.store = store
    self.registry = registry
  }
  public var status: HotkeyStatus {
    HotkeyStatus(config: config, registered: registered, issue: issue)
  }
  private func apply(_ value: CurtainConfig) throws {
    unregister()
    if value.enabled {
      do {
        for letter in value.letters { try registry.register(letter: letter) }
        registered = true
      } catch {
        unregister()
        throw error
      }
    }
  }
  public func start() {
    do {
      config = try store.load().validated()
      try apply(config)
      issue = nil
    } catch {
      unregister()
      issue = CurtainError.wrap(error).message
    }
  }
  public func setEnabled(_ enabled: Bool) throws {
    let next = try store.load().validated().withEnabled(enabled)
    let old = config
    let wasActive = registered
    do {
      try apply(next)
      try store.save(next)
      config = next
      issue = nil
    } catch {
      unregister()
      if wasActive { try? apply(old) }
      issue = CurtainError.wrap(error).message
      throw error
    }
  }
  public func unregister() {
    registry.unregisterAll()
    registered = false
  }
}
