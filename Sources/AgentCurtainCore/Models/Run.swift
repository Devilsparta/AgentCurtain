import Foundation

public struct ExitReport: Encodable {
  public let exit_code: Int32
  public let curtain_visible: Bool?
  public let curtain_locked = false
  enum CodingKeys: String, CodingKey { case exit_code, curtain_visible, curtain_locked }
}

public protocol CommandRunning {
  func run(_ args: Arguments) throws -> Int32
}

public struct LiveCommand: CommandRunning {
  public init() {}
  public func run(_ args: Arguments) throws -> Int32 {
    if !args.json && !args.lockAfter { try replaceProcess(args.child) }
    let child = try makeChild(args.child, output: args.json ? .standardError : .standardOutput)
    try child.run()
    child.waitUntilExit()
    return exitCode(child)
  }
}

public func execute(
  _ args: Arguments, detector: SessionDetecting, runner: CommandRunning = LiveCommand(),
  show: (String?) throws -> Void
) throws -> ExitReport {
  try requireDesktop(detector)
  let code = try runner.run(args)
  if args.lockAfter {
    do { try show(args.reason) } catch {
      let cause = CurtainError.wrap(error)
      throw CurtainError(
        "curtain_failed", "Command exited with \(code). \(cause.message)", cause.recovery)
    }
  }
  return ExitReport(exit_code: code, curtain_visible: args.lockAfter ? true : nil)
}
