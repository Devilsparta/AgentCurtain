import AgentCurtainCore
import Foundation

let raw = Array(CommandLine.arguments.dropFirst())
let client = DaemonClient()
let detector = LiveSessionDetector()
let store = FileConfig()

func findApp() -> URL? {
  guard let binary = Bundle.main.executableURL?.resolvingSymlinksInPath() else { return nil }
  let base = binary.deletingLastPathComponent().deletingLastPathComponent()
  let candidates = [
    base.appendingPathComponent("AgentCurtain.app"),
    base.deletingLastPathComponent(),
    FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
      "Applications/AgentCurtain.app"),
    URL(fileURLWithPath: "/Applications/AgentCurtain.app"),
  ]
  return candidates.first { url in
    url.pathExtension == "app" && Bundle(url: url)?.bundleIdentifier == "dev.agentcurtain.app"
      && FileManager.default.isExecutableFile(
        atPath: url.appendingPathComponent("Contents/MacOS/AgentCurtain").path)
  }
}

func diagnostics(_ reply: Reply? = nil, issue: String? = nil) -> StatusReport {
  StatusReport(
    session: detector, permissions: LivePermissions(), store: store, reply: reply,
    connectionError: issue, device: .current())
}
func readStatus() -> StatusReport {
  do { return diagnostics(try client.call(Request(.status))) } catch let error as CurtainError
    where error == unavailable
  { return diagnostics() } catch { return diagnostics(issue: CurtainError.wrap(error).message) }
}
func ensureRunning() throws -> Reply {
  do { return try client.call(Request(.status)) } catch let error as CurtainError
    where error == unavailable
  {
    try requireDesktop(detector)
    guard let url = findApp() else {
      throw CurtainError(
        "missing_app", "AgentCurtain.app was not found.",
        "Keep the app beside bin/ or in Applications.")
    }
    let launcher = Process()
    launcher.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    launcher.arguments = ["-g", url.path]
    launcher.standardOutput = FileHandle.standardError
    try launcher.run()
    launcher.waitUntilExit()
    guard launcher.terminationStatus == 0 else { throw unavailable }
    for _ in 0..<100 {
      do { return try client.call(Request(.status)) } catch let error as CurtainError
        where error == unavailable
      { Thread.sleep(forTimeInterval: 0.05) }
    }
    throw CurtainError("startup_timeout", "The app did not become ready within five seconds.")
  }
}
func present(_ request: Request) throws -> Reply {
  _ = try ensureRunning()
  return try client.call(request)
}

do {
  let args = try Arguments(raw)
  switch args.command {
  case "--version":
    if args.json { try printResult(["version": version], args: args) } else { print(version) }
  case "help", "--help":
    if args.json {
      try printResult(["usage": Arguments.usage], args: args)
    } else {
      print(Arguments.usage)
    }
  case "status": try printResult(readStatus(), args: args)
  case "doctor": try printResult(Doctor(readStatus(), installed: findApp() != nil), args: args)
  case "speed", "fps", "power", "power guard", "prompt-hud", "notifications", "power lid":
    if let action = args.lidAction {
      if action == .manual {
        if args.json {
          try printResult(["commands": LidAction.commands], args: args)
        } else {
          print(LidAction.commands)
        }
      } else {
        let status = readStatus()
        guard status.desktop_available, !status.curtain_visible, status.connection_error == nil
        else {
          throw CurtainError(
            "desktop_required", "Install or remove the helper on an uncovered desktop.")
        }
        try LidInstallation.authorize(action)
        try printResult(readStatus(), args: args)
      }
    } else if let change = args.change {
      do {
        let reply = try client.call(Request(.configure, change: change))
        try printResult(diagnostics(reply), args: args)
      } catch let failure as CurtainError where failure == unavailable {
        try store.save(change.applying(to: store.load()))
        try printResult(diagnostics(), args: args)
      }
    } else {
      try printResult(readStatus(), args: args)
    }
  case "theme":
    if let theme = args.theme {
      do {
        let reply = try client.call(Request(.setTheme, theme: theme))
        try printResult(diagnostics(reply), args: args)
      } catch let failure as CurtainError where failure == unavailable {
        var config = try store.load()
        config.theme = theme
        try store.save(config)
        try printResult(diagnostics(), args: args)
      }
    } else {
      try printResult(readStatus(), args: args)
    }
  case "hotkey status": try printResult(readStatus().hotkey, args: args)
  case "start", "daemon":
    try printResult(diagnostics(try ensureRunning()), args: args)
  case "stop", "hide", "off":
    let action: Request.Action = args.command == "stop" ? .stop : .hide
    do {
      let reply = try client.call(Request(action))
      try printResult(diagnostics(action == .stop ? nil : reply), args: args)
    } catch let error as CurtainError where error == unavailable {
      try printResult(diagnostics(), args: args)
    }
  case "hotkey enable", "hotkey restore":
    let enable = args.command == "hotkey enable"
    do {
      if enable { _ = try ensureRunning() }
      let reply = try client.call(Request(enable ? .enableHotkey : .restoreHotkey))
      try printResult(diagnostics(reply).hotkey, args: args)
    } catch let error as CurtainError where error == unavailable && !enable {
      try store.save(store.load().withEnabled(false))
      try printResult(diagnostics().hotkey, args: args)
    }
  case "on", "show", "lock", "preview", "toggle":
    let action: Request.Action =
      Request.Action(rawValue: args.command) ?? .show
    let reply = try present(
      Request(
        action, duration: action == .preview ? args.seconds : nil, reason: args.reason,
        theme: args.theme, keepAwake: args.noKeepAwake ? false : nil))
    try printResult(diagnostics(reply), args: args)
  case "exec":
    let result = try execute(args, detector: detector) { request in
      if request.action == .begin { return try present(request) }
      return try client.call(request)
    }
    if args.json { try printResult(result, args: args) }
    exit(result.exit_code)
  default: throw CurtainError("usage", "Unsupported command.")
  }
} catch { fail(error, args: raw) }
