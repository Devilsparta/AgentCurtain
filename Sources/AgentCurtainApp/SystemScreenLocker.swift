import AgentCurtainCore
import Darwin
import Foundation

/// Only the menu app can request a lock. The controller releases display power first.
struct SystemScreenLocker: ScreenLockControlling, Sendable {
  private typealias RequestLock = @convention(c) () -> Int32
  // Keep the framework loaded for the lifetime of its function pointer.
  private static let request: RequestLock? = {
    let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
    guard let framework = dlopen(path, RTLD_LAZY | RTLD_LOCAL) else { return nil }
    guard let symbol = dlsym(framework, "SACLockScreenImmediate") else {
      dlclose(framework)
      return nil
    }
    return unsafeBitCast(symbol, to: RequestLock.self)
  }()

  init() { _ = Self.request }

  func lockScreen() -> Bool {
    if let request = Self.request { return request() == 0 }

    // Display sleep can leave an unlocked session. Prompt for native locking even
    // when the fallback launches successfully and let session events confirm it.
    let sleep = Process()
    sleep.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    sleep.arguments = ["displaysleepnow"]
    try? sleep.run()
    return false
  }
}
