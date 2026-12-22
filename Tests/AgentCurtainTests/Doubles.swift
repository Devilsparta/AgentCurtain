import Foundation

@testable import AgentCurtainCore

final class MockDesktop: CurtainDisplaying, SessionDetecting, PermissionChecking {
  var state = Session.unlocked
  var broken = false
  var visible = false
  var hideCount = 0
  var freezeCount = 0
  func freezeForLock() { freezeCount += 1 }
  var lockHints = 0
  func showLockHint() { lockHints += 1 }
  var speed: MotionSpeed?
  var rate: FrameRate?
  func configure(speed: MotionSpeed, rate: FrameRate) {
    self.speed = speed
    self.rate = rate
  }
  var covers = 0
  var remaining: Int?
  var text: String?
  func current() -> Session { state }
  func trusted() -> Bool { false }
  var theme: Theme?
  func show(mode: CurtainMode, theme: Theme, reason: String?, remaining: Int?) throws {
    self.theme = theme
    covers += 1
    if broken { throw CurtainError("display", "No screens.") }
    visible = true
    text = reason
    self.remaining = remaining
  }
  var restoredFocus = false
  func hide(restoreFocus: Bool) {
    restoredFocus = restoreFocus
    hideCount += 1
    visible = false
    text = nil
  }
  func countdown(_ seconds: Int) { remaining = seconds }
}

final class MockConfig: ConfigStore {
  var config = CurtainConfig()
  var writes = 0
  var writable = true
  func load() -> CurtainConfig { config }
  func save(_ value: CurtainConfig) throws {
    guard writable else { throw CurtainError("write", "Cannot save.") }
    config = value
    writes += 1
  }
}
final class MockRegistry: ShortcutRegistering {
  var active: [String] = []
  var conflict: String?
  func register(letter: String) throws {
    if letter == conflict { throw CurtainError("conflict", "In use.") }
    active.append(letter)
  }
  func unregisterAll() { active.removeAll() }
}
final class MockPower: DisplaySleepPreventing {
  var active = false
  var available = true
  var acquisitions = 0
  var releases = 0
  func acquire() {
    acquisitions += 1
    active = available
  }
  func release() {
    releases += 1
    active = false
  }
}
final class MockScreenLocker: ScreenLockControlling {
  var calls = 0
  var succeeds = true
  var onRequest: (() -> Void)?
  func lockScreen() -> Bool {
    calls += 1
    onRequest?()
    return succeeds
  }
}
final class Fixture {
  let locker = MockScreenLocker()
  let power = MockPower()
  let desktop = MockDesktop()
  let store = MockConfig()
  let keys = MockRegistry()
  var now = 0.0
  var reading = PowerReading(source: .ac, percent: 80)
  lazy var manager = HotkeyManager(store: store, registry: keys)
  lazy var controller = CurtainController(
    display: desktop, session: desktop, hotkeys: manager, power: power, screenLocker: locker,
    readPower: { [unowned self] in self.reading },
    now: { [unowned self] in self.now })
}
final class MockCommand: CommandRunning {
  var ran = false
  var received = [String]()
  var during: (() -> Void)?
  func run(_ args: Arguments, check: () throws -> Void) throws -> Int32 {
    ran = true
    received = args.child
    during?()
    try check()
    return 37
  }
}
