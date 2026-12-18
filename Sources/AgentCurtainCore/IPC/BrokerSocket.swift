import Darwin
import Foundation

public struct Request: Codable {
  public enum Action: String, Codable { case status, renew, stop }
  public let action: Action
  public let id: UUID?
  public let ttl: Int?
  public init(_ action: Action, id: UUID? = nil, ttl: Int? = nil) {
    self.action = action
    self.id = id
    self.ttl = ttl
  }
}

public struct Reply: Codable {
  public let active: Bool
  public let lease: Lease?
  public let error: CurtainError?
  public init(_ lease: Lease? = nil, error: CurtainError? = nil) {
    active = lease != nil
    self.lease = lease
    self.error = error
  }
}

extension BrokerEngine {
  public func handle(_ request: Request) -> Reply {
    do {
      switch request.action {
      // Diagnostics must never cause a transition, even at the deadline.
      case .status: return Reply(remaining > 0 ? lease : nil)
      case .stop: try stop(id: request.id)
      case .renew:
        guard let id = request.id, let ttl = request.ttl else { throw Self.missing }
        try renew(id: id, seconds: ttl)
      }
      return Reply(lease)
    } catch { return Reply(error: .wrap(error)) }
  }
}

public let controlPath = "/tmp/dev.agentcurtain.\(getuid())/control.sock"
private let ipcError = CurtainError(
  "ipc_error", "The user-session broker did not respond correctly.")
private let busy = CurtainError(
  "busy", "Another curtain is already active.", "Check lease status first.")

private func address(_ path: String) throws -> sockaddr_un {
  guard path.hasPrefix("/"), path.utf8.count < 100, !path.utf8.contains(0) else {
    throw CurtainError("socket_path", "Expected an absolute socket path shorter than 100 bytes.")
  }
  var addr = sockaddr_un()
  addr.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
  addr.sun_family = sa_family_t(AF_UNIX)
  withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: path.utf8) }
  return addr
}

private func configure(_ fd: Int32) throws {
  var one: Int32 = 1
  guard fd >= 0, fcntl(fd, F_SETFD, FD_CLOEXEC) == 0, fcntl(fd, F_SETFL, O_NONBLOCK) == 0,
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &one, socklen_t(MemoryLayout.size(ofValue: one))) == 0
  else { throw ipcError }
}

private func sameUser(_ fd: Int32) -> Bool {
  var uid = uid_t.max
  var gid = gid_t.max
  return getpeereid(fd, &uid, &gid) == 0 && uid == getuid()
}

private struct Connection {
  let fd: Int32
  let deadline = DispatchTime.now().uptimeNanoseconds + 1_000_000_000
  func wait(_ event: Int32) throws {
    let now = DispatchTime.now().uptimeNanoseconds
    var pfd = pollfd(fd: fd, events: Int16(event), revents: 0)
    guard now < deadline, poll(&pfd, 1, Int32((deadline - now) / 1_000_000)) > 0,
      pfd.revents & Int16(event) != 0
    else { throw ipcError }
  }
  func writeLine(_ data: Data) throws {
    try data.withUnsafeBytes { bytes in
      var sent = 0
      while sent < bytes.count {
        try wait(POLLOUT)
        let n = send(fd, bytes.baseAddress!.advanced(by: sent), bytes.count - sent, 0)
        guard n > 0 else { throw ipcError }
        sent += n
      }
    }
  }
  func readLine() throws -> Data {
    var bytes = [UInt8](repeating: 0, count: 1024)
    var data = Data()
    while data.count < 8192 {
      try wait(POLLIN)
      let n = recv(fd, &bytes, bytes.count, 0)
      guard n > 0 else { throw ipcError }
      data.append(contentsOf: bytes.prefix(n))
      if let index = data.firstIndex(of: 10) { return data.prefix(upTo: index) }
    }
    throw ipcError
  }
}

public struct BrokerClient {
  public let path: String
  public init(path: String = controlPath) { self.path = path }
  public func call(_ request: Request) throws -> Reply {
    var addr = try address(path)
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    defer { if fd >= 0 { close(fd) } }
    try configure(fd)
    let connection = Connection(fd: fd)
    let result = withUnsafePointer(to: &addr) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        connect(fd, $0, socklen_t($0.pointee.sa_len))
      }
    }
    if result != 0 {
      if errno == ENOENT || errno == ECONNREFUSED { throw BrokerEngine.missing }
      guard errno == EINPROGRESS else { throw ipcError }
      try connection.wait(POLLOUT)
    }
    guard sameUser(fd) else { throw ipcError }
    try connection.writeLine(encode(request))
    let reply = try decode(Reply.self, connection.readLine())
    if let error = reply.error { throw error }
    return reply
  }
}

public final class BrokerServer {
  private let source: DispatchSourceRead
  private let queue = DispatchQueue(label: "dev.agentcurtain.control")
  public init(
    path: String = controlPath, handler: @escaping (Request) -> Reply,
    afterReply: @escaping () -> Void = {}
  ) throws {
    var addr = try address(path)
    let directory = (path as NSString).deletingLastPathComponent
    if mkdir(directory, 0o700) != 0 && errno != EEXIST { throw ipcError }
    let lockFD = open(directory, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
    guard lockFD >= 0 else { throw ipcError }
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    var running = false
    defer {
      if !running {
        close(lockFD)
        if fd >= 0 { close(fd) }
      }
    }
    var info = stat()
    guard fstat(lockFD, &info) == 0, info.st_uid == getuid(),
      info.st_mode & 0o077 == 0
    else { throw ipcError }
    guard flock(lockFD, LOCK_EX | LOCK_NB) == 0 else { throw busy }
    try configure(fd)
    if lstat(path, &info) == 0 {
      guard info.st_mode & S_IFMT == S_IFSOCK, info.st_uid == getuid(), unlink(path) == 0 else {
        throw ipcError
      }
    }
    let result = withUnsafePointer(to: &addr) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        bind(fd, $0, socklen_t($0.pointee.sa_len))
      }
    }
    guard result == 0, listen(fd, 8) == 0 else { throw ipcError }
    source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
    source.setEventHandler {
      let peer = accept(fd, nil, nil)
      guard peer >= 0 else { return }
      defer { close(peer) }
      guard sameUser(peer), (try? configure(peer)) != nil else { return }
      let connection = Connection(fd: peer)
      guard let line = try? connection.readLine() else { return }
      guard let request = try? decode(Request.self, line) else {
        try? connection.writeLine(encode(Reply(error: ipcError)))
        return
      }
      let result = handler(request)
      try? connection.writeLine(encode(result))
      afterReply()
    }
    source.setCancelHandler {
      close(fd)
      unlink(path)
      close(lockFD)
    }
    running = true
    source.resume()
  }
  deinit { source.cancel() }
}
