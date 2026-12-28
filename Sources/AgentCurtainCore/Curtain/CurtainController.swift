import Foundation

public enum CurtainMode: String, Codable {
  // Preserve the mode value used by existing socket clients.
  case hidden
  case active = "privacy"
  case preview

  /// Opening system settings, diagnostics or quitting could expose the desktop.
  public var allowsDesktopMenuActions: Bool { self != .active }

  public func exitLabel(chinese: Bool) -> String {
    if self == .preview { return chinese ? "退出预览 (Esc)" : "Exit preview (Esc)" }
    return chinese ? "锁屏并退出 (Esc)" : "Lock Mac (Esc)"
  }
}

public protocol ScreenLockControlling {
  /// True only means the request was sent. It never authorizes removing the curtain.
  func lockScreen() -> Bool
}

public enum LockExit: String, Codable {
  case requested, manual
}

public protocol CurtainDisplaying: AnyObject {
  func configure(speed: MotionSpeed, rate: FrameRate)
  func show(mode: CurtainMode, theme: Theme, reason: String?, remaining: Int?) throws
  func freezeForLock()
  func showLockHint()
  func countdown(_ seconds: Int)
  func hide(restoreFocus: Bool)
}

public struct Request: Codable {
  public enum Action: String, Codable {
    case status, show, lock, hide, toggle, preview, stop, enableHotkey, restoreHotkey, begin,
      finish, setTheme, setAwake, configure
  }
  public let action: Action
  public let change: PreferenceChange?
  public let duration: Int?
  public let reason: String?
  public let id: UUID?
  public let keep: Bool?
  public let theme: Theme?
  public let keepAwake: Bool?
  public init(
    _ action: Action, duration: Int? = nil, reason: String? = nil, id: UUID? = nil,
    keep: Bool? = nil, theme: Theme? = nil, keepAwake: Bool? = nil,
    change: PreferenceChange? = nil
  ) {
    self.change = change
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
  public var prompts: [BlockingPrompt]?
  public private(set) var notification_hud_mode: NotificationHUDMode?
  public private(set) var notification_hud_position: PromptHUDPosition?
  public private(set) var system_notification_count: Int?
  public private(set) var system_notifications: [SystemNotificationItem]?

  public mutating func setNotifications(_ items: [SystemNotificationItem], total: Int? = nil) {
    let privacy = settings?.notification_hud_mode ?? .count
    notification_hud_mode = privacy
    notification_hud_position = settings?.notification_hud_position ?? .topLeft
    system_notifications =
      mode == .hidden || lockExit != nil ? [] : items.map { $0.filtered(privacy) }
    system_notification_count =
      system_notifications?.isEmpty == false ? max(items.count, total ?? 0) : 0
  }
  public var lid: LeaseStatus?
  public var gpuPaused: Bool?
  public var clamshell: Bool?
  public var daemonVersion: String?
  public let mode: CurtainMode
  public let shortcuts: HotkeyStatus?
  public let error: CurtainError?
  public let theme: Theme?
  public let keepAwake: Bool?
  public let awakeActive: Bool?
  public let activeTheme: Theme?
  public let lockExit: LockExit?
  public let settings: CurtainConfig?
  public let awakeReason: AwakeReason?
  public let remainingMinutes: Int?
  public init(
    mode: CurtainMode = .hidden, shortcuts: HotkeyStatus? = nil, error: CurtainError? = nil,
    theme: Theme? = nil, keepAwake: Bool? = nil, awakeActive: Bool? = nil,
    activeTheme: Theme? = nil, lockExit: LockExit? = nil,
    settings: CurtainConfig? = nil, awakeReason: AwakeReason? = nil, remainingMinutes: Int? = nil
  ) {
    self.daemonVersion = version
    self.settings = settings
    self.awakeReason = awakeReason
    self.remainingMinutes = remainingMinutes
    self.mode = mode
    self.shortcuts = shortcuts
    self.error = error
    self.theme = theme
    self.keepAwake = keepAwake
    self.awakeActive = awakeActive
    self.activeTheme = activeTheme
    self.lockExit = lockExit
    setNotifications([])
  }
}

/// Called from the menu app's main queue. No keyboard data enters this state machine.
public final class CurtainController {
  public private(set) var mode = CurtainMode.hidden
  public private(set) var stopping = false
  public private(set) var guardState = CurtainGuardState.inactive
  public var onGuardChange: ((CurtainGuardState) -> Void)?
  private let display: CurtainDisplaying
  private let session: SessionDetecting
  private let hotkeys: HotkeyManager
  private let now: () -> TimeInterval
  private var commands = Set<UUID>()
  private var manual = false
  private let screenLocker: ScreenLockControlling
  public private(set) var lockExit: LockExit?
  private var hintDeadline: TimeInterval?

