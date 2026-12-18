import Foundation

public let version = "0.1.0"

public struct CurtainError: Error, Codable, Equatable {
  public let code, message, recovery: String
  public init(
    _ code: String, _ message: String, _ recovery: String = "Run agent-curtain doctor --json."
  ) {
    self.code = code
    self.message = message
    self.recovery = recovery
  }

  public static func wrap(_ error: Error) -> Self {
    error as? Self ?? Self("system_error", error.localizedDescription)
  }
}

public struct Envelope<T: Encodable>: Encodable {
  public let version = AgentCurtainCore.version
  public let ok: Bool
  public let command: String
  public let data: T?
  public let error: CurtainError?
  public init(_ command: String, data: T) {
    self.command = command
    ok = true
    self.data = data
    error = nil
  }
  public init(_ command: String, error: CurtainError) {
    self.command = command
    ok = false
    data = nil
    self.error = error
  }
}

public func encode<T: Encodable>(_ value: T, pretty: Bool = false) throws -> Data {
  let encoder = JSONEncoder()
  encoder.outputFormatting =
    pretty
    ? [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    : [.sortedKeys, .withoutEscapingSlashes]
  encoder.dateEncodingStrategy = .iso8601
  return try encoder.encode(value) + Data([10])
}

public func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
  let decoder = JSONDecoder()
  decoder.dateDecodingStrategy = .iso8601
  return try decoder.decode(type, from: data)
}

public struct Arguments {
  public static let usage = """
    AgentCurtain 0.1.0  •  macOS 14+  •  user session only
    Usage: agent-curtain <command> [--json]
      status | doctor
      preview-curtain [--duration 4] [--reason TEXT]
      exec [--ttl 120] [--reason TEXT] [--always-curtain] [--json] -- COMMAND [ARG...]
      lease start [--ttl 120] [--reason TEXT]
      lease renew --lease-id UUID [--ttl 120]
      lease status
      lease stop [--lease-id UUID]
      enable --dry-run
      --help | --version

    Unlock manually before use. Protected mode may lock the Mac on interruption.
    A standalone lease also locks on stop or expiry. Preview never locks.
    No system installation or authentication changes are supported.
    """
  public private(set) var command: String
  public let json: Bool
  public private(set) var seconds = 120
  public private(set) var reason = "Computer-use session"
  public private(set) var leaseID: UUID?
  public private(set) var shield = false
  public private(set) var dryRun = false
  public let child: [String]

  public static func header(_ args: [String]) -> (String, Bool) {
    let options = args.prefix { $0 != "--" }
    let names = options.filter { $0 != "--json" }
    var name = names.first ?? "--help"
    if name == "lease", names.count >= 2 { name += " " + names[1] }
    return (name, options.contains("--json"))
  }

  public init(_ args: [String]) throws {
    (command, json) = Self.header(args)
    let index = args.firstIndex(of: "--") ?? args.count
    child = Array(args.dropFirst(index + 1))
    var flags = args.prefix(index).filter { $0 != "--json" }.dropFirst(
      command.hasPrefix("lease ") ? 2 : 1)
    func usage(_ message: String) -> CurtainError {
      CurtainError("usage", message, "See agent-curtain --help.")
    }
    var allowed: Set<String>
    switch command {
    case "--help", "help", "--version", "doctor", "status", "lease status": allowed = []
    case "preview-curtain":
      seconds = 4
      reason = "AgentCurtain Privacy Shield Demo"
      allowed = ["--duration", "--reason"]
    case "exec": allowed = ["--ttl", "--reason", "--always-curtain"]
    case "lease start": allowed = ["--ttl", "--reason"]
    case "lease renew": allowed = ["--ttl", "--lease-id"]
    case "lease stop": allowed = ["--lease-id"]
    case "enable": allowed = ["--dry-run"]
    case "disable": allowed = ["--emergency-restore"]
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
      case "--always-curtain": shield = true
      case "--dry-run": dryRun = true
      case "--emergency-restore": break
      case "--ttl", "--duration":
        guard let value = flags.popFirst(), let n = Int(value), (1...3600).contains(n) else {
          throw usage("Expected 1 to 3600 seconds.")
        }
        seconds = n
      case "--reason":
        guard let value = flags.popFirst(), (1...240).contains(value.count), !value.hasPrefix("--"),
          value.rangeOfCharacter(from: .controlCharacters) == nil
        else { throw usage("Expected short, single-line display text.") }
        reason = value
      default:
        guard let value = flags.popFirst(), let id = UUID(uuidString: value) else {
          throw usage("Invalid lease ID.")
        }
        leaseID = id
      }
    }
    if command == "lease renew", leaseID == nil { throw usage("Missing --lease-id.") }
  }
}

public struct ExitReport: Codable, Equatable {
  public let mode: String
  public let exit_code: Int32
  public init(mode: String, code: Int32) {
    self.mode = mode
    exit_code = code
  }
}
