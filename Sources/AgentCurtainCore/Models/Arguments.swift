import Foundation

public struct Arguments {
  public static let usage = """
    AgentCurtain \(version) • macOS 14+
    Usage: agent-curtain <command> [--json]
      start | daemon | stop
      on [--theme NAME] [--no-keep-awake] | off | toggle
      theme [\(Theme.allCases.map(\.rawValue).joined(separator: "|"))]
      speed [still|slow|normal|brisk]
      fps [auto|120|60|30|15|static]
      power [off|curtain|30m|1h|2h|4h]
      power guard [0|10|20|30]
      lock                                  alias for on (full privacy curtain)
      preview [--duration 4] [--theme NAME]
      status | doctor
      hotkey status | enable | restore     app shortcuts only (⌃⌘L)
      exec [--curtain] [--keep-curtain] [--json] -- COMMAND [ARG...]
      prompt-hud [mode redacted|count|apps|detailed|preview|off]
      prompt-hud style pill|mono|ambient|a|b|c
      prompt-hud position top-right|top-center|top-left|bottom-left
      notifications [mode count|redacted|apps|preview|detailed|off]
      notifications position top-left|top-center|top-right|bottom-left
      power lid [off|curtain|always|1h|2h|4h]
      power lid install-helper|uninstall-helper|manual-commands
      --help | --version

    Full curtain blocks shoulder surfing, stray input, ⌘Tab, ⌥⌘Esc and focus theft.
    Esc, the app shortcut, the corner button and toggle request macOS lock on exit (0-frame exposure).
    The macOS session stays unlocked for AX/CDP/CLI agents; press Control-Command-Q anytime to lock macOS directly.
    Preview, off and stop dismiss without locking.
    """
  public let command: String
  public let json: Bool
  public private(set) var seconds = 4
  public private(set) var reason: String?
  public private(set) var curtain = false
  public private(set) var keepCurtain = false
  public let child: [String]
  public private(set) var lidAction: LidAction?
  public private(set) var change: PreferenceChange?
  public private(set) var theme: Theme?
  public private(set) var noKeepAwake = false

  public static func header(_ args: [String]) -> (String, Bool) {
    let options = args.prefix { $0 != "--" }
    let names = options.filter { $0 != "--json" }
    var name = names.first ?? "--help"
    if name == "hotkey", names.count >= 2 { name += " " + names[1] }
    if name == "power", names.dropFirst().first == "guard" { name = "power guard" }
    if name == "power", names.dropFirst().first == "lid" { name = "power lid" }
    return (name, options.contains("--json"))
  }

  public init(_ args: [String]) throws {
    (command, json) = Self.header(args)
    let index = args.firstIndex(of: "--") ?? args.count
    child = Array(args.dropFirst(index + 1))
    var flags = args.prefix(index).filter { $0 != "--json" }.dropFirst(
      command.contains(" ") ? 2 : 1)
    func usage(_ message: String) -> CurtainError {
      CurtainError("usage", message, "See agent-curtain --help.")
    }
    var allowed: Set<String>
    switch command {
    case "--version", "--help", "help", "doctor", "status", "start", "daemon", "stop", "hide",
      "off", "toggle",
      "hotkey status", "hotkey enable", "hotkey restore":
      allowed = []
    case "notifications":
      if let key = flags.popFirst() {
        guard let value = flags.popFirst() else { throw usage("Missing notification HUD value.") }
        switch key {
        case "mode":
          change = NotificationHUDMode(argument: value).map(PreferenceChange.notificationMode)
        case "position":
          change = PromptHUDPosition(rawValue: value).map(PreferenceChange.notificationPosition)
        default: break
        }
        guard change != nil else { throw usage("Invalid notification HUD setting.") }
      }
      allowed = []
    case "prompt-hud":
      if let key = flags.popFirst() {
        guard let value = flags.popFirst() else { throw usage("Missing HUD value.") }
        switch key {
        case "mode": change = PromptHUDMode(argument: value).map(PreferenceChange.hudMode)
        case "style": change = PromptHUDStyle(argument: value).map(PreferenceChange.hudStyle)
        case "position":
          change = PromptHUDPosition(rawValue: value).map(PreferenceChange.hudPosition)
        default: break
        }
        guard change != nil else { throw usage("Invalid HUD setting.") }
      }
      allowed = []
    case "power lid":
      if let value = flags.popFirst() {
        lidAction = LidAction(rawValue: value)
        change = ClosedLidMode(argument: value).map(PreferenceChange.lid)
        guard change != nil || lidAction != nil else { throw usage("Invalid closed-lid option.") }
      }
      allowed = []
    case "speed", "fps", "power", "power guard":
      if let value = flags.popFirst() {
        switch command {
        case "speed": change = MotionSpeed(rawValue: value).map(PreferenceChange.speed)
        case "fps": change = FrameRate(rawValue: value).map(PreferenceChange.fps)
        case "power": change = PowerPreset(rawValue: value).map(PreferenceChange.power)
        default:
          if ["0", "10", "20", "30"].contains(value), let percent = Int(value) {
            change = .guardPercent(percent)
          }
        }
        guard change != nil else { throw usage("Invalid value for \(command).") }
      }
      allowed = []
    case "theme":
      if let value = flags.popFirst() {
        guard let parsed = Theme(rawValue: value) else {
          throw usage("Expected one of \(Theme.allCases.map(\.rawValue).joined(separator: ", ")).")
        }
        theme = parsed
      }
      allowed = []
    case "preview": allowed = ["--duration", "--theme"]
    case "exec": allowed = ["--curtain", "--keep-curtain"]
    case "on", "show", "lock": allowed = ["--reason", "--theme", "--no-keep-awake"]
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
      case "--no-keep-awake": noKeepAwake = true
      case "--theme":
        guard let value = flags.popFirst(), let parsed = Theme(rawValue: value) else {
          throw usage("Expected one of \(Theme.allCases.map(\.rawValue).joined(separator: ", ")).")
        }
        theme = parsed
      case "--curtain": curtain = true
      case "--keep-curtain":
        keepCurtain = true
        curtain = true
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
  }
}
