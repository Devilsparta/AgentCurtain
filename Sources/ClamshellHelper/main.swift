import Darwin
import Foundation
import LidCore

private let journal = URL(fileURLWithPath: Lid.stateFile)

private func setDisabled(_ operation: ClamshellLeaseStateMachine.Write) throws {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
  process.arguments = operation.arguments
  let done = DispatchSemaphore(value: 0)
  process.terminationHandler = { _ in done.signal() }
  try process.run()
  if done.wait(timeout: .now() + 3) == .timedOut {
    if process.isRunning { process.terminate() }
    throw LidError.command
  }
  guard process.terminationStatus == 0 else { throw LidError.command }
}

private func loadMachine() throws -> ClamshellLeaseStateMachine {
  let saved: LeaseState
  if FileManager.default.fileExists(atPath: journal.path) {
    saved = try JSONDecoder().decode(LeaseState.self, from: Data(contentsOf: journal))
  } else {
    saved = LeaseState()
  }
  return ClamshellLeaseStateMachine(
    state: saved, snapshot: PowerSnapshot.current,
    persist: {
      try JSONEncoder().encode($0).write(to: journal, options: .atomic)
      let fd = open(journal.path, O_RDONLY | O_NOFOLLOW)
      guard fd >= 0 else { throw LidError.command }
      defer { close(fd) }
      guard fsync(fd) == 0 else { throw LidError.command }
    }, write: setDisabled)
}

private final class Peer {
  let source: DispatchSourceRead
  let path: String
  var id: UUID?
  var input = Data()
  init(_ fd: Int32, path: String) {
    self.path = path
    source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
    source.setCancelHandler { close(fd) }
  }
}

// launchd restarts on failure. Recovery must succeed before the listener opens.
// No process or argument names come from the wire.
private final class Service {
  var lease: ClamshellLeaseStateMachine
  let pin: String
  var peers = [Int32: Peer]()
  var listener: DispatchSourceRead?
  var watch: DispatchSourceFileSystemObject?
  let clock = DispatchSource.makeTimerSource(queue: .main)
  let terminate = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
  var missingSince: UInt64?
  var lastPath: String?

  init(_ machine: ClamshellLeaseStateMachine) throws {
    lease = machine
    pin = try String(contentsOfFile: Lid.directory + "/client-pin", encoding: .utf8)
      .trimmingCharacters(in: .whitespacesAndNewlines)
  }

  func run() throws -> Never {
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    try Transport.configure(fd)
    unlink(Lid.socketPath)
    try Transport.address(fd, bindServer: true)
    guard chmod(Lid.socketPath, 0o666) == 0, listen(fd, 8) == 0 else { throw LidError.socket }
    let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
    listener = source
    source.setEventHandler { self.admit(accept(fd, nil, nil)) }
    source.resume()

    // Watch the containing directory so atomic plist replacements cannot lose the watch.
    let dir = open("/Library/Preferences", O_EVTONLY | O_CLOEXEC)
    if dir >= 0 {
      let observer = DispatchSource.makeFileSystemObjectSource(
        fileDescriptor: dir, eventMask: [.write, .rename], queue: .main)
      observer.setEventHandler { if self.lease.state.owned_by_us { self.check() } }
      observer.setCancelHandler { close(dir) }
      watch = observer
      observer.resume()
    }
    clock.schedule(deadline: .now(), repeating: .seconds(2))
    clock.setEventHandler { self.check() }
    clock.resume()
    signal(SIGTERM, SIG_IGN)
    terminate.setEventHandler {
      if let id = self.lease.state.lease_id {
        do { try self.lease.release(id) } catch { exit(1) }
      }
      unlink(Lid.socketPath)
      exit(0)
    }
    terminate.resume()
    dispatchMain()
  }

