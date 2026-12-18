import Foundation

public struct StatusReport: Encodable {
  public let version = AgentCurtainCore.version
  public let session: Session
  public let os_screen_locked: Bool
  public let curtain_locked = false
  public let curtain_visible: Bool
  public let mode: CurtainMode
  public let daemon_running: Bool
  public let hotkey_hijacked = false
  public let accessibility_trusted: Bool
  public let hotkey: HotkeyStatus
  public let security =
    "Visual cover only. Anyone can dismiss it. Use Control-Command-Q to lock macOS."
  public let connection_error: String?
  public init(
    session: SessionDetecting, permissions: PermissionChecking, store: ConfigStore,
    reply: Reply?, connectionError: String? = nil
  ) {
    self.session = session.current()
    os_screen_locked = self.session == .screenLocked
    accessibility_trusted = permissions.trusted()
    daemon_running = reply != nil
    mode = reply?.mode ?? .hidden
    curtain_visible = mode != .hidden
    connection_error = connectionError
    if let shortcuts = reply?.shortcuts {
      hotkey = shortcuts
    } else {
      do { hotkey = HotkeyStatus(config: try store.load().validated(), registered: false) } catch {
        hotkey = HotkeyStatus(
          config: ShortcutConfig(enabled: false), registered: false,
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
