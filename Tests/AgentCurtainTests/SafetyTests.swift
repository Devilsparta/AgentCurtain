import Foundation
import Testing

@testable import AgentCurtainCore

struct SafetyTests {
  @Test func threeStatesAndLockPrecedence() throws {
    let f = Fixture()
    func report(_ reply: Reply) -> StatusReport {
      StatusReport(session: f.desktop, permissions: f.desktop, store: f.store, reply: reply)
    }
    #expect(report(f.controller.handle(Request(.status))).state == .unlocked)
    let active = f.controller.handle(Request(.toggle))
    let cover = report(active)
    #expect(cover.state == .curtainActive && cover.curtain_visible && !cover.os_screen_locked)
    f.desktop.state = .screenLocked
    let locked = report(active)
    #expect(locked.state == .osScreenLocked && locked.os_screen_locked && !locked.curtain_visible)
    let object = try #require(JSONSerialization.jsonObject(with: encode(locked)) as? [String: Any])
    #expect(object["state"] as? String == "os_screen_locked")
    #expect(!locked.desktop_available && locked.guidance != nil)
    f.desktop.state = .offConsole
    #expect(report(active).state == nil)
    #expect(!report(active).desktop_available)
  }

  @Test(arguments: ["q", "W", "h", "m"]) func commandOnlyDoesNotDismiss(_ key: String) {
    #expect(CurtainInteraction.key(escape: false, commandOnly: true, character: key) == .consume)
    #expect(CurtainInteraction.key(escape: false, commandOnly: false, character: key) == .forward)
  }

  @Test func escapeAndGlobalToggle() {
    let f = Fixture()
    f.manager.start()
    #expect(f.manager.status.configured == ["⌃⌘L"])
    #expect(f.controller.handle(Request(.toggle)).mode == .active)
    #expect(CurtainInteraction.key(escape: true, commandOnly: false, character: nil) == .dismiss)
    #expect(f.controller.handle(Request(.toggle)).lockExit == .requested)
    #expect(f.desktop.visible)
    #expect(CurtainInteraction.key(escape: false, commandOnly: false, character: "q") == .forward)
  }

