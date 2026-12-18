import Foundation

public func replaceProcess(_ argv: [String]) throws -> Never {
  guard !argv.isEmpty else { throw CurtainError("usage", "Missing command.") }
  var strings = argv.map { strdup($0) } + [nil]
  defer { strings.forEach { free($0) } }
  guard let first = strings[0] else {
    throw CurtainError("memory", "Could not allocate arguments.")
  }
  execvp(first, &strings)
  let code = errno
  throw CurtainError(
    code == ENOENT ? "not_found" : "spawn_failed", String(cString: strerror(code)),
    "Check the executable and PATH.")
}

public func makeChild(_ argv: [String], output: FileHandle = .standardOutput) throws -> Process {
  guard let name = argv.first, !name.isEmpty else {
    throw CurtainError("usage", "Missing command.")
  }
  let directories = ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin"
  let candidates =
    name.contains("/")
    ? [name]
    : directories.components(separatedBy: ":").map {
      ($0.isEmpty ? "." : $0) + "/" + name
    }
  guard
    let path = candidates.first(where: { path in
      var directory: ObjCBool = false
      return FileManager.default.fileExists(atPath: path, isDirectory: &directory)
        && !directory.boolValue && FileManager.default.isExecutableFile(atPath: path)
    })
  else {
    throw CurtainError("not_found", "Executable not found.", "Check the executable and PATH.")
  }
  let child = Process()
  child.executableURL = URL(fileURLWithPath: path)
  child.arguments = Array(argv.dropFirst())
  child.standardOutput = output
  return child
}

public func exitCode(_ child: Process) -> Int32 {
  child.terminationReason == .exit ? child.terminationStatus : 128 + child.terminationStatus
}

public func runPassthrough(_ args: Arguments, detector: SessionDetecting, output: FileHandle? = nil)
  throws -> Int32
{
  guard try ExecutionGate(detector).mode(shield: args.shield) == .passthrough else {
    throw CurtainError("shield_required", "Protected commands must run under Guardian.")
  }
  if !args.json && output == nil { try replaceProcess(args.child) }
  let child = try makeChild(args.child, output: output ?? .standardError)
  try child.run()
  child.waitUntilExit()
  return exitCode(child)
}

public func printResult<T: Encodable>(_ data: T, args: Arguments) throws {
  let bytes =
    try args.json ? encode(Envelope(args.command, data: data)) : encode(data, pretty: true)
  try FileHandle.standardOutput.write(contentsOf: bytes)
}

public func fail(_ error: Error, args: [String]) -> Never {
  let failure = CurtainError.wrap(error)
  let (name, json) = Arguments.header(args)
  if json, let data = try? encode(Envelope<String>(name, error: failure)) {
    try? FileHandle.standardOutput.write(contentsOf: data)
  } else {
    try? FileHandle.standardError.write(
      contentsOf: Data("\(failure.code): \(failure.message) \(failure.recovery)\n".utf8))
  }
  exit(failure.code == "not_found" ? 127 : failure.code == "usage" ? 64 : 1)
}
