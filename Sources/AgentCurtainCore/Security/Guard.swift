import Darwin
import Foundation
import os

public enum PresentationLock: Equatable, Sendable {
  case normal
  case fullCurtain
}

public struct CurtainGuardState: Equatable, Sendable {
  public let presentationLock: PresentationLock
  public let reclaimFocus: Bool
  public let watchdogActive: Bool

  public static let inactive = Self(
    presentationLock: .normal, reclaimFocus: false, watchdogActive: false)

  public init(presentationLock: PresentationLock, reclaimFocus: Bool, watchdogActive: Bool) {
    self.presentationLock = presentationLock
    self.reclaimFocus = reclaimFocus
    self.watchdogActive = watchdogActive
  }

  public static func evaluate(
    mode: CurtainMode,
    lockPending: Bool,
    holdingForLock: Bool,
    hasScopedCommands: Bool,
    stopping: Bool,
    poweringOff: Bool
  ) -> Self {
    let fullCurtainLive =
      mode == .active && !lockPending && !holdingForLock && !stopping && !poweringOff
    guard fullCurtainLive else { return .inactive }
    return Self(
      presentationLock: .fullCurtain,
      reclaimFocus: !hasScopedCommands,
      watchdogActive: true)
  }
}

public enum FocusGuard {
  private static let systemSessionBundles: Set<String> = [
    "com.apple.loginwindow",
    "com.apple.SecurityAgent",
  ]

  public static func shouldReclaimFocus(
    guardState: CurtainGuardState,
    session: Session,
    activatedBundleID: String?,
    isOwnProcess: Bool,
    hasKeyWindow: Bool = true
  ) -> Bool {
    guard guardState.reclaimFocus, session == .unlocked else { return false }
    if let bundleID = activatedBundleID, systemSessionBundles.contains(bundleID) {
      return false
    }
    if isOwnProcess {
      return !hasKeyWindow
    }
    return true
  }
}

/// Independent background watchdog that monitors main-thread responsiveness using monotonic
/// awake-only uptime (`CLOCK_UPTIME_RAW` via `DispatchTime.now().uptimeNanoseconds`).
/// If the main thread stops responding while the full curtain disables Force Quit, this
/// locks macOS directly from the background thread before terminating the wedged process.
public final class MainThreadWatchdog: @unchecked Sendable {
  public static let defaultIntervalNanos: UInt64 = 1_500_000_000
  public static let defaultTimeoutNanos: UInt64 = 4_500_000_000
  public static let defaultPostLockDelay: TimeInterval = 0.3

  private struct State {
    var active = false
    var generation: UInt64 = 0
    var lastHeartbeatNanos: UInt64 = 0
    var triggered = false
  }

  private let state = OSAllocatedUnfairLock(initialState: State())
  private let queue: DispatchQueue
  private var timer: DispatchSourceTimer?

  private let intervalNanos: UInt64
  private let timeoutNanos: UInt64
  private let postLockDelay: TimeInterval
  private let nowNanos: @Sendable () -> UInt64
  private let dispatchMain: @Sendable (@escaping @Sendable () -> Void) -> Void
  private let onLock: @Sendable () -> Void
  private let onWait: @Sendable (TimeInterval) -> Void
  private let onExit: @Sendable () -> Void

  public var isActive: Bool {
    state.withLock { $0.active }
  }

  public init(
    intervalNanos: UInt64 = defaultIntervalNanos,
    timeoutNanos: UInt64 = defaultTimeoutNanos,
    postLockDelay: TimeInterval = defaultPostLockDelay,
    queue: DispatchQueue = DispatchQueue(
      label: "dev.agentcurtain.watchdog", qos: .userInitiated),
    nowNanos: @escaping @Sendable () -> UInt64 = {
      DispatchTime.now().uptimeNanoseconds
    },
    dispatchMain: @escaping @Sendable (@escaping @Sendable () -> Void) -> Void = { block in
      DispatchQueue.main.async(execute: block)
    },
    onLock: @escaping @Sendable () -> Void,
    onWait: @escaping @Sendable (TimeInterval) -> Void = { delay in
      Thread.sleep(forTimeInterval: delay)
    },
    onExit: @escaping @Sendable () -> Void = {
      Darwin._exit(0)
    }
  ) {
    self.intervalNanos = intervalNanos
    self.timeoutNanos = timeoutNanos
    self.postLockDelay = postLockDelay
    self.queue = queue
    self.nowNanos = nowNanos
    self.dispatchMain = dispatchMain
    self.onLock = onLock
    self.onWait = onWait
    self.onExit = onExit
  }

  deinit {
    state.withLock { current in
      current.active = false
      current.generation &+= 1
    }
    timer?.cancel()
    timer = nil
  }

  public func start() {
    let timestamp = nowNanos()
    let generation: UInt64? = state.withLock { current in
      guard !current.active else { return nil }
      current.active = true
      current.generation &+= 1
      current.lastHeartbeatNanos = timestamp
      current.triggered = false
      return current.generation
    }
    guard let generation else { return }
    let interval = intervalNanos
    queue.async { [weak self] in
      self?.installTimer(generation: generation, intervalNanos: interval)
    }
  }

  public func stop() {
    let changed = state.withLock { current -> Bool in
      guard current.active else { return false }
      current.active = false
      current.generation &+= 1
      return true
    }
    guard changed else { return }
    queue.async { [weak self] in
      self?.cancelTimerIfInactive()
    }
  }

  func checkNow() {
    queue.sync {
      self.evaluate(generation: nil)
    }
  }

  private func installTimer(generation: UInt64, intervalNanos: UInt64) {
    let valid = state.withLock { $0.active && $0.generation == generation }
    guard valid else {
      cancelTimerIfInactive()
      return
    }
    timer?.cancel()
    let source = DispatchSource.makeTimerSource(queue: queue)
    let clamped = Int(min(intervalNanos, UInt64(Int.max)))
    let interval = DispatchTimeInterval.nanoseconds(clamped)
    source.schedule(deadline: .now() + interval, repeating: interval, leeway: .milliseconds(50))
    source.setEventHandler { [weak self] in
      self?.evaluate(generation: generation)
    }
    timer = source
    source.resume()
  }

  private func cancelTimerIfInactive() {
    let active = state.withLock { $0.active }
    if !active {
      timer?.cancel()
      timer = nil
    }
  }

  private func evaluate(generation: UInt64?) {
    let currentTime = nowNanos()
    enum Action { case ignore, probe(UInt64), trip }
    let action: Action = state.withLock { current in
      guard current.active, !current.triggered else { return .ignore }
      if let generation, current.generation != generation { return .ignore }
      let elapsed =
        currentTime >= current.lastHeartbeatNanos
        ? currentTime - current.lastHeartbeatNanos : 0
      if elapsed >= timeoutNanos {
        current.triggered = true
        current.active = false
        current.generation &+= 1
        return .trip
      }
      return .probe(current.generation)
    }
    switch action {
    case .ignore:
      return
    case .probe(let gen):
      dispatchMain { [weak self] in
        self?.recordHeartbeat(generation: gen)
      }
    case .trip:
      timer?.cancel()
      timer = nil
      onLock()
      onWait(postLockDelay)
      onExit()
    }
  }

  private func recordHeartbeat(generation: UInt64) {
    let currentTime = nowNanos()
    state.withLock { current in
      guard current.active, current.generation == generation else { return }
      current.lastHeartbeatNanos = currentTime
    }
  }
}
