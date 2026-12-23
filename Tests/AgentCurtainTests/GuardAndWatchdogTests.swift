import Foundation
import Testing
import os

@testable import AgentCurtainCore

struct GuardPolicyTests {
  @Test func presentationOptionsStateMachine() {
    let f = Fixture()
    var transitions = [CurtainGuardState]()
    f.controller.onGuardChange = { transitions.append($0) }

    // Hidden initially -> normal presentation, no focus reclaim, no watchdog.
    #expect(f.controller.guardState == .inactive)

    // Preview must never lock presentationOptions, reclaim focus, or run watchdog.
    #expect(f.controller.handle(Request(.preview)).mode == .preview)
    #expect(f.controller.guardState == .inactive)
    #expect(transitions.isEmpty)

    // Full curtain activates presentation lockdown, focus guard, and watchdog.
    #expect(f.controller.handle(Request(.show)).mode == .active)
    #expect(
      f.controller.guardState
        == CurtainGuardState(
          presentationLock: .fullCurtain, reclaimFocus: true, watchdogActive: true))
    #expect(transitions.count == 1)

    // Local exit (Esc / ⌃⌘L / corner button) must clear presentationOptions BEFORE calling lockScreen().
    f.locker.onRequest = { [unowned f] in
      #expect(f.controller.guardState == .inactive)
      #expect(f.controller.guardState.presentationLock == .normal)
      #expect(!f.controller.guardState.reclaimFocus)
      #expect(!f.controller.guardState.watchdogActive)
    }
    f.controller.requestOSLockAndDismiss()
    #expect(f.locker.calls == 1)
    #expect(f.controller.guardState == .inactive)
    #expect(transitions.last == .inactive)