  @Test func customToggleAndSystemReservation() throws {
    let config = try decode(CurtainConfig.self, Data(#"{"key":"p"}"#.utf8))
    let f = Fixture()
    f.store.config = config
    f.manager.start()
    #expect(f.keys.active == ["P"])
    #expect(f.manager.status.configured == ["⌃⌘P"])
    #expect(throws: CurtainError.self) { try CurtainConfig(key: "q").validated() }
    #expect(throws: CurtainError.self) { try CurtainConfig(additional: "p", key: "P").validated() }
  }

  @Test func explicitStopOnlyWhileCovered() {
    let f = Fixture()
    #expect(f.controller.canTerminate)
    _ = f.controller.handle(Request(.show))
    #expect(!f.controller.canTerminate)
    #expect(!CurtainInteraction.shouldTerminate(visible: true, explicit: false, powerOff: false))
    #expect(CurtainInteraction.shouldTerminate(visible: true, explicit: true, powerOff: false))
    #expect(CurtainInteraction.shouldTerminate(visible: true, explicit: false, powerOff: true))
    _ = f.controller.handle(Request(.stop))
    #expect(f.controller.canTerminate)
  }

  @Test(arguments: [SessionEvent.screenLocked, .inactive, .sleep, .powerOff])
  func dismissalBeforeNextPoll(_ event: SessionEvent) {
    let f = Fixture()
    #expect(SessionEvent.screenLocked.rawValue == "com.apple.screenIsLocked")
    _ = f.controller.handle(Request(.preview))
    f.controller.sessionChanged(event)
    #expect(!f.desktop.visible)
    #expect(f.controller.mode == .hidden)
    f.controller.tick()
    #expect(!f.desktop.visible)
  }

  @Test func multiDisplayLayoutAndAccidentalClicks() throws {
    let frames = [
      CGRect(x: 0, y: 0, width: 1440, height: 900),
      CGRect(x: -1920, y: 120, width: 1920, height: 1080),
      CGRect(x: 0, y: 900, width: 1280, height: 720),
    ]
    let layouts = try CoverLayout.screens(frames)
    #expect(layouts.map(\.frame) == frames)
    for layout in layouts {
      #expect(layout.corner.contains(layout.button))
      let center = CGPoint(x: layout.frame.width / 2, y: layout.frame.height / 2)
      #expect(layout.pointer(at: center, revealed: true) == .absorb)
      let exit = CGPoint(x: layout.button.midX, y: layout.button.midY)
      #expect(layout.pointer(at: exit, revealed: false) == .absorb)
      #expect(layout.pointer(at: exit, revealed: true) == .exitButton)
      #expect(
        layout.pointer(at: CGPoint(x: layout.frame.width - 1, y: 1), revealed: true) == .absorb)
    }
    #expect(throws: CurtainError.self) { try CoverLayout.screens([]) }
    #expect(throws: CurtainError.self) { try CoverLayout.screens([.zero]) }
  }
}

struct ExecutionTests {
  @Test(arguments: [true, false]) func temporaryCurtain(_ keep: Bool) throws {
    let f = Fixture()
    let runner = MockCommand()
    let args = try Arguments(["exec", keep ? "--keep-curtain" : "--curtain", "--", "tool"])
    runner.during = { #expect(f.desktop.visible) }
    let result = try execute(
      args, detector: f.desktop, runner: runner, control: f.controller.handle)
    #expect(result.exit_code == 37)
    #expect(f.desktop.visible == keep)
    #expect(result.curtain_visible == keep)
  }

  @Test func manualCurtainIsPreserved() throws {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    let args = try Arguments(["exec", "--curtain", "--", "tool"])
    let result = try execute(
      args, detector: f.desktop, runner: MockCommand(), control: f.controller.handle)
    #expect(result.curtain_visible == true)
    #expect(f.desktop.covers == 1)
  }

  @Test func staleCleanupAndConcurrency() {
    let f = Fixture()
    let a = UUID()
    let b = UUID()
    _ = f.controller.handle(Request(.begin, id: a))
    _ = f.controller.handle(Request(.begin, id: b))
    _ = f.controller.handle(Request(.finish, id: b))
    #expect(f.desktop.visible)
    _ = f.controller.handle(Request(.hide))
    _ = f.controller.handle(Request(.show))
    _ = f.controller.handle(Request(.finish, id: a))
    #expect(f.desktop.visible)
  }

  @Test func dismissalStopsSupervisionWithoutReopening() throws {
    let f = Fixture()
    let runner = MockCommand()
    runner.during = { _ = f.controller.handle(Request(.hide)) }
    let args = try Arguments(["exec", "--curtain", "--keep-curtain", "--", "tool"])
    #expect {
      try execute(args, detector: f.desktop, runner: runner, control: f.controller.handle)
    } throws: { ($0 as? CurtainError)?.code == "curtain_dismissed" }
    #expect(!f.desktop.visible)
    #expect(f.desktop.covers == 1)
  }

  @Test func lockedBeforeLaunch() throws {
    let f = Fixture()
    f.desktop.state = .screenLocked
    let runner = MockCommand()
    let args = try Arguments(["exec", "--curtain", "--", "tool"])
    #expect {
      try execute(args, detector: f.desktop, runner: runner, control: f.controller.handle)
    } throws: { ($0 as? CurtainError)?.code == "os_screen_locked" }
    #expect(!runner.ran && f.desktop.covers == 0)
  }

  @Test func lockedDuringTask() throws {
    let f = Fixture()
    let runner = MockCommand()
    runner.during = { f.desktop.state = .screenLocked }
    let args = try Arguments(["exec", "--curtain", "--", "tool"])
    #expect {
      try execute(args, detector: f.desktop, runner: runner, control: f.controller.handle)
    } throws: { ($0 as? CurtainError)?.code == "os_screen_locked" }
    #expect(f.desktop.visible && !f.power.active)
    f.desktop.state = .unlocked
    f.controller.tick()
    #expect(!f.desktop.visible && !f.desktop.restoredFocus)
  }

  @Test func unavailableDisplayBlocksCommand() throws {
    let f = Fixture()
    f.desktop.broken = true
    let runner = MockCommand()
    let args = try Arguments(["exec", "--curtain", "--", "tool"])
    #expect(throws: CurtainError.self) {
      try execute(args, detector: f.desktop, runner: runner, control: f.controller.handle)
    }
    #expect(!runner.ran && !f.desktop.visible)
  }
}
