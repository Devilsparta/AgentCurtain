import AgentCurtainCore
import AppKit
import Darwin

final class EventTap: InputMonitoring {
  private var tap: CFMachPort?
  private var source: CFRunLoopSource?
  private var notify: ((Input?) -> Void)?

  func start(_ handler: @escaping (Input?) -> Void) throws {
    let types: [CGEventType] = [
      .keyDown, .flagsChanged, .leftMouseDown, .rightMouseDown, .otherMouseDown,
      .scrollWheel, .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
    ]
    let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
    let denied = CurtainError(
      "input_unavailable", "Guardian cannot monitor input.",
      "Review Input Monitoring in System Settings, then reopen the app.")
    guard CGPreflightListenEventAccess(),
      let port = CGEvent.tapCreate(
        tap: .cgSessionEventTap, place: .headInsertEventTap, options: .listenOnly,
        eventsOfInterest: mask,
        callback: { _, type, event, context in
          if let context {
            Unmanaged<EventTap>.fromOpaque(context).takeUnretainedValue().receive(type, event)
          }
          return Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque()),
      let source = CFMachPortCreateRunLoopSource(nil, port, 0)
    else { throw denied }
    notify = handler
    tap = port
    self.source = source
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
    CGEvent.tapEnable(tap: port, enable: true)
    guard CGEvent.tapIsEnabled(tap: port) else {
      stop()
      throw denied
    }
  }

  private func receive(_ type: CGEventType, _ event: CGEvent) {
    let kind: InputKind
    switch type {
    case .tapDisabledByTimeout, .tapDisabledByUserInput:
      notify?(nil)
      return
    case .keyDown, .flagsChanged: kind = .key
    case .scrollWheel: kind = .scroll
    case .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged:
      kind = .movement(
        event.getDoubleValueField(.mouseEventDeltaX), event.getDoubleValueField(.mouseEventDeltaY))
    default: kind = .click
    }
    notify?(
      Input(
        kind, pid: event.getIntegerValueField(.eventSourceUnixProcessID),
        userData: event.getIntegerValueField(.eventSourceUserData)))
  }

  func stop() {
    if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes) }
    if let tap { CFMachPortInvalidate(tap) }
    source = nil
    tap = nil
    notify = nil
  }
}

final class PreviewInput: InputMonitoring {
  private var monitor: Any?
  func start(_ handler: @escaping (Input?) -> Void) throws {
    monitor = NSEvent.addLocalMonitorForEvents(matching: [
      .mouseMoved, .keyDown, .flagsChanged, .leftMouseDown,
      .rightMouseDown, .otherMouseDown, .scrollWheel,
    ]) { event in
      handler(Input(.key, pid: 0))
      return event
    }
  }
  func stop() {
    if let monitor { NSEvent.removeMonitor(monitor) }
    monitor = nil
  }
}

struct LiveScreenLockController: ScreenLockController {
  // Private API. Resolve only on an armed lease's lock path.
  func lock() -> Bool {
    guard
      let handle = dlopen(
        "/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY)
    else { return false }
    defer { dlclose(handle) }
    guard let symbol = dlsym(handle, "SACLockScreenImmediate") else { return false }
    typealias Lock = @convention(c) () -> Int32
    return unsafeBitCast(symbol, to: Lock.self)() == 0
  }
}

final class Watchdog {
  private let process = Process()
  private let pipe = Pipe()
  private var armed = false

  func arm(onLoss: @escaping () -> Void) throws {
    let ready = Pipe()
    process.executableURL = Bundle.main.executableURL
    process.arguments = ["--watchdog", "--watch-pid", String(getpid())]
    process.standardInput = pipe
    process.standardOutput = ready
    process.standardError = FileHandle.nullDevice
    process.terminationHandler = { [weak self] _ in
      DispatchQueue.main.async { if self?.armed == true { onLoss() } }
    }
    try process.run()
    let input = ready.fileHandleForReading
    var event = pollfd(fd: input.fileDescriptor, events: Int16(POLLIN), revents: 0)
    guard poll(&event, 1, 3000) > 0, try input.read(upToCount: 1) == Data([1]) else {
      disarm()
      throw CurtainError("watchdog", "Could not arm the watchdog.")
    }
    armed = true
  }

  func disarm() {
    guard process.isRunning else { return }
    armed = false
    try? pipe.fileHandleForWriting.write(contentsOf: WatchdogPolicy.disarm)
    try? pipe.fileHandleForWriting.close()
  }

  static func watch(_ arguments: [String], lock: ScreenLockController) -> Never {
    var info = stat()
    guard arguments == ["--watchdog", "--watch-pid", String(getppid())], getppid() > 1,
      fstat(STDIN_FILENO, &info) == 0, info.st_mode & S_IFMT == S_IFIFO,
      fstat(STDOUT_FILENO, &info) == 0, info.st_mode & S_IFMT == S_IFIFO
    else { exit(64) }
    do { try FileHandle.standardOutput.write(contentsOf: Data([1])) } catch { exit(1) }
    let byte = try? FileHandle.standardInput.read(upToCount: 1)
    exit(WatchdogPolicy(locker: lock).finish(message: byte) ? 0 : 1)
  }
}