    // Unlock dismisses and keeps guard inactive.
    f.controller.sessionChanged(.screenLocked)
    #expect(f.controller.guardState == .inactive)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.controller.mode == .hidden && f.controller.guardState == .inactive)
  }

  @Test func manualLockFallbackAndDirectOSLockClearPresentationImmediately() {
    let f = Fixture()
    f.locker.succeeds = false
    _ = f.controller.handle(Request(.lock))
    #expect(f.controller.guardState.presentationLock == .fullCurtain)

    // Failed lock request falls back to .manual lock hint, presentation options remain cleared.
    f.controller.requestOSLockAndDismiss()
    #expect(f.controller.lockExit == .manual)
    #expect(f.controller.guardState == .inactive)

    // Explicit hide resets cleanly; re-activating re-locks presentation options.
    _ = f.controller.handle(Request(.hide))
    _ = f.controller.handle(Request(.toggle))
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    #expect(f.controller.guardState.watchdogActive)

    // Direct ⌃⌘Q OS screen lock clears presentation options & watchdog immediately while keeping cover up.
    f.controller.sessionChanged(.screenLocked)
    #expect(f.desktop.visible)
    #expect(f.controller.guardState == .inactive)

    // Touch ID / password unlock clears windows and keeps presentation options at [].
    f.controller.sessionChanged(.screenUnlocked)
    #expect(!f.desktop.visible && f.controller.mode == .hidden)
    #expect(f.controller.guardState == .inactive)
  }

  @Test(arguments: [SessionEvent.inactive, .sleep, .powerOff])
  func sessionEventsClearGuardImmediately(_ event: SessionEvent) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    f.controller.sessionChanged(event)
    #expect(f.controller.guardState == .inactive)
  }

  @Test func hideAndStopResetGuardBeforeDisplayHide() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    _ = f.controller.handle(Request(.hide))
    #expect(f.controller.guardState == .inactive && !f.desktop.visible)

    _ = f.controller.handle(Request(.show))
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    _ = f.controller.handle(Request(.stop))
    #expect(f.controller.guardState == .inactive && f.controller.stopping)
  }

  @Test func focusGuardDistinguishesStandaloneVsExecCurtainVsPreviewVsLockPending() throws {
    let f = Fixture()

    // 1. Preview -> no focus reclaim
    _ = f.controller.handle(Request(.preview))
    #expect(!f.controller.guardState.reclaimFocus)
    #expect(f.controller.guardState.presentationLock == .normal)
    _ = f.controller.handle(Request(.hide))

    // 2. exec --curtain alone -> presentation locked & watchdog active, but NO focus reclaim during child command
    let cmdA = UUID()
    let cmdB = UUID()
    #expect(f.controller.handle(Request(.begin, id: cmdA)).mode == .active)
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    #expect(!f.controller.guardState.reclaimFocus)
    #expect(f.controller.guardState.watchdogActive)

    // Concurrent second command keeps reclaimFocus disabled until ALL commands finish.
    #expect(f.controller.handle(Request(.begin, id: cmdB)).mode == .active)
    _ = f.controller.handle(Request(.finish, id: cmdA))
    #expect(f.controller.mode == .active && !f.controller.guardState.reclaimFocus)

    // Finishing with keep == true promotes to manual curtain and re-enables focus reclaim!
    _ = f.controller.handle(Request(.finish, id: cmdB, keep: true))
    #expect(f.controller.mode == .active)
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    #expect(f.controller.guardState.reclaimFocus)
    #expect(f.controller.guardState.watchdogActive)

    // 3. Manual curtain already active -> exec --curtain joins (early-return path in begin) -> pauses focus reclaim!
    let cmdC = UUID()
    _ = f.controller.handle(Request(.begin, id: cmdC))
    #expect(f.controller.guardState.presentationLock == .fullCurtain)
    #expect(!f.controller.guardState.reclaimFocus)
    #expect(f.controller.guardState.watchdogActive)

    // Once exec --curtain finishes, manual curtain remains and focus reclaim resumes!
    _ = f.controller.handle(Request(.finish, id: cmdC))
    #expect(f.controller.mode == .active)
    #expect(f.controller.guardState.reclaimFocus)

    // 4. Entering lock_pending disables focus reclaim immediately.
    f.controller.requestOSLockAndDismiss()
    #expect(!f.controller.guardState.reclaimFocus)
    #expect(f.controller.guardState == .inactive)
  }

  @Test func focusGuardFilterRules() {
    let activeGuard = CurtainGuardState(
      presentationLock: .fullCurtain, reclaimFocus: true, watchdogActive: true)
    let execGuard = CurtainGuardState(
      presentationLock: .fullCurtain, reclaimFocus: false, watchdogActive: true)

    // Ordinary background app stealing activation -> reclaim!
    #expect(
      FocusGuard.shouldReclaimFocus(
        guardState: activeGuard, session: .unlocked,
        activatedBundleID: "com.apple.finder", isOwnProcess: false))
    #expect(
      FocusGuard.shouldReclaimFocus(
        guardState: activeGuard, session: .unlocked,
        activatedBundleID: "com.apple.Terminal", isOwnProcess: false))

    // Own process active with key window -> do nothing; lost key window -> reclaim!
    #expect(
      !FocusGuard.shouldReclaimFocus(
        guardState: activeGuard, session: .unlocked,
        activatedBundleID: "dev.agentcurtain.app", isOwnProcess: true, hasKeyWindow: true))
    #expect(
      FocusGuard.shouldReclaimFocus(
        guardState: activeGuard, session: .unlocked,
        activatedBundleID: "dev.agentcurtain.app", isOwnProcess: true, hasKeyWindow: false))

    // System lock/authentication agents must never be fought for focus, even without key window.
    for systemBundle in ["com.apple.loginwindow", "com.apple.SecurityAgent"] {
      #expect(
        !FocusGuard.shouldReclaimFocus(
          guardState: activeGuard, session: .unlocked,
          activatedBundleID: systemBundle, isOwnProcess: false, hasKeyWindow: false))
    }

    // Non-unlocked sessions or exec --curtain / inactive guard never reclaim focus.
    #expect(
      !FocusGuard.shouldReclaimFocus(
        guardState: activeGuard, session: .screenLocked,
        activatedBundleID: "com.apple.finder", isOwnProcess: false))
    #expect(
      !FocusGuard.shouldReclaimFocus(
        guardState: activeGuard, session: .offConsole,
        activatedBundleID: "com.apple.finder", isOwnProcess: false))
    #expect(
      !FocusGuard.shouldReclaimFocus(
        guardState: execGuard, session: .unlocked,
        activatedBundleID: "com.apple.finder", isOwnProcess: false))
    #expect(
      !FocusGuard.shouldReclaimFocus(
        guardState: .inactive, session: .unlocked,
        activatedBundleID: "com.apple.finder", isOwnProcess: false))
  }

  @Test func honestSecurityWordingWithoutSelfContradiction() {
    let f = Fixture()
    let report = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store,
      reply: f.controller.handle(Request(.status)))
    #expect(!report.unattended_advice.contains("Lock an unattended Mac"))
    #expect(report.unattended_advice.contains("Control-Command-Q"))
    #expect(report.security.contains("Cmd+Tab"))
    #expect(report.security.contains("Opt+Cmd+Esc"))
    #expect(report.security.contains("USB/HID"))
    #expect(report.security.contains("Control-Command-Q"))
    #expect(!Arguments.usage.contains("visual privacy only"))
  }
}

