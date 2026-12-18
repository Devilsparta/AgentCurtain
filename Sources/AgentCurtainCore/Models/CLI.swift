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
