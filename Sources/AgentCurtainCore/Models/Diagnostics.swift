import Foundation

public enum DesktopState: String, Codable {
  case unlocked
  case curtainActive = "curtain_active"
  case osScreenLocked = "os_screen_locked"
}

// Always include the field, even before the first curtain in this daemon session.
@propertyWrapper public struct LastScene: Encodable {
  public var wrappedValue: Theme?
  public init(wrappedValue: Theme? = nil) { self.wrappedValue = wrappedValue }
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(wrappedValue)
  }
}

@propertyWrapper public struct NullableInt: Encodable {
  public var wrappedValue: Int?
  public init(wrappedValue: Int? = nil) { self.wrappedValue = wrappedValue }
  public func encode(to encoder: Encoder) throws {
    var container = encoder.singleValueContainer()
    try container.encode(wrappedValue)
  }
}

public struct StatusReport: Encodable {
  public let daemon_version: String?
  public let prompt_hud_mode: PromptHUDMode
  public let prompt_hud_style: PromptHUDStyle
  public let prompt_hud_position: PromptHUDPosition
  public let notification_hud_mode: NotificationHUDMode
  public let notification_hud_position: PromptHUDPosition
  public let system_notification_count: Int
  public let system_notifications: [SystemNotificationItem]
  public let blocking_prompt_detected: Bool
  public let blocking_prompt_count: Int
  @NullableInt public private(set) var blocking_prompt_oldest_seconds: Int?
  public let blocking_prompts: [BlockingPrompt]
  public let closed_lid_mode: ClosedLidMode
  public let closed_lid_helper_installed: Bool
  public let closed_lid_lease_active: Bool
  public let closed_lid_owned_by_us: Bool
  @NullableInt public private(set) var closed_lid_remaining_minutes: Int?
  public let closed_lid_reason: String
  public let clamshell_closed: Bool
  public let clamshell_gpu_paused: Bool
  public let version = AgentCurtainCore.version
  public let session: Session
  public let state: DesktopState?
  public let desktop_available: Bool
  public let guidance: String?
  public let os_screen_locked: Bool
  public let curtain_locked = false
  public let curtain_visible: Bool
  public let theme: Theme
  @LastScene public private(set) var active_theme: Theme?
  public let motion_speed: MotionSpeed
  public let frame_rate: FrameRate
  public let display_max_hz: Int?
  public let low_power_mode: Bool
  public let power_source: PowerReading.Source
  public let battery_percent: Int?
  public let power_mode: PowerMode
  public let keep_awake_minutes: Int
  public let low_battery_guard_percent: Int
  public let keep_awake_remaining_minutes: Int?
  public let keep_awake_reason: AwakeReason
  public let unattended_advice =
    "Use AC power for long tasks. Idle assertions alone cannot override lid sleep. Check the separate closed-lid lease and keep the Mac ventilated. Press Control-Command-Q anytime to lock macOS directly."
  public let keep_awake_while_active: Bool
  public let keep_awake_active: Bool
  public let mode: CurtainMode
  public let daemon_running: Bool
  public let hotkey_hijacked = false
  public let accessibility_trusted: Bool
  public let hotkey: HotkeyStatus
  public let lock_pending: Bool
  public let security =
    "Full curtain blocks shoulder surfing, pointer input, plain keyboard input, Cmd+Q, Cmd+Tab, Opt+Cmd+Esc and focus theft, and requests macOS lock on local exit with zero desktop exposure. The macOS session stays unlocked so AX, CDP, single-window capture and CLI/MCP agents can run (whole-screen vision + global click agents see the curtain by design), so it does not defend against USB/HID hardware injection or physical tampering. Preview, off and stop can reveal the desktop. Control-Command-Q locks macOS directly."
  public let connection_error: String?
  public init(
    session: SessionDetecting, permissions: PermissionChecking, store: ConfigStore,
    reply: Reply?, connectionError: String? = nil, device: DeviceStatus = DeviceStatus()
  ) {
    self.session = session.current()
    os_screen_locked = self.session == .screenLocked
    accessibility_trusted = permissions.trusted()
    daemon_running = reply != nil
    lock_pending = reply?.lockExit != nil && !os_screen_locked
    desktop_available = self.session == .unlocked && !lock_pending
    mode = self.session == .unlocked ? (reply?.mode ?? .hidden) : .hidden
    curtain_visible = mode != .hidden
    switch self.session {
    case .unlocked: state = curtain_visible ? .curtainActive : .unlocked
    case .screenLocked: state = .osScreenLocked
    case .offConsole: state = nil
    }
    if lock_pending {
      guidance = "Stop desktop actions. Press Control-Command-Q if macOS has not locked."
    } else {
      guidance =
        desktop_available ? nil : "Stop desktop actions until the user returns and unlocks macOS."
    }
    connection_error = connectionError
    let settings = reply?.settings ?? (try? store.load()) ?? CurtainConfig()
    daemon_version = reply?.daemonVersion
    prompt_hud_mode = settings.prompt_hud_mode
    prompt_hud_style = settings.prompt_hud_style
    prompt_hud_position = settings.prompt_hud_position
    notification_hud_mode = settings.notification_hud_mode
    notification_hud_position = settings.notification_hud_position
    system_notifications =
      curtain_visible && !lock_pending
      ? (reply?.system_notifications ?? []).map { $0.filtered(settings.notification_hud_mode) } : []
    system_notification_count =
      system_notifications.isEmpty
      ? 0 : max(system_notifications.count, reply?.system_notification_count ?? 0)
    blocking_prompts =
      curtain_visible && !lock_pending
      ? (reply?.prompts ?? []).map { $0.filtered(settings.prompt_hud_mode) } : []
    blocking_prompt_detected = !blocking_prompts.isEmpty
    blocking_prompt_count = blocking_prompts.count
    blocking_prompt_oldest_seconds = blocking_prompts.map(\.waiting_seconds).max()
    closed_lid_mode = settings.closed_lid_mode
    closed_lid_helper_installed = LidInstallation.installed
    let lease = reply?.lid ?? LeaseStatus()
    closed_lid_lease_active = lease.active
    closed_lid_owned_by_us = lease.owned
    closed_lid_remaining_minutes = lease.minutes
    closed_lid_reason = lease.reason
    clamshell_closed = reply?.clamshell ?? Lid.property("AppleClamshellState") ?? false
    clamshell_gpu_paused = reply?.gpuPaused ?? false
    motion_speed = settings.motion_speed
    frame_rate = settings.frame_rate
    display_max_hz = device.maximumFPS
    low_power_mode = device.lowPower
    power_source = device.power.source
    battery_percent = device.power.percent
    power_mode = settings.power_mode
    keep_awake_minutes = settings.keep_awake_minutes
    low_battery_guard_percent = settings.low_battery_guard_percent
    keep_awake_remaining_minutes = reply?.remainingMinutes
    keep_awake_reason = reply?.awakeReason ?? .inactive
    active_theme = reply?.activeTheme
    theme = reply?.theme ?? settings.theme
    keep_awake_while_active = reply?.keepAwake ?? settings.keep_awake_while_active
    keep_awake_active = reply?.awakeActive == true
    if let shortcuts = reply?.shortcuts {
      hotkey = shortcuts
    } else {
      do { hotkey = HotkeyStatus(config: try store.load().validated(), registered: false) } catch {
        hotkey = HotkeyStatus(
          config: CurtainConfig(enabled: false), registered: false,
          issue: CurtainError.wrap(error).message)
      }
    }
  }
}

