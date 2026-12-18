import AgentCurtainCore
import Foundation

let raw = Array(CommandLine.arguments.dropFirst())
let detector = LiveSessionDetector()
let layout = Layout(
  executable: Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0]))
let client = BrokerClient()

func guardianPath() throws -> URL {
  guard InstallerPlan(layout).guardian_ready else {
    throw CurtainError(
      "guardian_missing", "Guardian is missing or out of date.", "Check the distribution layout.")
  }
  return layout.guardian
}

func startLease(_ args: Arguments) throws {
  _ = try ExecutionGate(detector).mode(shield: true)
  let task = Process()
  let pipe = Pipe()
  task.executableURL = try guardianPath()
  task.arguments = ["--lease"] + raw
  task.standardOutput = pipe
  task.standardError = FileHandle.nullDevice
  task.standardInput = FileHandle.nullDevice
  try task.run()
  let input = pipe.fileHandleForReading
  defer { try? input.close() }
  var ready = pollfd(fd: input.fileDescriptor, events: Int16(POLLIN), revents: 0)
  guard poll(&ready, 1, 10_000) > 0 else {
    if task.isRunning { task.terminate() }
    throw CurtainError("timeout", "Guardian readiness timed out.")
  }
  let reply = try decode(Reply.self, input.readToEnd() ?? Data())
  if let error = reply.error { throw error }
  guard let lease = reply.lease else { throw BrokerEngine.missing }
  try printResult(lease, args: args)
}

do {
  let args = try Arguments(raw)
  switch args.command {
  case "help", "--help":
    if args.json {
      try printResult(["usage": Arguments.usage], args: args)
    } else {
      print(Arguments.usage)
    }
  case "--version":
    if args.json { try printResult(["version": version], args: args) } else { print(version) }
  case "doctor", "status":
    let report = StatusReport(
      session: detector, inventory: layout, permissions: LivePermissions(),
      broker: try? client.call(Request(.status)))
    if args.command == "status" {
      try printResult(report, args: args)
    } else {
      try printResult(Doctor(report), args: args)
    }
  case "enable" where args.dryRun: try printResult(InstallerPlan(layout), args: args)
  case "preview-curtain":
    _ = try ExecutionGate(detector).mode(shield: false)
    try replaceProcess([try guardianPath().path, "--preview"] + raw)
  case "exec":
    if args.shield {
      _ = try ExecutionGate(detector).mode(shield: true)
      try replaceProcess([try guardianPath().path, "--shield-user-session"] + raw)
    }
    let status = try runPassthrough(args, detector: detector)
    try printResult(ExitReport(mode: "passthrough", code: status), args: args)
    exit(status)
  case "lease start": try startLease(args)
  case "lease status":
    let reply: Reply
    do { reply = try client.call(Request(.status)) } catch let error as CurtainError
      where error == BrokerEngine.missing
    { reply = Reply() }
    try printResult(reply, args: args)
  case "lease renew":
    _ = try ExecutionGate(detector).mode(shield: true)
    guard let lease = try client.call(Request(.renew, id: args.leaseID, ttl: args.seconds)).lease
    else {
      throw BrokerEngine.missing
    }
    try printResult(lease, args: args)
  case "lease stop":
    try printResult(client.call(Request(.stop, id: args.leaseID)), args: args)
  default:
    throw CurtainError(
      "unsupported", "This build does not install or restore system authentication components.",
      "Use preview-curtain or exec on an unlocked desktop.")
  }
} catch { fail(error, args: raw) }
