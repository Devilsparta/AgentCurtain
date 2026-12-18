import Foundation

public struct Arguments {
  public static let usage = """
    AgentCurtain 0.1.0 • macOS 14+
    Usage: agent-curtain <command> [--json]
      start | daemon | stop
      show [--reason TEXT] | hide
      lock [--reason TEXT]                 alias for show, visual privacy only
      preview [--duration 4]
      status | doctor
      hotkey status | enable | restore     app shortcuts only (⌃⌥⌘L)
      exec [--lock-after] [--reason TEXT] [--json] -- COMMAND [ARG...]
      --help

    Esc or click dismisses the curtain. Anyone can dismiss it.
    --lock-after shows the curtain. Use Control-Command-Q to lock macOS.
    """
  public let command: String
  public let json: Bool
  public private(set) var seconds = 4
  public private(set) var reason: String?
  public private(set) var lockAfter = false
  public let child: [String]

  public static func header(_ args: [String]) -> (String, Bool) {
    let options = args.prefix { $0 != "--" }
    let names = options.filter { $0 != "--json" }
    var name = names.first ?? "--help"
    if name == "hotkey", names.count >= 2 { name += " " + names[1] }
    return (name, options.contains("--json"))
  }

  public init(_ args: [String]) throws {
    (command, json) = Self.header(args)
    let index = args.firstIndex(of: "--") ?? args.count
    child = Array(args.dropFirst(index + 1))
    var flags = args.prefix(index).filter { $0 != "--json" }.dropFirst(
      command.hasPrefix("hotkey ") ? 2 : 1)
    func usage(_ message: String) -> CurtainError {
      CurtainError("usage", message, "See agent-curtain --help.")
    }
    var allowed: Set<String>
    switch command {
    case "--help", "help", "doctor", "status", "start", "daemon", "stop", "hide",
      "hotkey status", "hotkey enable", "hotkey restore":
      allowed = []
    case "preview": allowed = ["--duration"]
    case "exec": allowed = ["--lock-after", "--reason"]
    case "show", "lock": allowed = ["--reason"]
    default: throw usage("Unknown command.")
    }
    if command == "exec" {
      guard let first = child.first, !first.isEmpty else { throw usage("Expected -- COMMAND.") }
    } else if index != args.count {
      throw usage("Unexpected command delimiter.")
    }
    while let option = flags.popFirst() {
      guard allowed.remove(option) != nil else { throw usage("Unexpected or repeated option.") }
      switch option {
      case "--lock-after": lockAfter = true
      case "--duration":
        guard let value = flags.popFirst(), let n = Int(value), (1...60).contains(n) else {
          throw usage("Expected 1 to 60 seconds.")
        }
        seconds = n
      default:
        guard let value = flags.popFirst(), !value.hasPrefix("--") else {
          throw usage("Expected text.")
        }
        try Request.validate(reason: value)
        reason = value
      }
    }
    if command == "exec", reason != nil, !lockAfter {
      throw usage("--reason requires --lock-after.")
    }
  }
}
