import Foundation

@testable import AgentCurtainCore

final class MockDesktop: CurtainDisplaying, SessionDetecting, PermissionChecking {
  var state = Session.unlocked
  var broken = false
  var visible = false
  var covers = 0
  var remaining: Int?
  var text: String?
  func current() -> Session { state }
  func trusted() -> Bool { false }
  func show(mode: CurtainMode, reason: String?, remaining: Int?) throws {
    covers += 1
    if broken { throw CurtainError("display", "No screens.") }
    visible = true
    text = reason
    self.remaining = remaining
  }
  func hide() {
    visible = false
    text = nil
  }
  func countdown(_ seconds: Int) { remaining = seconds }
}

final class MockConfig: ConfigStore {
  var config = ShortcutConfig()
  var writes = 0
  var writable = true
  func load() -> ShortcutConfig { config }
  func save(_ value: ShortcutConfig) throws {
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
final class Fixture {
  let desktop = MockDesktop()
  let store = MockConfig()
  let keys = MockRegistry()
  var now = 0.0
  lazy var manager = HotkeyManager(store: store, registry: keys)
  lazy var controller = CurtainController(
    display: desktop, session: desktop, hotkeys: manager, now: { [unowned self] in self.now })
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
