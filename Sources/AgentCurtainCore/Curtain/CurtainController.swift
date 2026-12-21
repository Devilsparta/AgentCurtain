import Foundation

public enum CurtainMode: String, Codable { case hidden, privacy, preview }

public protocol CurtainDisplaying: AnyObject {
  func show(mode: CurtainMode, theme: Theme, reason: String?, remaining: Int?) throws
  func countdown(_ seconds: Int)
  func hide()
}

public struct Request: Codable {
  public enum Action: String, Codable {
    case status, show, lock, hide, toggle, preview, stop, enableHotkey, restoreHotkey, begin,
      finish, setTheme, setAwake
  }
  public let action: Action
  public let duration: Int?
  public let reason: String?
  public let id: UUID?
  public let keep: Bool?
  public let theme: Theme?
  public let keepAwake: Bool?
  public init(
    _ action: Action, duration: Int? = nil, reason: String? = nil, id: UUID? = nil,
    keep: Bool? = nil, theme: Theme? = nil, keepAwake: Bool? = nil
  ) {
    self.action = action
    self.duration = duration
    self.reason = reason
    self.id = id
    self.keep = keep
    self.theme = theme
    self.keepAwake = keepAwake
  }
  public static func validate(reason: String) throws {
    guard (1...160).contains(reason.count), reason.utf8.count <= 640,
      reason.rangeOfCharacter(from: .controlCharacters.union(.newlines)) == nil
    else {
      throw CurtainError(
        "invalid_reason", "Use 1–160 characters on one line.", "Omit personal information.")
    }
  }
}

public struct Reply: Codable {
  public let mode: CurtainMode
  public let shortcuts: HotkeyStatus?
  public let error: CurtainError?
  public let theme: Theme?
  public let keepAwake: Bool?
  public let awakeActive: Bool?
  public let activeTheme: Theme?
  public init(
    mode: CurtainMode = .hidden, shortcuts: HotkeyStatus? = nil, error: CurtainError? = nil,
    theme: Theme? = nil, keepAwake: Bool? = nil, awakeActive: Bool? = nil, activeTheme: Theme? = nil
  ) {
    self.mode = mode
    self.shortcuts = shortcuts
    self.error = error
    self.theme = theme
    self.keepAwake = keepAwake
    self.awakeActive = awakeActive
    self.activeTheme = activeTheme
  }
}

/// Called from the menu app's main queue. No keyboard data enters this state machine.
public final class CurtainController {
  public private(set) var mode = CurtainMode.hidden
  public private(set) var stopping = false
  private let display: CurtainDisplaying
  private let session: SessionDetecting
  private let hotkeys: HotkeyManager
  private let now: () -> TimeInterval
  private var commands = Set<UUID>()
  private var manual = false
  private let power: DisplaySleepPreventing
  private var preference: CurtainConfig
  public private(set) var lastResolvedTheme: Theme?
  private var themeOverride: Theme?
  private var awakeOverride: Bool?
  public var theme: Theme { themeOverride ?? preference.theme }
  public var keepAwake: Bool { awakeOverride ?? preference.keep_awake_while_active }
  private func syncPower() {
    if mode != .hidden && keepAwake {
      if !power.active { power.acquire() }
    } else if power.active {
      power.release()
    }
  }
  deinit { if power.active { power.release() } }
  private var poweringOff = false
  public var canTerminate: Bool {
    CurtainInteraction.shouldTerminate(
      visible: mode != .hidden, explicit: stopping, powerOff: poweringOff)
  }
  public func sessionChanged(_ event: SessionEvent) {
    if event == .powerOff { poweringOff = true }
    dismiss()
  }
  private var deadline: TimeInterval?
  private var reason: String?
  private var seconds: Int? { deadline.map { max(0, Int(ceil($0 - now()))) } }
  public init(
    display: CurtainDisplaying, session: SessionDetecting, hotkeys: HotkeyManager,
    power: DisplaySleepPreventing,
    now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
  ) {
    self.display = display
    self.session = session
    self.hotkeys = hotkeys
    self.power = power
    preference = (try? hotkeys.store.load()) ?? CurtainConfig()
    self.now = now
  }
  public func dismiss() {
    let visible = mode != .hidden
    mode = .hidden
    commands.removeAll()
    manual = false
    themeOverride = nil
    awakeOverride = nil
    syncPower()
    if visible { display.hide() }
    deadline = nil
    reason = nil
  }
  public func tick() {
    guard mode != .hidden else { return }
    guard session.current() == .unlocked else {
      dismiss()
      return
    }
    if let seconds {
      if seconds == 0 { dismiss() } else { display.countdown(seconds) }
    }
  }
  public func refreshDisplays() throws {
    try render(resolve: false)
  }

