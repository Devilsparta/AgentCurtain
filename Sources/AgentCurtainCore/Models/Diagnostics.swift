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

public struct StatusReport: Encodable {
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
  public let keep_awake_while_active: Bool
  public let keep_awake_active: Bool
  public let mode: CurtainMode
  public let daemon_running: Bool
  public let hotkey_hijacked = false
  public let accessibility_trusted: Bool
  public let hotkey: HotkeyStatus
  public let lock_pending: Bool
  public let security =
    "User-space visual curtain. Local exit from a full curtain requests macOS lock and waits for confirmation. Preview, off and stop can reveal the desktop. Control-Command-Q locks macOS directly."
  public let connection_error: String?
  public init(
    session: SessionDetecting, permissions: PermissionChecking, store: ConfigStore,
    reply: Reply?, connectionError: String? = nil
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
    let settings = try? store.load()
    active_theme = reply?.activeTheme
    theme = reply?.theme ?? settings?.theme ?? .aurelia
    keep_awake_while_active = reply?.keepAwake ?? settings?.keep_awake_while_active ?? true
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
  public let checks: [Check]
  public let next_steps: [String]
  public let accessibility_trusted: Bool
  public init(_ report: StatusReport, installed: Bool) {
    let tests = [
      ("session", report.session == .unlocked, "Sign in and unlock the local desktop."),
      (
        "lock_exit", !report.lock_pending,
        "Stop desktop actions. Press Control-Command-Q to lock macOS."
      ),
      (
        "display_power",
        report.lock_pending || !report.curtain_visible || !report.keep_awake_while_active
          || report.keep_awake_active,
        "The display sleep assertion is unavailable. Check power settings."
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
