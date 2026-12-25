import AgentCurtainCore
import Foundation
import LidCore

// One queue owns all file descriptors. Never wait for pmset on AppKit's main queue.
final class LidClient {
  private let queue = DispatchQueue(label: "dev.agentcurtain.lid-client")
  private var reader: DispatchSourceRead?
  private var input = Data()
  private var selected: ClosedLidMode = .off
  private var threshold = 20
  private let lock = NSLock()
  private var generation = UUID()
  private(set) var status = LeaseStatus()

  func sync(mode: ClosedLidMode, guardPercent: Int) {
    if selected == mode {
      if mode != .off && threshold != guardPercent {
        let id = generation
        queue.async {
          guard let fd = self.reader.map({ Int32($0.handle) }) else { return }
          try? Transport.sendMessage(
            LeaseRequest(.guardPercent, id: id, guardPercent: guardPercent), fd: fd)
        }
      }
      threshold = guardPercent
      return
    }
    let old = generation
    selected = mode
    threshold = guardPercent
    let id = UUID()
    lock.withLock { generation = id }
    status = LeaseStatus(mode == .off ? "inactive" : "connecting")
    queue.async {
      self.finish(old)
      guard mode != .off else { return }
      guard LidInstallation.installed else {
        self.publish(LeaseStatus("helper_missing_or_outdated"), id)
        return
      }
      guard self.lock.withLock({ self.generation == id }) else { return }
      self.connect(LeaseRequest(.acquire, id: id, mode: mode, guardPercent: guardPercent))
    }
  }

  private func publish(_ new: LeaseStatus, _ id: UUID) {
    DispatchQueue.main.async { if id == self.generation { self.status = new } }
  }

  private func finish(_ id: UUID) {
    guard let reader else { return }
    let fd = Int32(reader.handle)
    try? Transport.sendMessage(LeaseRequest(.release, id: id), fd: fd)
    // Half-close, then drain until EOF. A rapid next activation cannot overtake release.
    shutdown(fd, SHUT_WR)
    var pollFD = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
    var bytes = [UInt8](repeating: 0, count: 1024)
    let deadline = Lid.uptime + 1_000_000_000
    while Lid.uptime < deadline && poll(&pollFD, 1, 1000) > 0
      && recv(fd, &bytes, bytes.count, 0) > 0
    {}
    reader.cancel()
    self.reader = nil
  }

  private func connect(_ request: LeaseRequest) {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    do {
      guard fd >= 0 else { throw LidError.socket }
      try Transport.address(fd, bindServer: false)
      try Transport.configure(fd)
      var uid = uid_t.max
      var gid = gid_t.max
      guard getpeereid(fd, &uid, &gid) == 0, uid == 0 else { throw LidError.credentials }
      try Transport.sendMessage(request, fd: fd)
    } catch {
      if fd >= 0 { close(fd) }
      publish(LeaseStatus("helper_unavailable"), request.id)
      return
    }
    let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
    reader = source
    input.removeAll()
    source.setCancelHandler { close(fd) }
    source.setEventHandler { [weak self] in
      guard let self, self.reader?.handle == UInt(fd) else { return }
      do {
        let responses = try Transport.receive(LeaseStatus.self, fd: fd, buffer: &self.input)
        for status in responses {
          self.publish(status, request.id)
          if !status.active {
            self.reader?.cancel()
            self.reader = nil
            return
          }
        }
      } catch {
        self.reader?.cancel()
        self.reader = nil
        self.publish(LeaseStatus("helper_disconnected"), request.id)
      }
    }
    source.resume()
  }
}
