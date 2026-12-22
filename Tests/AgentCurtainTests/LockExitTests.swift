import Foundation
import Testing

@testable import AgentCurtainCore

struct LockExitTests {
  enum Exit: CaseIterable {
    case escape, shortcut, button

    func trigger(_ f: Fixture) {
      switch self {
      case .escape:
        let response = CurtainInteraction.key(escape: true, commandOnly: false, character: nil)
        if response == .dismiss { f.controller.requestOSLockAndDismiss() }
      case .shortcut:
        _ = f.controller.handle(Request(.toggle))
      case .button:
        let layout = CoverLayout(frame: CGRect(x: 0, y: 0, width: 1600, height: 900))
        let center = CGPoint(x: layout.button.midX, y: layout.button.midY)
        if layout.pointer(at: center, revealed: true) == .exitButton {
          f.controller.requestOSLockAndDismiss()
        }
      }
    }
  }

  private func report(_ f: Fixture) -> StatusReport {
    StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store,
      reply: f.controller.handle(Request(.status)))
  }

  @Test(arguments: Exit.allCases) func lockBeforeHiding(_ exit: Exit) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    #expect(f.power.active)
    f.locker.onRequest = { [unowned f] in
      #expect(!f.power.active && f.power.releases == 1)
      #expect(f.desktop.visible && f.desktop.hideCount == 0)
    }
    exit.trigger(f)
    exit.trigger(f)
    f.controller.tick()
    let waiting = report(f)
    #expect(waiting.lock_pending && waiting.curtain_visible && !waiting.desktop_available)
    #expect(waiting.state == .curtainActive && !waiting.os_screen_locked)
    #expect(!f.controller.canTerminate)
    #expect(f.locker.calls == 1 && f.desktop.hideCount == 0)
    f.desktop.state = .screenLocked
    f.controller.sessionChanged(.screenLocked)
    let locked = report(f)
    #expect(locked.state == .osScreenLocked && locked.os_screen_locked)
    #expect(!locked.curtain_visible && !locked.lock_pending)
    #expect(f.desktop.visible && f.desktop.hideCount == 0)
    #expect(!f.desktop.restoredFocus)
    #expect(!f.power.active && f.power.releases == 1)
    f.desktop.state = .unlocked
    f.controller.tick()
    #expect(report(f).state == .unlocked && !f.desktop.visible)
    #expect(f.desktop.hideCount == 1 && !f.desktop.restoredFocus)
  }

  @Test(arguments: Exit.allCases) func previewReturnsToDesktop(_ exit: Exit) {
    let f = Fixture()
    _ = f.controller.handle(Request(.preview))
    exit.trigger(f)
    #expect(!f.desktop.visible && !f.power.active)
    #expect(f.locker.calls == 0 && report(f).state == .unlocked)
    #expect(f.desktop.restoredFocus)
  }

  @Test func previewTimeoutAndPromotion() {
    let f = Fixture()
    _ = f.controller.handle(Request(.preview))
    f.now = 5
    f.controller.tick()
    #expect(f.locker.calls == 0 && !f.desktop.visible)
    _ = f.controller.handle(Request(.preview))
    _ = f.controller.handle(Request(.show))
    Exit.escape.trigger(f)
    f.now = 11
    f.controller.tick()
    #expect(f.locker.calls == 1 && f.desktop.visible && f.desktop.lockHints == 1)
    #expect(f.controller.lockExit == .manual)
  }

  @Test(arguments: [Request.Action.hide, .stop]) func failedRequestAllowsExplicitCLIExit(
    _ action: Request.Action
  ) throws {
    let f = Fixture()
    f.locker.succeeds = false
    _ = f.controller.handle(Request(.lock))
    Exit.button.trigger(f)
    #expect(f.controller.lockExit == .manual && f.desktop.lockHints == 1)
    f.controller.sessionChanged(.sleep)
    f.desktop.state = .offConsole
    f.controller.tick()
    try f.controller.refreshDisplays()
    f.desktop.state = .unlocked
    f.now = 90
    f.controller.tick()
    #expect(f.desktop.visible && !f.power.active && f.desktop.hideCount == 0)
    try f.controller.refreshDisplays()
    #expect(f.desktop.lockHints == 1 && f.desktop.freezeCount == 1)
    #expect(f.controller.handle(Request(action)).mode == .hidden)
    #expect(f.desktop.hideCount == 1 && f.locker.calls == 1)
    #expect(!report(f).lock_pending)
  }

  @Test func refreshAndLateCleanupNeverUncoverPendingLock() {
    let f = Fixture()
    let id = UUID()
    _ = f.controller.handle(Request(.begin, id: id))
    Exit.shortcut.trigger(f)
    #expect(f.controller.handle(Request(.status, id: id)).error != nil)
    _ = f.controller.handle(Request(.finish, id: id))
    for action in [Request.Action.show, .begin, .preview, .setTheme, .setAwake] {
      #expect(f.controller.handle(Request(action)).error?.code == "lock_pending")
    }
    f.desktop.broken = true
    #expect(throws: CurtainError.self) { try f.controller.refreshDisplays() }
    #expect(f.desktop.visible && f.desktop.hideCount == 0 && !f.power.active)
    f.controller.sessionChanged(.inactive)
    #expect(f.desktop.hideCount == 0 && report(f).lock_pending)
    f.controller.sessionChanged(.active)
    #expect(f.desktop.hideCount == 1 && !report(f).lock_pending)
  }

  @Test func lockArrivesDuringRequest() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.locker.succeeds = false
    f.locker.onRequest = { [unowned f] in f.controller.sessionChanged(.screenLocked) }
    Exit.escape.trigger(f)
    #expect(f.controller.lockExit == nil && f.desktop.lockHints == 0)
    #expect(f.desktop.hideCount == 0 && f.desktop.visible)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.desktop.hideCount == 1)
  }

  @Test func nativeShortcutAndPolling() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.controller.sessionChanged(.screenLocked)
    #expect(f.locker.calls == 0 && f.desktop.hideCount == 0)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.desktop.hideCount == 1)
    _ = f.controller.handle(Request(.show, keepAwake: false))
    Exit.escape.trigger(f)
    f.desktop.state = .screenLocked
    f.controller.tick()
    #expect(f.desktop.hideCount == 1 && !f.power.active && f.locker.calls == 1)
    f.desktop.state = .unlocked
    f.controller.tick()
    #expect(f.desktop.hideCount == 2)
  }

  @Test func socketToggleWaitsForConfirmation() throws {
    let f = Fixture()
    let dir = "/tmp/ac-test-" + UUID().uuidString
    defer { try? FileManager.default.removeItem(atPath: dir) }
    let socket = dir + "/daemon.sock"
    let server = try DaemonServer(path: socket, handler: f.controller.handle)
    let client = DaemonClient(path: socket)
    try withExtendedLifetime(server) { () throws -> Void in
      #expect(try client.call(Request(.toggle)).mode == .active)
      let exiting = try client.call(Request(.toggle))
      #expect(exiting.lockExit == .requested && exiting.awakeActive == false)
      #expect(try client.call(Request(.status)).mode == .active)
      #expect(f.desktop.visible && f.locker.calls == 1)
      f.controller.sessionChanged(.screenLocked)
      #expect(try client.call(Request(.status)).mode == .active)
      f.controller.sessionChanged(.screenUnlocked)
      #expect(try client.call(Request(.status)).mode == .hidden)
    }
  }

  @Test func interruptedChildCannotExposeDesktop() throws {
    let f = Fixture()
    let runner = MockCommand()
    runner.during = { Exit.escape.trigger(f) }
    let args = try Arguments(["exec", "--curtain", "--", "tool"])
    #expect {
      try execute(args, detector: f.desktop, runner: runner, control: f.controller.handle)
    } throws: { ($0 as? CurtainError)?.code == "curtain_dismissed" }
    #expect(f.desktop.visible && f.desktop.hideCount == 0)
    #expect(!f.power.active && f.locker.calls == 1)
  }

  @Test func labelsAndWireCompatibility() throws {
    #expect(CurtainMode.active.exitLabel(chinese: true) == "锁屏并退出 (Esc)")
    #expect(CurtainMode.active.exitLabel(chinese: false) == "Lock Mac (Esc)")
    #expect(CurtainMode.preview.exitLabel(chinese: true) == "退出预览 (Esc)")
    #expect(CurtainMode.preview.exitLabel(chinese: false) == "Exit preview (Esc)")
    let old = try decode(Reply.self, Data(#"{"mode":"privacy"}"#.utf8))
    #expect(old.mode == .active && old.lockExit == nil)
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    Exit.escape.trigger(f)
    let data = try #require(JSONSerialization.jsonObject(with: encode(report(f))) as? [String: Any])
    #expect(data["lock_pending"] as? Bool == true)
    #expect(data["mode"] as? String == "privacy")
    #expect(data["security"] as? String == report(f).security)
  }
}
