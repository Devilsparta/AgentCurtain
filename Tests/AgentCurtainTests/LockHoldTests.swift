import Foundation
import Testing

@testable import AgentCurtainCore

struct LockHoldTests {
  @Test(arguments: LockExitTests.Exit.allCases)
  func deadlineStartsWithLockSignal(_ exit: LockExitTests.Exit) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    exit.trigger(f)
    #expect(!f.power.active && f.desktop.visible && f.locker.calls == 1)
    f.now = 0.5
    f.controller.sessionChanged(.screenLocked)
    f.now = 1.5
    f.controller.sessionChanged(.inactive)
    f.now = 2.499
    f.controller.tick()
    #expect(f.desktop.freezeCount == 0 && f.desktop.hideCount == 0)
    f.now = 2.5
    f.controller.tick()
    #expect(f.desktop.freezeCount == 1 && f.desktop.visible && f.desktop.lockHints == 0)
    #expect(f.controller.nextTickDelay == nil)
    f.now = 10_800
    f.controller.sessionChanged(.screenLocked)
    f.controller.tick()
    exit.trigger(f)
    #expect(f.locker.calls == 1 && f.power.acquisitions == 1 && f.power.releases == 1)
    #expect(f.desktop.freezeCount == 1 && f.desktop.hideCount == 0)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.controller.mode == .hidden && f.desktop.hideCount == 1 && !f.desktop.restoredFocus)
  }

  @Test(
    arguments: [SessionEvent.screenLocked, .inactive],
    [SessionEvent.screenUnlocked, .active])
  func unlockBeforeAndAfterFreeze(_ start: SessionEvent, _ end: SessionEvent) throws {
    for duration in [0.5, 10_800.0] {
      let f = Fixture()
      let id = UUID()
      _ = f.controller.handle(Request(.begin, id: id))
      f.controller.sessionChanged(start)
      #expect(f.desktop.visible && !f.power.active && f.locker.calls == 0)
      #expect(f.controller.handle(Request(.status, id: id)).error?.code == "curtain_dismissed")
      _ = f.controller.handle(Request(.finish, id: id))
      #expect(f.desktop.hideCount == 0 && !f.controller.canTerminate)
      f.now = duration
      // The notification can lead WindowServer. An old unlocked sample isn't an unlock.
      f.controller.tick()
      try f.controller.refreshDisplays()
      f.controller.refreshPlayback()
      #expect(f.desktop.visible && f.desktop.covers == 1)
      #expect(f.desktop.freezeCount == (duration < 2 ? 0 : 1))
      #expect(f.controller.handle(Request(.configure, change: .fps(.promotion))).error != nil)
      f.controller.sessionChanged(end)
      f.controller.sessionChanged(end)
      #expect(f.controller.mode == .hidden && !f.desktop.visible && f.desktop.hideCount == 1)
      #expect(!f.desktop.restoredFocus && f.controller.nextTickDelay == nil)
      _ = f.controller.handle(Request(.show))
      f.now += 3
      f.controller.tick()
      #expect(f.power.active && f.desktop.visible && f.desktop.covers == 2)
      #expect(f.desktop.freezeCount == (duration < 2 ? 0 : 1))
    }
  }

  @Test func pollingAlone() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.desktop.state = .screenLocked
    f.controller.tick()
    #expect(f.desktop.visible && !f.power.active && f.controller.remainingMinutes == nil)
    f.now = 1.99
    f.controller.tick()
    #expect(f.desktop.freezeCount == 0)
    f.now = 2
    f.controller.tick()
    f.controller.tick()
    #expect(f.desktop.freezeCount == 1 && f.desktop.visible)
    f.desktop.state = .unlocked
    f.controller.tick()
    #expect(f.controller.mode == .hidden && f.desktop.hideCount == 1 && !f.desktop.restoredFocus)
  }

  @Test(arguments: [false, true]) func sleepRetainsWindow(_ frozen: Bool) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    if frozen {
      f.controller.sessionChanged(.screenLocked)
      f.now = 2
      f.controller.tick()
    }
    f.controller.sessionChanged(.sleep)
    f.controller.sessionChanged(.sleep)
    #expect(f.desktop.freezeCount == 1 && f.desktop.visible && !f.power.active)
    #expect(f.controller.nextTickDelay == nil)
    f.controller.sessionChanged(.active)
    #expect(f.controller.mode == .hidden && f.desktop.hideCount == 1)
  }

  @Test(arguments: [Request.Action.hide, .stop, nil], [0.2, 2.1])
  func explicitCleanup(_ action: Request.Action?, _ duration: Double) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.controller.sessionChanged(.inactive)
    f.now = duration
    f.controller.tick()
    if let action {
      _ = f.controller.handle(Request(action))
    } else {
      f.controller.sessionChanged(.powerOff)
    }
    #expect(f.controller.mode == .hidden && f.desktop.hideCount == 1)
    #expect(!f.power.active && f.controller.canTerminate && f.controller.nextTickDelay == nil)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.desktop.hideCount == 1)
  }

  @Test func unlockMustNotRemoveUnrelatedCover() {
    #expect(SessionEvent.screenUnlocked.rawValue == "com.apple.screenIsUnlocked")
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.controller.sessionChanged(.active)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.desktop.visible && f.power.active)
    f.controller.requestOSLockAndDismiss()
    f.controller.sessionChanged(.active)
    #expect(f.desktop.visible && !f.power.active)
  }

  @Test(arguments: [Request.Action.status, .toggle])
  func missedUnlockAfterPollingStops(_ action: Request.Action) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.desktop.state = .screenLocked
    f.controller.sessionChanged(.screenLocked)
    f.now = 2
    f.controller.tick()
    #expect(f.controller.nextTickDelay == nil && f.desktop.visible)
    f.desktop.state = .unlocked
    #expect(f.controller.handle(Request(action)).mode == .hidden)
    #expect(f.locker.calls == 0 && f.desktop.hideCount == 1 && !f.desktop.restoredFocus)
  }

  @Test func transientMissingSessionCannotConfirmALockRequest() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.controller.requestOSLockAndDismiss()
    f.desktop.state = .offConsole
    f.controller.tick()
    f.now = 3
    f.desktop.state = .unlocked
    f.controller.tick()
    #expect(f.controller.lockExit == .manual && f.desktop.lockHints == 1)
    #expect(f.desktop.visible && f.desktop.freezeCount == 0 && !f.power.active)
    f.controller.sessionChanged(.inactive)
    f.now += 2
    f.controller.tick()
    #expect(f.desktop.freezeCount == 1 && f.desktop.visible)
    f.controller.sessionChanged(.active)
    #expect(f.controller.mode == .hidden)
  }

  @Test func commandFinishesBeforeLockNotification() {
    let f = Fixture()
    let id = UUID()
    _ = f.controller.handle(Request(.begin, id: id))
    f.desktop.state = .screenLocked
    _ = f.controller.handle(Request(.finish, id: id))
    #expect(f.desktop.visible && !f.power.active && f.desktop.hideCount == 0)
  }
}