  // A lock notification can precede both the session flag and the lock-screen animation.
  // Only an observed locked -> unlocked transition is a polling fallback for an unlock event.
  private struct LockHold {
    var freezeDeadline: TimeInterval?
    var sawLockedSession: Bool
  }
  private var hold: LockHold?
  public var suspending: Bool { hold != nil || lockExit != nil }
  public var lidMode: ClosedLidMode {
    mode == .active && !suspending ? preference.closed_lid_mode : .off
  }
  public var nextTickDelay: TimeInterval? {
    guard mode != .hidden else { return nil }
    guard let hold else { return 0.25 }
    guard let deadline = hold.freezeDeadline else { return power.hasAssertions ? 0.25 : nil }
    return min(0.25, max(0, deadline - now()))
  }
  private let power: DisplaySleepPreventing
  public private(set) var preference: CurtainConfig
  public private(set) var lastResolvedTheme: Theme?
  private var themeOverride: Theme?
  private var awakeOverride: Bool?
  public var theme: Theme { themeOverride ?? preference.theme }
  public var keepAwake: Bool { awakeOverride ?? preference.keep_awake_while_active }
  private let readPower: () -> PowerReading
  private var nextReading: TimeInterval = 0
  private var battery = PowerReading()
  private var powerDeadline: TimeInterval?
  public private(set) var awakeReason = AwakeReason.inactive
  public var remainingMinutes: Int? {
    powerDeadline.map { max(0, Int(ceil(($0 - now()) / 60))) }
  }

  // A new activation or an explicit power preset starts a timer. Changing
  // animation, reconnecting a display or plugging in never extends that budget.
  private func syncPower(forceReading: Bool = false) {
    let reason: AwakeReason
    if mode == .hidden || hold != nil || lockExit != nil || !keepAwake {
      powerDeadline = nil
      reason = mode == .hidden ? .inactive : (hold != nil || lockExit != nil ? .locking : .disabled)
    } else {
      let time = now()
      if preference.power_mode == .timed && powerDeadline == nil {
        powerDeadline = time + Double(preference.keep_awake_minutes * 60)
      }
      if forceReading || time >= nextReading {
        battery = readPower()
        nextReading = time + 1
      }
      if let powerDeadline, time >= powerDeadline {
        reason = .expired
      } else if battery.triggersGuard(preference.low_battery_guard_percent) {
        reason = .lowBattery
      } else {
        if !power.active && (awakeReason != .unavailable || forceReading) { power.acquire() }
        awakeReason = power.active ? .active : .unavailable
        return
      }
    }
    if power.hasAssertions { power.release() }
    awakeReason = power.hasAssertions ? .unavailable : reason
  }
  deinit {
    if guardState != .inactive {
      guardState = .inactive
      onGuardChange?(.inactive)
    }
    if power.hasAssertions { power.release() }
  }
  private var poweringOff = false
  private func syncGuard() {
    let next = CurtainGuardState.evaluate(
      mode: mode,
      lockPending: lockExit != nil,
      holdingForLock: hold != nil,
      hasScopedCommands: !commands.isEmpty,
      stopping: stopping,
      poweringOff: poweringOff)
    guard next != guardState else { return }
    guardState = next
    onGuardChange?(next)
  }
  public var canTerminate: Bool {
    CurtainInteraction.shouldTerminate(
      visible: mode != .hidden, explicit: stopping, powerOff: poweringOff)
  }
  public func sessionChanged(_ event: SessionEvent) {
    switch event {
    case .powerOff:
      poweringOff = true
      dismiss(restoreFocus: false)
    case .screenUnlocked, .active:
      if hold != nil { dismiss(restoreFocus: false) }
    case .screenLocked, .inactive, .sleep:
      guard mode == .active else {
        if mode == .preview { dismiss(restoreFocus: false) }
        return
      }
      enterHold(session.current())
      if event == .sleep { freeze() }
    }
  }

