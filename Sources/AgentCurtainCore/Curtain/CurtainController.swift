import Foundation

public enum CurtainMode: String, Codable { case hidden, privacy, preview }

public protocol CurtainDisplaying: AnyObject {
  func show(mode: CurtainMode, reason: String?, remaining: Int?) throws
  func countdown(_ seconds: Int)
  func hide()
}

public struct Request: Codable {
  public enum Action: String, Codable {
    case status, show, lock, hide, preview, stop, enableHotkey, restoreHotkey
  }
  public let action: Action
  public let duration: Int?
  public let reason: String?
  public init(_ action: Action, duration: Int? = nil, reason: String? = nil) {
    self.action = action
    self.duration = duration
    self.reason = reason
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
  public init(
    mode: CurtainMode = .hidden, shortcuts: HotkeyStatus? = nil, error: CurtainError? = nil
  ) {
    self.mode = mode
    self.shortcuts = shortcuts
    self.error = error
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
  private var deadline: TimeInterval?
  private var reason: String?
  private var seconds: Int? { deadline.map { max(0, Int(ceil($0 - now()))) } }
  public init(
    display: CurtainDisplaying, session: SessionDetecting, hotkeys: HotkeyManager,
    now: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
  ) {
    self.display = display
    self.session = session
    self.hotkeys = hotkeys
    self.now = now
  }
  public func dismiss() {
    if mode != .hidden { display.hide() }
    mode = .hidden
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
    guard mode != .hidden else { return }
    do { try display.show(mode: mode, reason: reason, remaining: seconds) } catch {
      dismiss()
      throw error
    }
  }
  public func handle(_ request: Request) -> Reply {
    do {
      switch request.action {
      case .status: break
      case .hide: dismiss()
      case .stop:
        dismiss()
        hotkeys.unregister()
        stopping = true
      case .enableHotkey, .restoreHotkey:
        try hotkeys.setEnabled(request.action == .enableHotkey)
      case .lock, .show, .preview:
        try requireDesktop(session)
        if let text = request.reason { try Request.validate(reason: text) }
        if request.action == .preview {
          guard mode != .privacy else {
            throw CurtainError(
              "already_visible", "The curtain is already visible.", "Dismiss it first.")
          }
          let duration = request.duration ?? 4
          guard (1...60).contains(duration) else {
            throw CurtainError("duration", "Expected 1 to 60 seconds.", "Try preview --duration 4.")
          }
          mode = .preview
          deadline = now() + Double(duration)
        } else {
          mode = .privacy
          deadline = nil
        }
        reason = request.reason
        try refreshDisplays()
      }
      return Reply(mode: mode, shortcuts: hotkeys.status)
    } catch {
      return Reply(mode: mode, shortcuts: hotkeys.status, error: .wrap(error))
    }
  }
}