struct WatchdogTests {
  @Test func healthyMainThreadNeverTriggersLockOrExit() {
    let clock = OSAllocatedUnfairLock(initialState: UInt64(10_000_000_000))
    let events = OSAllocatedUnfairLock(initialState: [String]())

    let watchdog = MainThreadWatchdog(
      intervalNanos: 60_000_000_000,
      timeoutNanos: MainThreadWatchdog.defaultTimeoutNanos,
      postLockDelay: MainThreadWatchdog.defaultPostLockDelay,
      nowNanos: { clock.withLock { $0 } },
      dispatchMain: { block in block() },
      onLock: { events.withLock { $0.append("lock") } },
      onWait: { _ in events.withLock { $0.append("wait") } },
      onExit: { events.withLock { $0.append("exit") } })

    watchdog.start()
    #expect(watchdog.isActive)

    // Advance 10 intervals of 1.5s (15s total) with main thread responding each tick.
    for _ in 0..<10 {
      clock.withLock { $0 += MainThreadWatchdog.defaultIntervalNanos }
      watchdog.checkNow()
    }

    #expect(watchdog.isActive)
    #expect(events.withLock { $0 }.isEmpty)
    watchdog.stop()
    #expect(!watchdog.isActive)
  }

  @Test func deadlockedMainThreadTriggersLockWaitAndExitInOrder() {
    let clock = OSAllocatedUnfairLock(initialState: UInt64(1_000_000_000))
    let events = OSAllocatedUnfairLock(initialState: [String]())
    let recordedDelay = OSAllocatedUnfairLock(initialState: TimeInterval(0))

    let watchdog = MainThreadWatchdog(
      intervalNanos: 60_000_000_000,
      timeoutNanos: MainThreadWatchdog.defaultTimeoutNanos,
      postLockDelay: MainThreadWatchdog.defaultPostLockDelay,
      nowNanos: { clock.withLock { $0 } },
      // Simulate wedged main thread: probes are enqueued and never executed.
      dispatchMain: { _ in },
      onLock: { events.withLock { $0.append("lock") } },
      onWait: { delay in
        recordedDelay.withLock { $0 = delay }
        events.withLock { $0.append("wait") }
      },
      onExit: { events.withLock { $0.append("exit") } })

    watchdog.start()

    // 1.5s and 3.0s -> below 4.5s threshold, must NOT trigger yet.
    clock.withLock { $0 += 1_500_000_000 }
    watchdog.checkNow()
    clock.withLock { $0 += 1_500_000_000 }
    watchdog.checkNow()
    #expect(events.withLock { $0 }.isEmpty)
    #expect(watchdog.isActive)

    // 4.499s -> still below threshold.
    clock.withLock { $0 = 1_000_000_000 + 4_499_000_000 }
    watchdog.checkNow()
    #expect(events.withLock { $0 }.isEmpty)

    // 4.5s -> triggers lock -> 300ms wait -> exit exactly once!
    clock.withLock { $0 = 1_000_000_000 + 4_500_000_000 }
    watchdog.checkNow()
    #expect(events.withLock { $0 } == ["lock", "wait", "exit"])
    #expect(recordedDelay.withLock { $0 } == 0.3)
    #expect(!watchdog.isActive)

    // Subsequent checks must never double-trigger.
    clock.withLock { $0 += 10_000_000_000 }
    watchdog.checkNow()
    #expect(events.withLock { $0 } == ["lock", "wait", "exit"])
  }