  private func enterHold(_ sample: Session) {
    if hold == nil {
      hold = LockHold(freezeDeadline: now() + 2, sawLockedSession: false)
      commands.removeAll()
      hintDeadline = nil
      lockExit = nil
      syncPower()
      syncGuard()
    }
    if sample == .screenLocked { hold?.sawLockedSession = true }
  }

  private func freeze() {
    guard hold?.freezeDeadline != nil else { return }
    hold?.freezeDeadline = nil
    display.freezeForLock()
  }

  private var deadline: TimeInterval?
  private var reason: String?
  private var seconds: Int? { deadline.map { max(0, Int(ceil($0 - now()))) } }
  public init(
    display: CurtainDisplaying, session: SessionDetecting, hotkeys: HotkeyManager,
    power: DisplaySleepPreventing, screenLocker: ScreenLockControlling,
    readPower: @escaping () -> PowerReading = { PowerReading() },
    now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
  ) {
    self.display = display
    self.session = session
    self.hotkeys = hotkeys
    self.power = power
    self.readPower = readPower
    self.screenLocker = screenLocker
    preference = (try? hotkeys.store.load()) ?? CurtainConfig()
    self.now = now
  }
  /// Local exit from a visible window, the menu or the toggle shortcut.
  public func requestOSLockAndDismiss() {
    guard mode != .hidden else { return }
    guard mode == .active else {
      dismiss()
      return
    }
    if hold != nil {
      // A local gesture can recover from a missed unlock notification after polling stops.
      tick()
      return
    }
    guard lockExit == nil else { return }

    // Invalidate scoped commands before calling out. Their late .finish must not
    // remove any windows, even if the system takes a long time to lock.
    commands.removeAll()
    lockExit = .requested
    hintDeadline = now() + 2
    syncPower()
    syncGuard()
    if !screenLocker.lockScreen(), lockExit == .requested {
      requireManualLock()
    }
  }

  private func requireManualLock() {
    hintDeadline = nil
    lockExit = .manual
    syncGuard()
    display.showLockHint()
  }

  private func dismiss(restoreFocus: Bool = true) {
    let visible = mode != .hidden
    mode = .hidden
    hold = nil
    lockExit = nil
    hintDeadline = nil
    commands.removeAll()
    manual = false
    themeOverride = nil
    awakeOverride = nil
    syncPower()
    syncGuard()
    if visible { display.hide(restoreFocus: restoreFocus) }
    deadline = nil
    reason = nil
  }
  public func tick() {
    guard mode != .hidden else { return }
    if let hold {
      let sample = session.current()
      if sample == .unlocked && hold.sawLockedSession {
        dismiss(restoreFocus: false)
        return
      }
      if sample == .screenLocked { self.hold?.sawLockedSession = true }
      if let deadline = hold.freezeDeadline, now() >= deadline { freeze() }
      if power.hasAssertions { syncPower() }
      return
    }
    guard canUpdateDisplay() else { return }
    syncPower()
    if let hintDeadline, now() >= hintDeadline { requireManualLock() }
    if let seconds {
      if seconds == 0 { dismiss() } else { display.countdown(seconds) }
    }
  }
  private func canUpdateDisplay() -> Bool {
    guard hold == nil else { return false }
    let sample = session.current()
    guard sample != .unlocked else { return true }
    // A missing WindowServer dictionary also reads as off-console. Keep the
    // pending lock hint armed until we get a real signal or a locked sample.
    if sample == .offConsole && lockExit != nil { return false }
    if mode == .active { enterHold(sample) } else { dismiss(restoreFocus: false) }
    return false
  }

  public func refreshPlayback() {
    guard hold == nil else { return }
    display.configure(speed: preference.motion_speed, rate: preference.frame_rate)
  }

  public func refreshDisplays() throws {
    try render(resolve: false)
  }

