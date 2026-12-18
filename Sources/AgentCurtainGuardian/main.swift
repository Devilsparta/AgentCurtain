import AgentCurtainCore
import AppKit

let mode = CommandLine.arguments.dropFirst().first ?? ""
let raw = Array(CommandLine.arguments.dropFirst(2))
let preview = mode == "--preview"
let detached = mode == "--lease"

func report(_ error: Error) -> Never {
  if detached {
    if let data = try? encode(Reply(error: .wrap(error))) {
      try? FileHandle.standardOutput.write(contentsOf: data)
    }
    exit(1)
  }
  fail(error, args: raw)
}

final class Guardian: NSObject, NSApplicationDelegate {
  let args: Arguments
  let session: SessionDetecting
  let locker: ScreenLockController
  let curtain: Curtain
  let monitor: TakeoverMonitor
  let watchdog = Watchdog()
  let start = ContinuousClock.now
  var child: Process?
  var server: BrokerServer?
  var signals = [DispatchSourceSignal]()
  var timer: Timer?
  var finished = false
  var lockFailed = false
  var stopPending = false
  lazy var broker = BrokerEngine(
    now: { [start] in
      let elapsed = start.duration(to: .now).components
      return Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
    },
    onRequireRelock: { [weak self] _ in
      guard let self else { return }
      self.cancelChild()
      self.lockFailed = !self.locker.lock()
    })

  init(args: Arguments, session: SessionDetecting, locker: ScreenLockController) {
    self.args = args
    self.session = session
    self.locker = locker
    curtain = Curtain(preview: preview, reason: args.reason)
    monitor = TakeoverMonitor(preview ? PreviewInput() : EventTap())
  }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      _ = try ExecutionGate(session).mode(shield: !preview)
      if !preview {
        server = try BrokerServer(
          handler: { [weak self] req in
            DispatchQueue.main.sync {
              guard let self else { return Reply(error: BrokerEngine.missing) }
              let result = self.broker.handle(req)
              self.stopPending = self.broker.ended != nil
              return self.lockFailed ? Reply(error: self.lockError) : result
            }
          },
          afterReply: { [weak self] in
            DispatchQueue.main.async {
              if let self, self.stopPending, let reason = self.broker.ended { self.finish(reason) }
            }
          })
      }
      try monitor.arm(preview: preview) { [weak self] in self?.finish($0) }
      guard curtain.cover(seconds: args.seconds) else {
        throw CurtainError("no_display", "Could not cover the desktop.")
      }
      if !preview {
        try watchdog.arm { [weak self] in self?.finish(.guardianLost) }
        let lease = try broker.start(
          seconds: args.seconds, reason: args.reason,
          curtainConfirmed: true, session: session.current())
        if detached {
          try FileHandle.standardOutput.write(contentsOf: encode(Reply(lease)))
          try FileHandle.standardOutput.close()
        } else {
          let task = try makeChild(args.child, output: args.json ? .standardError : .standardOutput)
          task.terminationHandler = { [weak self] _ in
            DispatchQueue.main.async {
              guard let self, !self.stopPending else { return }
              self.finish(self.broker.ended ?? .completed)
            }
          }
          try task.run()
          child = task
        }
      }
      for number in [SIGINT, SIGTERM, SIGHUP] {
        signal(number, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
        source.setEventHandler { [weak self] in self?.finish(.interrupted) }
        source.resume()
        signals.append(source)
      }
      let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.tick() }
      RunLoop.main.add(timer, forMode: .common)
      self.timer = timer
    } catch {
      broker.end(.completed)
      cleanUp()
      report(error)
    }
  }

  var seconds: Int {
    if !preview { return broker.remaining }
    return max(0, args.seconds - Int(start.duration(to: .now).components.seconds))
  }

  func applicationDidChangeScreenParameters(_ notification: Notification) {
    guard timer != nil, !finished else { return }
    if !curtain.cover(seconds: seconds) { finish(.monitorLost) }
  }

  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    finish(.interrupted)
  }

  func tick() {
    guard !finished, !stopPending else { return }
    if session.current() != .unlocked { finish(.sessionChanged) }
    broker.tick()
    if let reason = broker.ended { finish(reason) }
    if preview && seconds == 0 { finish(.completed) }
    curtain.update(seconds)
  }

  func cancelChild() {
    guard let child, child.isRunning else { return }
    let pid = child.processIdentifier
    if pid > 1 && getpgid(pid) == pid { kill(-pid, SIGKILL) } else { kill(pid, SIGKILL) }
  }

  var lockError: CurtainError {
    CurtainError("lock_failed", "The lock request failed.", "Lock the Mac manually now.")
  }

  func cleanUp() {
    timer?.invalidate()
    monitor.stop()
    if !preview { watchdog.disarm() }
    curtain.remove()
    server = nil
  }

  func finish(_ reason: EndReason) -> Never {
    finished = true
    if !preview {
      if reason != .completed { cancelChild() }
      broker.end(reason)
    }
    cleanUp()
    if detached { exit(lockFailed ? 1 : 0) }
    do {
      if preview {
        try printResult(["mode": "preview", "ended": reason.rawValue], args: args)
        exit(0)
      }
      if lockFailed { throw lockError }
      guard reason == .completed, let task = child else {
        throw CurtainError(
          "interrupted", "Protected session ended (\(reason.rawValue)).",
          "Check the desktop before retrying.")
      }
      let code = exitCode(task)
      if args.json { try printResult(ExitReport(mode: "shield", code: code), args: args) }
      exit(code)
    } catch { report(error) }
  }
}

if mode == "--watchdog" {
  Watchdog.watch(Array(CommandLine.arguments.dropFirst()), lock: LiveScreenLockController())
}
do {
  let args = try Arguments(raw)
  guard
    (preview && args.command == "preview-curtain") || (detached && args.command == "lease start")
      || (mode == "--shield-user-session" && args.command == "exec" && args.shield)
  else { throw CurtainError("usage", "Start Guardian through agent-curtain.") }
  signal(SIGPIPE, SIG_IGN)
  let app = NSApplication.shared
  let delegate = Guardian(
    args: args, session: LiveSessionDetector(), locker: LiveScreenLockController())
  app.setActivationPolicy(.accessory)
  app.delegate = delegate
  withExtendedLifetime(delegate) { app.run() }
} catch { report(error) }
