import Foundation

public struct ShortcutConfig: Codable, Equatable {
  public let enabled: Bool
  public let additional: String?
  public let key: String?
  public init(enabled: Bool = true, additional: String? = nil, key: String? = nil) {
    self.key = key
    self.enabled = enabled
    self.additional = additional
  }
  public init(from decoder: Decoder) throws {
    let values = try decoder.container(keyedBy: CodingKeys.self)
    self.init(
      enabled: try values.decodeIfPresent(Bool.self, forKey: .enabled) ?? true,
      additional: try values.decodeIfPresent(String.self, forKey: .additional),
      key: try values.decodeIfPresent(String.self, forKey: .key))
  }
  public var letters: [String] {
    [(key ?? "L").uppercased()] + (additional.map { [$0.uppercased()] } ?? [])
  }
  public func validated() throws -> Self {
    for key in [key, additional].compactMap({ $0 }) {
      guard key.utf8.count == 1, let byte = key.utf8.first,
        (65...90).contains(byte) || (97...122).contains(byte),
        key.uppercased() != "Q", Set(letters).count == letters.count
      else {
        throw CurtainError(
          "invalid_shortcut", "Use distinct ASCII letters. Q is reserved for macOS.",
          "Check ~/.config/agent-curtain/config.json.")
      }
    }
    return self
  }
  public func withEnabled(_ enabled: Bool) -> Self {
    Self(enabled: enabled, additional: additional, key: key)
  }
}

public protocol ConfigStore {
  func load() throws -> ShortcutConfig
  func save(_ value: ShortcutConfig) throws
}
public struct FileConfig: ConfigStore {
  private let file = FileManager.default.homeDirectoryForCurrentUser
    .appendingPathComponent(".config/agent-curtain/config.json")
  public init() {}
  public func load() throws -> ShortcutConfig {
    guard FileManager.default.fileExists(atPath: file.path) else { return ShortcutConfig() }
    return try decode(ShortcutConfig.self, Data(contentsOf: file)).validated()
  }
  public func save(_ value: ShortcutConfig) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try encode(value.validated(), pretty: true).write(to: file, options: .atomic)
  }
}

public protocol ShortcutRegistering: AnyObject {
  func register(letter: String) throws
  func unregisterAll()
}

public struct HotkeyStatus: Codable {
  public let hotkey_hijacked: Bool
  public let configured: [String]
  public let enabled: Bool
  public let registered: Bool
  public let issue: String?
  public init(config: ShortcutConfig, registered: Bool, issue: String? = nil) {
    hotkey_hijacked = false
    configured = config.letters.map { "⌃⌘" + $0 }
    enabled = config.enabled
    self.registered = registered
    self.issue = issue
  }
}

// Only this application's shortcuts are registered. All changes roll back as a group.
public final class HotkeyManager {
  private let store: ConfigStore
  private let registry: ShortcutRegistering
  private var config = ShortcutConfig(enabled: false)
  private var registered = false
  public private(set) var issue: String?
  public init(store: ConfigStore, registry: ShortcutRegistering) {
    self.store = store
    self.registry = registry
  }
  public var status: HotkeyStatus {
    HotkeyStatus(config: config, registered: registered, issue: issue)
  }
  private func apply(_ value: ShortcutConfig) throws {
    unregister()
    if value.enabled {
      do {
        for letter in value.letters { try registry.register(letter: letter) }
        registered = true
      } catch {
        unregister()
        throw error
      }
    }
  }
  public func start() {
    do {
      config = try store.load().validated()
      try apply(config)
      issue = nil
    } catch {
      unregister()
      issue = CurtainError.wrap(error).message
    }
  }
  public func setEnabled(_ enabled: Bool) throws {
    let next = try store.load().validated().withEnabled(enabled)
    let old = config
    let wasActive = registered
    do {
      try apply(next)
      try store.save(next)
      config = next
      issue = nil
    } catch {
      unregister()
      if wasActive { try? apply(old) }
      issue = CurtainError.wrap(error).message
      throw error
    }
  }
  public func unregister() {
    registry.unregisterAll()
    registered = false
  }
}