  private func render(resolve: Bool) throws {
    guard mode != .hidden else { return }
    guard canUpdateDisplay() else { return }
    let actual = resolve ? theme.resolved(after: lastResolvedTheme) : lastResolvedTheme
    guard let actual else { throw unavailable }
    do {
      refreshPlayback()
      try display.show(mode: mode, theme: actual, reason: reason, remaining: seconds)
      lastResolvedTheme = actual
      if lockExit == .manual { display.showLockHint() }
    } catch {
      if lockExit != nil { requireManualLock() } else { dismiss() }
      throw error
    }
  }
  private func checkDesktop() throws {
    let sample = session.current()
    if sample != .unlocked {
      if mode == .active {
        enterHold(sample)
      } else if mode == .preview {
        dismiss(restoreFocus: false)
      }
    }
    try requireDesktop(sample)
    guard hold == nil else { throw unavailable }
  }

  private func begin(_ request: Request) throws {
    try checkDesktop()
    guard !stopping && !poweringOff else { throw unavailable }
    if let text = request.reason { try Request.validate(reason: text) }
    let previousTheme = theme
    if mode == .hidden {
      preference = try hotkeys.store.load().validated()
      nextReading = 0
    }
    if request.action == .preview {
      guard mode != .active else {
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
      if mode == .active && previousTheme == theme
        && (theme != .random || request.action == .begin)
      {
        syncPower()
        syncGuard()
        return
      }
      if mode == .preview { powerDeadline = nil }
      mode = .active
      deadline = nil
    }
    reason = request.reason
    try render(resolve: true)
    try checkDesktop()
    guard mode != .hidden else { throw unavailable }
    syncPower()
    syncGuard()
  }

  private func saveTheme(_ theme: Theme) throws {
    var settings = try hotkeys.store.load().validated()
    settings.theme = theme
    try hotkeys.store.save(settings)
    preference = settings
    themeOverride = nil
  }

  private func configure(_ change: PreferenceChange) throws {
    let settings = try change.applying(to: hotkeys.store.load())
    try hotkeys.store.save(settings)
    preference = settings
    switch change {
    case .hudMode, .hudStyle, .hudPosition, .notificationMode, .notificationPosition, .lid: break
    case .speed, .fps: refreshPlayback()
    case .power:
      powerDeadline = nil
      awakeOverride = nil
      syncPower(forceReading: true)
    case .guardPercent: syncPower(forceReading: true)
    }
  }

  public func handle(_ request: Request) -> Reply {
    do {
      if hold != nil, [.show, .lock, .preview, .begin].contains(request.action) {
        try requireDesktop(session)
      }
      if hold != nil || lockExit != nil {
        switch request.action {
        case .status, .hide, .stop, .finish, .toggle: break
        default:
          throw CurtainError(
            "lock_pending", "Waiting for macOS to lock.", "Press Control-Command-Q.")
        }
      }
      switch request.action {
      case .status:
        if hold != nil { tick() }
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
        try configure(.power(value ? .curtain : .off))
      case .configure:
        guard let change = request.change else { throw CurtainError("usage", "Missing setting.") }
        try configure(change)
      case .hide: dismiss()
      case .stop:
        stopping = true
        dismiss()
        hotkeys.unregister()
      case .enableHotkey, .restoreHotkey:
        try hotkeys.setEnabled(request.action == .enableHotkey)
      case .toggle where mode != .hidden: requestOSLockAndDismiss()
      case .lock, .show, .preview, .toggle, .begin: try begin(request)
      case .finish:
        if let id = request.id, commands.remove(id) != nil {
          if request.keep == true { manual = true }
          if commands.isEmpty && !manual && canUpdateDisplay() {
            dismiss()
          } else {
            syncGuard()
          }
        }
      }
      return Reply(
        mode: mode, shortcuts: hotkeys.status, theme: preference.theme, keepAwake: keepAwake,
        awakeActive: power.active, activeTheme: lastResolvedTheme,
        lockExit: hold == nil ? lockExit : .requested,
        settings: preference, awakeReason: awakeReason, remainingMinutes: remainingMinutes)
    } catch {
      return Reply(mode: mode, shortcuts: hotkeys.status, error: .wrap(error))
    }
  }
}
