import AgentCurtainCore
import Darwin
import Foundation

/// Only the menu app can request a lock. The controller releases display power first.
struct SystemScreenLocker: ScreenLockControlling {
  func lockScreen() -> Bool {
    let path = "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login"
    if let framework = dlopen(path, RTLD_LAZY | RTLD_LOCAL) {
      defer { dlclose(framework) }
      if let symbol = dlsym(framework, "SACLockScreenImmediate") {
        let request = unsafeBitCast(symbol, to: (@convention(c) () -> Int32).self)
        return request() == 0
      }
    }

    // Display sleep can leave an unlocked session. Prompt for native locking even
    // when the fallback launches successfully and let session events confirm it.
    let sleep = Process()
    sleep.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
    sleep.arguments = ["displaysleepnow"]
    try? sleep.run()
    return false
  }
}