  @Test func stopAndSleepUptimePausePreventFalseTrips() {
    let clock = OSAllocatedUnfairLock(initialState: UInt64(5_000_000_000))
    let tripped = OSAllocatedUnfairLock(initialState: false)
    let pendingProbe = OSAllocatedUnfairLock(initialState: (@Sendable () -> Void)?.none)

    let watchdog = MainThreadWatchdog(
      intervalNanos: 60_000_000_000,
      timeoutNanos: MainThreadWatchdog.defaultTimeoutNanos,
      nowNanos: { clock.withLock { $0 } },
      dispatchMain: { block in pendingProbe.withLock { $0 = block } },
      onLock: { tripped.withLock { $0 = true } },
      onWait: { _ in },
      onExit: { tripped.withLock { $0 = true } })

    watchdog.start()

    // Simulate system sleep: CLOCK_UPTIME_RAW pauses while asleep, so elapsed uptime stays < 4.5s.
    clock.withLock { $0 += 1_500_000_000 }
    watchdog.checkNow()
    #expect(!tripped.withLock { $0 })

    // Stopping watchdog cancels monitoring even if clock later advances far past 4.5s.
    watchdog.stop()
    clock.withLock { $0 += 30_000_000_000 }
    watchdog.checkNow()
    #expect(!tripped.withLock { $0 })

    // Restarting starts a fresh generation; stale probe from previous generation cannot reset new clock.
    let staleProbe = pendingProbe.withLock { $0 }
    watchdog.start()
    clock.withLock { $0 += 4_400_000_000 }
    staleProbe?()  // Stale generation must be ignored!
    clock.withLock { $0 += 200_000_000 }
    watchdog.checkNow()
    #expect(tripped.withLock { $0 })
  }

  @Test func realBackgroundTimerTripsOffMainThread() {
    let semaphore = DispatchSemaphore(value: 0)
    let events = OSAllocatedUnfairLock(initialState: [String]())
    let ranOffMain = OSAllocatedUnfairLock(initialState: false)

    let watchdog = MainThreadWatchdog(
      intervalNanos: 20_000_000,
      timeoutNanos: 60_000_000,
      postLockDelay: 0.01,
      dispatchMain: { _ in },
      onLock: {
        ranOffMain.withLock { $0 = !Thread.isMainThread }
        events.withLock { $0.append("lock") }
      },
      onWait: { _ in events.withLock { $0.append("wait") } },
      onExit: {
        events.withLock { $0.append("exit") }
        semaphore.signal()
      })

    watchdog.start()
    let result = semaphore.wait(timeout: .now() + 2.0)
    #expect(result == .success)
    #expect(ranOffMain.withLock { $0 })
    #expect(events.withLock { $0 } == ["lock", "wait", "exit"])
    #expect(!watchdog.isActive)
  }
}