  private func render(resolve: Bool) throws {
    guard mode != .hidden else { return }
    guard session.current() == .unlocked else {
      dismiss()
      return
    }
    let actual = resolve ? theme.resolved(after: lastResolvedTheme) : lastResolvedTheme
    guard let actual else {
      dismiss()
      throw unavailable
    }
    do {
      try display.show(mode: mode, theme: actual, reason: reason, remaining: seconds)
      lastResolvedTheme = actual
    } catch {
      dismiss()
      throw error
    }
  }
  private func begin(_ request: Request) throws {
    do { try requireDesktop(session) } catch {
      dismiss()
      throw error
    }
    guard !stopping && !poweringOff else { throw unavailable }
    if let text = request.reason { try Request.validate(reason: text) }
    let previousTheme = theme
    if mode == .hidden { preference = try hotkeys.store.load().validated() }
    if request.action == .preview {
      guard mode != .privacy else {
        throw CurtainError(
          "already_visible", "The curtain is already visible.", "Dismiss it first.")
      }
      let duration = request.duration ?? 4
      guard (1...60).contains(duration) else {
        throw CurtainError("duration", "Expected 1 to 60 seconds.", "Try preview --duration 4.")
      }
      themeOverride = request.theme
      mode = .preview
      deadline = now() + Double(duration)
    } else {
      if request.action == .begin {
        guard let id = request.id else { throw unavailable }
        commands.insert(id)
      } else {
        if let selected = request.theme {
          try saveTheme(selected)
        }
        if let override = request.keepAwake { awakeOverride = override }
        manual = true
      }
      themeOverride = nil
      if mode == .privacy && previousTheme == theme
        && (theme != .random || request.action == .begin)
      {
        syncPower()
        return
      }
      mode = .privacy
      deadline = nil
    }
    reason = request.reason
    try render(resolve: true)
    do { try requireDesktop(session) } catch {
      dismiss()
      throw error
    }
    guard mode != .hidden else { throw unavailable }
    syncPower()
  }

  private func saveTheme(_ theme: Theme) throws {
    var settings = try hotkeys.store.load().validated()
    settings.theme = theme
    try hotkeys.store.save(settings)
    preference = settings
    themeOverride = nil
  }

  public func handle(_ request: Request) -> Reply {
    do {
      switch request.action {
      case .status:
        if let id = request.id, !commands.contains(id) {
          throw CurtainError(
            "curtain_dismissed", "The curtain was dismissed.",
            "Wait for the user before restarting.")
        }
      case .setTheme:
        guard let theme = request.theme else { throw CurtainError("usage", "Missing theme.") }
        try saveTheme(theme)
        try render(resolve: true)
        syncPower()
      case .setAwake:
        guard let value = request.keepAwake else {
          throw CurtainError("usage", "Missing display preference.")
        }
        var settings = try hotkeys.store.load().validated()
        settings.keep_awake_while_active = value
        try hotkeys.store.save(settings)
        preference = settings
        awakeOverride = nil
        syncPower()
      case .hide: dismiss()
      case .stop:
        stopping = true
        dismiss()
        hotkeys.unregister()
      case .enableHotkey, .restoreHotkey:
        try hotkeys.setEnabled(request.action == .enableHotkey)
      case .toggle where mode != .hidden: dismiss()
      case .lock, .show, .preview, .toggle, .begin: try begin(request)
      case .finish:
        if let id = request.id, commands.remove(id) != nil {
          if request.keep == true { manual = true }
          if commands.isEmpty && !manual { dismiss() }
        }
      }
      return Reply(
        mode: mode, shortcuts: hotkeys.status, theme: preference.theme, keepAwake: keepAwake,
        awakeActive: power.active, activeTheme: lastResolvedTheme)
    } catch {
      return Reply(mode: mode, shortcuts: hotkeys.status, error: .wrap(error))
    }
  }
}