public struct Doctor: Encodable {
  public struct Check: Encodable {
    public let name: String
    public let ok: Bool
  }
  public let status: StatusReport
  public let checks: [Check]
  public let next_steps: [String]
  public let accessibility_trusted: Bool
  public init(_ report: StatusReport, installed: Bool) {
    status = report
    let tests = [
      ("session", report.session == .unlocked, "Sign in and unlock the local desktop."),
      (
        "lock_exit", !report.lock_pending,
        "Stop desktop actions. Press Control-Command-Q to lock macOS."
      ),
      (
        "display_power",
        report.keep_awake_reason != .unavailable
          && (report.lock_pending || !report.curtain_visible
            || !report.keep_awake_while_active || report.keep_awake_active
            || [.lowBattery, .expired].contains(report.keep_awake_reason)),
        "Check display and system idle sleep assertions."
      ),
      ("app", installed, "Keep AgentCurtain.app next to bin/ or copy it to Applications."),
      (
        "daemon", report.daemon_running,
        report.connection_error ?? "Run agent-curtain start to enable the menu bar app."
      ),
      (
        "hotkey",
        report.hotkey.issue == nil && (!report.hotkey.enabled || report.hotkey.registered),
        report.hotkey.issue ?? "Check shortcut availability in the menu bar app."
      ),
    ]
    checks = tests.map { Check(name: $0.0, ok: $0.1) }
    next_steps = tests.compactMap { $0.1 ? nil : $0.2 }
    accessibility_trusted = report.accessibility_trusted
  }
}
