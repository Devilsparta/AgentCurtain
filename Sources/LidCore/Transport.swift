import Darwin
import Foundation
import Security

public enum LidError: Error { case socket, credentials, invalidMessage, command }

public enum Transport {
  public static func address(_ fd: Int32, bindServer: Bool) throws {
    var addr = sockaddr_un()
    addr.sun_family = sa_family_t(AF_UNIX)
    addr.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
    withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: Lid.socketPath.utf8) }
    let result = withUnsafePointer(to: &addr) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        let len = socklen_t($0.pointee.sa_len)
        return bindServer ? bind(fd, $0, len) : connect(fd, $0, len)
      }
    }
    guard result == 0 else { throw LidError.socket }
  }

  public static func configure(_ fd: Int32) throws {
    var one: Int32 = 1
    guard fd >= 0, fcntl(fd, F_SETFD, FD_CLOEXEC) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0,
      setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, 4) == 0
    else { throw LidError.socket }
  }

  public static func sendMessage<T: Encodable>(_ object: T, fd: Int32) throws {
    let bytes = try JSONEncoder().encode(object) + Data([10])
    let count = bytes.withUnsafeBytes { send(fd, $0.baseAddress!, $0.count, 0) }
    guard count == bytes.count else { throw LidError.socket }
  }

  public static func receive<T: Decodable>(_ type: T.Type, fd: Int32, buffer: inout Data) throws
    -> [T]
  {
    var bytes = [UInt8](repeating: 0, count: 4096)
    let count = recv(fd, &bytes, bytes.count, 0)
    if count < 0 && (errno == EINTR || errno == EAGAIN) { return [] }
    guard count > 0 else { throw LidError.socket }
    buffer.append(contentsOf: bytes.prefix(count))
    var result = [T]()
    while let newline = buffer.firstIndex(of: 10) {
      guard buffer.distance(from: buffer.startIndex, to: newline) < 1024 else {
        throw LidError.invalidMessage
      }
      result.append(try JSONDecoder().decode(type, from: buffer[..<newline]))
      buffer.removeSubrange(...newline)
    }
    guard buffer.count < 1024 else { throw LidError.invalidMessage }
    return result
  }

  public static func cdHash(_ code: SecStaticCode) throws -> String {
    var info: CFDictionary?
    guard SecCodeCopySigningInformation(code, [], &info) == errSecSuccess,
      let hash = (info as? [String: Any])?[kSecCodeInfoUnique as String] as? Data
    else { throw LidError.credentials }
    return hash.map { String(format: "%02x", $0) }.joined()
  }

  public static func bundlePin(_ app: String) throws -> String {
    var code: SecStaticCode?
    guard
      SecStaticCodeCreateWithPath(URL(fileURLWithPath: app) as CFURL, [], &code) == errSecSuccess,
      let code, SecStaticCodeCheckValidity(code, [], nil) == errSecSuccess
    else { throw LidError.credentials }
    return try cdHash(code)
  }
}
