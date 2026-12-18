import Foundation

public struct ExitReport: Encodable {
  public let exit_code: Int32
  public let curtain_visible: Bool?
  public let curtain_locked = false
}

public protocol CommandRunning {
  func run(_ args: Arguments, check: () throws -> Void) throws -> Int32
}

public struct LiveCommand: CommandRunning {
  public init() {}
  public func run(_ args: Arguments, check: () throws -> Void) throws -> Int32 {
    if !args.json && !args.curtain { try replaceProcess(args.child) }
    let child = try makeChild(args.child, output: args.json ? .standardError : .standardOutput)
    let done = DispatchSemaphore(value: 0)
    child.terminationHandler = { _ in done.signal() }
    try child.run()
    var signals = [DispatchSourceSignal]()
    for number in [SIGTERM, SIGINT, SIGHUP] {
      signal(number, SIG_IGN)
      let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
      source.setEventHandler {
        if child.isRunning { kill(child.processIdentifier, number) }
      }
      source.resume()
      signals.append(source)
    }
    defer {
      for source in signals { source.cancel() }
      for number in [SIGTERM, SIGINT, SIGHUP] { signal(number, SIG_DFL) }
    }
    do {
      while done.wait(timeout: .now() + 0.2) == .timedOut { try check() }
    } catch {
      if child.isRunning {
        child.terminate()
        if done.wait(timeout: .now() + 1) == .timedOut, child.isRunning {
          kill(child.processIdentifier, SIGKILL)
        }
      }
      child.waitUntilExit()
      throw error
    }
    child.waitUntilExit()
    return exitCode(child)
  }
}

public func execute(
  _ args: Arguments, detector: SessionDetecting, runner: CommandRunning = LiveCommand(),
  control: (Request) throws -> Reply
) throws -> ExitReport {
  try requireDesktop(detector)
  guard args.curtain else {
    return try ExitReport(
      exit_code: runner.run(args) { try requireDesktop(detector) }, curtain_visible: nil)
  }
  // One ID per invocation. Late cleanup cannot hide a new curtain opened by the user.
  let id = UUID()
  func check() throws {
    try requireDesktop(detector)
    let reply = try control(Request(.status, id: id))
    if let error = reply.error { throw error }
    guard reply.mode == .privacy else { throw unavailable }
  }
  let code: Int32
  do {
    let reply = try control(Request(.begin, id: id))
    if let error = reply.error { throw error }
    try check()
    code = try runner.run(args, check: check)
  } catch {
    _ = try? control(Request(.finish, id: id))
    throw error
  }
  let reply = try control(Request(.finish, id: id, keep: args.keepCurtain))
  if let error = reply.error { throw error }
  return ExitReport(exit_code: code, curtain_visible: reply.mode != .hidden)
}
