import ApplicationServices
import Foundation

public enum Session: String, Codable {
  case unlocked
  case screenLocked = "screen_locked"
  case offConsole = "off_console"

  public static func classify(console: Bool, loggedIn: Bool, locked: Bool?) -> Self {
    guard console, loggedIn else { return .offConsole }
    // WindowServer typically omits the lock flag in an unlocked GUI session.
    return locked == true ? .screenLocked : .unlocked
  }
}

public protocol SessionDetecting { func current() -> Session }
public struct LiveSessionDetector: SessionDetecting {
  public init() {}
  public func current() -> Session {
    guard let info = CGSessionCopyCurrentDictionary() as? [String: Any],
      info[kCGSessionUserIDKey] as? UInt32 == getuid()
    else { return .offConsole }
    let lock = info["CGSSessionScreenIsLocked"]
    if lock != nil && lock as? Bool == nil { return .offConsole }
    return Session.classify(
      console: info[kCGSessionOnConsoleKey] as? Bool == true,
      loggedIn: info[kCGSessionLoginDoneKey] as? Bool == true,
      locked: lock as? Bool)
  }
}

public struct Permissions: Codable {
  public let accessibility, input_monitoring: Bool
  public init(accessibility: Bool, input: Bool) {
    self.accessibility = accessibility
    input_monitoring = input
  }
}
public protocol PermissionChecking { func read() -> Permissions }
public struct LivePermissions: PermissionChecking {
  public init() {}
  public func read() -> Permissions {
    Permissions(accessibility: AXIsProcessTrusted(), input: CGPreflightListenEventAccess())
  }
}

public enum ExecutionMode: String { case passthrough, shield }
public struct ExecutionGate {
  let detector: SessionDetecting
  public init(_ detector: SessionDetecting) { self.detector = detector }
  public func mode(shield: Bool) throws -> ExecutionMode {
    let session = detector.current()
    guard session == .unlocked else {
      throw CurtainError(
        session.rawValue, "An unlocked local desktop is required.",
        "Ask the user to unlock macOS at the console, then retry.")
    }
    return shield ? .shield : .passthrough
  }
}

public protocol ScreenLockController {
  @discardableResult func lock() -> Bool
}

public enum InputKind {
  case key, click, scroll
  case movement(Double, Double)
}
public struct Input {
  public let kind: InputKind
  public let pid, userData: Int64
  public init(_ kind: InputKind, pid: Int64, userData: Int64 = 0) {
    self.kind = kind
    self.pid = pid
    self.userData = userData
  }
}
public protocol InputMonitoring: AnyObject {
  func start(_ handler: @escaping (Input?) -> Void) throws
  func stop()
}

public struct PhysicalTakeoverFilter {
  public enum Decision { case syntheticIgnored, belowThreshold, humanTakeover }
  private var distance = 0.0
  private let allowSynthetic: Bool
  public init(allowSynthetic: Bool = true) { self.allowSynthetic = allowSynthetic }
  public mutating func classify(_ input: Input) -> Decision {
    if input.userData == 0x4143_5552 || (allowSynthetic && input.pid > 0) {
      return .syntheticIgnored
    }
    if case .movement(let x, let y) = input.kind {
      distance += hypot(x, y)
      if distance <= 6 { return .belowThreshold }
    }
    return .humanTakeover
  }
}

/// A single disarm byte means Guardian finished normally. EOF or I/O loss while armed is abnormal.
public struct WatchdogPolicy {
  public static let disarm = Data([0])
  private let locker: ScreenLockController

  public init(locker: ScreenLockController) { self.locker = locker }

  public func finish(message: Data?) -> Bool {
    if message == Self.disarm { return true }
    return locker.lock()
  }
}
