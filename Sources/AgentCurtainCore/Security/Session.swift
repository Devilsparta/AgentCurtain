import ApplicationServices
import Foundation

public enum Session: String, Codable {
  case unlocked
  case screenLocked = "os_screen_locked"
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