  func admit(_ fd: Int32) {
    guard fd >= 0 else { return }
    guard peers.count < 8, (try? Transport.configure(fd)) != nil,
      let path = authorizedClient(fd, pin: pin)
    else {
      close(fd)
      return
    }
    let peer = Peer(fd, path: path)
    peers[fd] = peer
    peer.source.setEventHandler { [weak peer] in
      guard let peer, self.peers[fd] === peer else { return }
      do {
        for request in try Transport.receive(LeaseRequest.self, fd: fd, buffer: &peer.input) {
          try self.handle(request, fd: fd, peer: peer)
        }
      } catch { self.disconnect(fd) }
    }
    peer.source.resume()
    DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak peer] in
      if let peer, self.peers[fd] === peer, peer.id == nil { self.disconnect(fd) }
    }
  }

  func handle(_ request: LeaseRequest, fd: Int32, peer: Peer) throws {
    switch request.action {
    case .acquire:
      guard peer.id == nil, lease.state.lease_id == nil else {
        try Transport.sendMessage(LeaseStatus("busy"), fd: fd)
        return
      }
      peer.id = request.id
      lastPath = peer.path
      try lease.acquire(request, now: Lid.uptime, battery: .current())
    case .release, .guardPercent:
      guard peer.id == request.id, lease.state.lease_id == request.id else {
        throw LidError.invalidMessage
      }
      if request.action == .release {
        try lease.release(request.id)
      } else {
        try lease.updateGuard(request.guardPercent, id: request.id)
        try lease.tick(now: Lid.uptime, battery: .current())
      }
    }
    try Transport.sendMessage(lease.state.status, fd: fd)
    if lease.state.lease_id == nil { peer.id = nil }
  }

  func disconnect(_ fd: Int32) {
    guard let peer = peers.removeValue(forKey: fd) else { return }
    peer.source.cancel()
    if let id = peer.id {
      do { try lease.release(id, reason: "disconnected") } catch { exit(1) }
    }
  }

  func check() {
    let fm = FileManager.default
    let missing = Lid.shouldRemove(
      appPresent: fm.fileExists(atPath: Lid.app), clientPath: lastPath,
      clientPresent: lastPath.map { fm.fileExists(atPath: $0) } ?? false)
    if missing {
      if let id = lease.state.lease_id {
        do { try lease.release(id, reason: "app_removed") } catch { exit(1) }
      }
      // Allow a short in-place bundle upgrade before deleting the installation.
      if missingSince == nil { missingSince = Lid.uptime }
      if Lid.uptime - (missingSince ?? 0) >= 6_000_000_000 { removeService() }
      return
    }
    missingSince = nil
    guard let id = lease.state.lease_id else { return }
    let before = lease.state.status
    do { try lease.tick(now: Lid.uptime, battery: .current()) } catch { exit(1) }
    if lease.state.status != before, let (fd, peer) = peers.first(where: { $0.value.id == id }) {
      do {
        try Transport.sendMessage(lease.state.status, fd: fd)
        if lease.state.lease_id == nil { peer.id = nil }
      } catch { disconnect(fd) }
    }
  }

  func removeService() -> Never {
    guard !lease.state.owned_by_us else { exit(1) }
    for name in ["lease-state.json", "client-pin", "version", Lid.binary] {
      unlink(Lid.directory + "/" + name)
    }
    rmdir(Lid.directory)
    unlink(Lid.socketPath)
    unlink(Lid.plist)
    let ctl = Process()
    ctl.executableURL = URL(fileURLWithPath: "/bin/launchctl")
    ctl.arguments = ["bootout", "system/" + Lid.label]
    try? ctl.run()
    exit(0)
  }
}

private func start() throws {
  guard geteuid() == 0 else { throw LidError.credentials }
  let directory = open(Lid.directory, O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
  var info = stat()
  guard directory >= 0, fstat(directory, &info) == 0, info.st_uid == 0, info.st_mode & 0o022 == 0,
    flock(directory, LOCK_EX | LOCK_NB) == 0
  else { throw LidError.credentials }
  defer { close(directory) }
  var machine = try loadMachine()
  try machine.recover()
  if CommandLine.arguments.dropFirst() == ["--recover"] { return }
  guard CommandLine.arguments.count == 1 else { throw LidError.command }
  try Service(machine).run()
}

do { try start() } catch { exit(1) }
