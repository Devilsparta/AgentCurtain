import Foundation
import LidCore
import Testing

@testable import AgentCurtainCore

private final class PowerFixture {
  var disabled: Bool?
  var profile = "default"
  var stamp = 1
  var journal = LeaseState()
  var writes = [ClamshellLeaseStateMachine.Write]()
  var failSave = false
  var failRestore = false
  var failEnable = false
  var stateBeforeWrite = [Bool]()
  let id = UUID()
  let ac = PowerReading(source: .ac, percent: 12)
  let low = PowerReading(source: .battery, percent: 20)
  var now: UInt64 = 15_000_000_000
  lazy var machine = load()
  func load() -> ClamshellLeaseStateMachine {
    ClamshellLeaseStateMachine(
      state: journal,
      snapshot: { [unowned self] in
        PowerSnapshot(disabled: self.disabled, fingerprint: self.profile, stamp: String(self.stamp))
      },
      persist: { [unowned self] state in
        if self.failSave { throw LidError.command }
        self.journal = try JSONDecoder().decode(LeaseState.self, from: JSONEncoder().encode(state))
      },
      write: { [unowned self] operation in
        self.writes.append(operation)
        self.stateBeforeWrite.append(self.journal.owned_by_us)
        if (operation == .restore && self.failRestore) || (operation == .enable && self.failEnable)
        {
          throw LidError.command
        }
        self.disabled = operation == .enable
        self.stamp += 1
      })
  }
  func start(_ mode: ClosedLidMode = .hour) throws {
    try machine.acquire(LeaseRequest(.acquire, id: id, mode: mode), now: now, battery: ac)
  }
}

struct LeaseTests {
  @Test(arguments: [nil, false] as [Bool?])
  func factoryDefault(_ disabled: Bool?) throws {
    let f = PowerFixture()
    f.disabled = disabled
    try f.start()
    #expect(f.journal.owned_by_us && f.journal.lease_id == f.id)
    #expect(f.journal.file_stamp == "2")
    try f.machine.tick(now: f.now, battery: f.ac)
    try f.machine.release(f.id)
    #expect(f.writes == [.enable, .restore])
    #expect(f.stateBeforeWrite == [true, true])
    #expect(f.journal.lease_id == nil && !f.journal.owned_by_us)
  }

  @Test(arguments: ["release", "disconnect", "expire", "battery", "recover"])
  func preservePreExisting(_ event: String) throws {
    let f = PowerFixture()
    f.disabled = true
    try f.start()
    #expect(!f.journal.owned_by_us)
    #expect(f.journal.yield_reason == "pre_existing_user_setting")
    switch event {
    case "expire": try f.machine.tick(now: f.now + 3_600_000_000_000, battery: f.ac)
    case "battery": try f.machine.tick(now: f.now, battery: f.low)
    case "recover": try f.machine.recover()
    default: try f.machine.release(f.id, reason: event)
    }
    #expect(f.writes.isEmpty && f.disabled == true)
    #expect(f.journal.lease_id == nil)
  }

  @Test(arguments: [nil, false] as [Bool?])
  func externalDisableOrDeletion(_ value: Bool?) throws {
    let f = PowerFixture()
    try f.start()
    f.disabled = value
    f.stamp += 1
    try f.machine.observe()
    #expect(f.journal.yield_reason == "external_disabled")
    f.disabled = true
    try f.machine.release(f.id)
    #expect(f.writes == [.enable])
  }

  @Test func externalReassertion() throws {
    let f = PowerFixture()
    try f.start()
    f.stamp += 1
    try f.machine.observe()
    #expect(!f.journal.owned_by_us && !f.journal.status.active)
    #expect(f.journal.yield_reason == "external_reasserted")
    try f.machine.release(f.id)
    #expect(f.writes == [.enable])
  }

  @Test func eofBeforeFileWatcher() throws {
    let f = PowerFixture()
    try f.start()
    f.stamp += 1
    try f.machine.release(f.id)
    #expect(f.writes == [.enable])
  }

  @Test func unrelatedPowerChanges() throws {
    let f = PowerFixture()
    try f.start()
    f.stamp += 1
    f.profile = "Display Sleep Timer:10"
    try f.machine.observe()
    try f.machine.observe()
    #expect(f.journal.baseline_non_sleep_settings_hash == f.profile)
    #expect(f.journal.owned_by_us)
    try f.machine.release(f.id)
    #expect(f.writes == [.enable, .restore])
    #expect(f.profile == "Display Sleep Timer:10")
  }

  @Test func rapidRotationAndLateEOF() throws {
    let f = PowerFixture()
    try f.start()
    let id = UUID()
    let next = LeaseRequest(.acquire, id: id, mode: .curtain)
    #expect(throws: ClamshellLeaseStateMachine.Failure.self) {
      try f.machine.acquire(next, now: f.now, battery: f.ac)
    }
    try f.machine.release(f.id, reason: "disconnected")
    try f.machine.acquire(next, now: f.now, battery: f.ac)
    try f.machine.release(f.id, reason: "disconnected")
    #expect(f.journal.lease_id == id && f.journal.owned_by_us)
    #expect(f.journal.expires_at_uptime_ns == nil)
    try f.machine.release(id)
    #expect(f.writes == [.enable, .restore, .enable, .restore])
  }

  @Test(arguments: [ClosedLidMode.hour, .twoHours, .fourHours])
  func expiryDoesNotDismiss(_ mode: ClosedLidMode) throws {
    let ui = Fixture()
    ui.store.config.closed_lid_mode = mode
    _ = ui.controller.handle(Request(.show))
    let f = PowerFixture()
    try f.start(ui.controller.lidMode)
    let end = try #require(f.journal.expires_at_uptime_ns)
    #expect(end == f.now + UInt64(mode.seconds ?? 0) * 1_000_000_000)
    try f.machine.tick(now: end - 1, battery: f.ac)
    #expect(f.journal.owned_by_us)
    try f.machine.tick(now: end, battery: f.ac)
    #expect(f.journal.yield_reason == "expired")
    #expect(f.writes == [.enable, .restore])
    #expect(ui.desktop.visible && ui.controller.lidMode == mode)
  }

  @Test func batteryGuard() throws {
    let f = PowerFixture()
    try f.start(.curtain)
    try f.machine.updateGuard(0, id: f.id)
    try f.machine.tick(now: f.now, battery: f.low)
    #expect(f.journal.owned_by_us)
    try f.machine.updateGuard(20, id: f.id)
    try f.machine.tick(now: f.now, battery: f.ac)
    try f.machine.tick(now: f.now, battery: f.low)
    #expect(f.journal.yield_reason == "low_battery")
    #expect(f.writes == [.enable, .restore])
    try f.machine.acquire(
      LeaseRequest(.acquire, id: UUID(), mode: .curtain), now: f.now, battery: f.low)
    #expect(f.writes.count == 2)
  }

  @Test func rebootRecovery() throws {
    let f = PowerFixture()
    try f.start()
    var rebooted = f.load()
    try rebooted.recover()
    try rebooted.recover()
    #expect(f.writes == [.enable, .restore])
    #expect(!f.journal.owned_by_us)
  }

  @Test func failedSaveNeverEnables() {
    let f = PowerFixture()
    f.failSave = true
    #expect(throws: LidError.self) { try f.start() }
    #expect(f.writes.isEmpty)
  }

  @Test func failureRemainsRecoverable() throws {
    let f = PowerFixture()
    f.failEnable = true
    #expect(throws: LidError.self) { try f.start() }
    #expect(f.journal.owned_by_us)
    f.failRestore = true
    #expect(throws: LidError.self) { try f.machine.recover() }
    #expect(f.journal.owned_by_us)
    f.failRestore = false
    var retry = f.load()
    try retry.recover()
    #expect(!f.journal.owned_by_us)
  }

  @Test func snapshots() throws {
    let first = try PowerSnapshot.parse(
      ["Custom Profile": ["AC Power": ["SleepDisabled": 1, "Timer": 4]]], live: false, stamp: "1")
    let other = try PowerSnapshot.parse(
      ["Custom Profile": ["AC Power": ["Timer": 4]], "SleepDisabled": false], live: true, stamp: "2"
    )
    let nested = try PowerSnapshot.parse(
      ["SystemPowerSettings": ["SleepDisabled": true]], live: nil, stamp: "2")
    let fallback = try PowerSnapshot.parse([:], live: true, stamp: "3")
    #expect(first.fingerprint == other.fingerprint)
    #expect(first.disabled == true && other.disabled == false)
    #expect(nested.disabled == true && fallback.disabled == true)
  }

  @Test func trashAndReplacement() {
    #expect(
      Lid.shouldRemove(
        appPresent: false, clientPath: "/Users/x/.Trash/AgentCurtain.app", clientPresent: true))
    #expect(Lid.shouldRemove(appPresent: false, clientPath: nil, clientPresent: false))
    #expect(!Lid.shouldRemove(appPresent: true, clientPath: nil, clientPresent: false))
    #expect(
      !Lid.shouldRemove(
        appPresent: false, clientPath: "/Applications/Copy.app", clientPresent: true))
  }

  @Test func fixedPowerOperations() {
    #expect(ClamshellLeaseStateMachine.Write.enable.arguments == ["-a", "disablesleep", "1"])
    #expect(ClamshellLeaseStateMachine.Write.restore.arguments == ["-a", "disablesleep", "0"])
    #expect(!LidAction.commands.contains("sleepnow"))
  }

  @Test func renderingOnlySuspendedWithoutExternalDisplay() {
    for closed in [true, false] {
      for external in [true, false] {
        #expect(Lid.pause(closed: closed, external: external) == (closed && !external))
      }
    }
  }

  @Test func previewNeverGrantsLease() {
    let f = Fixture()
    f.store.config.closed_lid_mode = .curtain
    _ = f.controller.handle(Request(.preview))
    #expect(f.controller.lidMode == .off)
    _ = f.controller.handle(Request(.begin, id: UUID()))
    #expect(f.controller.lidMode == .curtain)
    f.controller.requestOSLockAndDismiss()
    #expect(f.controller.lidMode == .off)
    #expect(f.desktop.visible)
  }
}

struct LeaseTransportTests {
  @Test func deletedPlistKeyBeatsStaleLiveValue() throws {
    var prefs = [String: Any]()
    var writes = [ClamshellLeaseStateMachine.Write]()
    let id = UUID()
    var machine = ClamshellLeaseStateMachine(
      snapshot: {
        try PowerSnapshot.parse(
          prefs, live: writes.isEmpty ? nil : true, stamp: prefs.isEmpty ? "1" : "2")
      }, persist: { _ in },
      write: { operation in
        writes.append(operation)
        prefs["SleepDisabled"] = true
      })
    try machine.acquire(.init(.acquire, id: id, mode: .hour), now: 0, battery: .init())
    prefs.removeAll()
    try machine.observe()
    #expect(machine.state.yield_reason == "external_disabled")
    try machine.release(id)
    #expect(writes == [.enable])
  }

  @Test func realSocketEOFReleasesOwnedLease() throws {
    var pair = [Int32](repeating: -1, count: 2)
    try #require(socketpair(AF_UNIX, SOCK_STREAM, 0, &pair) == 0)
    defer { close(pair[0]) }
    try Transport.configure(pair[0])
    try Transport.configure(pair[1])
    let f = PowerFixture()
    let request = LeaseRequest(.acquire, id: f.id, mode: .twoHours)
    try Transport.sendMessage(request, fd: pair[1])
    var data = Data()
    let received = try Transport.receive(LeaseRequest.self, fd: pair[0], buffer: &data)
    try f.machine.acquire(try #require(received.first), now: f.now, battery: f.ac)
    try Transport.sendMessage(f.machine.state.status, fd: pair[0])
    let response = try Transport.receive(LeaseStatus.self, fd: pair[1], buffer: &data)
    #expect(response.first?.owned == true)
    let start = Lid.uptime
    close(pair[1])
    do {
      _ = try Transport.receive(LeaseRequest.self, fd: pair[0], buffer: &data)
      Issue.record("Expected EOF")
    } catch LidError.socket { try f.machine.release(f.id) }
    #expect(f.writes == [.enable, .restore])
    #expect(Lid.uptime - start < 1_000_000_000)
  }

  @Test func framedMessagesRejectOversize() throws {
    var pair = [Int32](repeating: -1, count: 2)
    try #require(socketpair(AF_UNIX, SOCK_STREAM, 0, &pair) == 0)
    defer {
      close(pair[0])
      close(pair[1])
    }
    var input = Data()
    try Transport.sendMessage(String(repeating: "x", count: 2048), fd: pair[1])
    #expect(throws: LidError.self) {
      try Transport.receive(String.self, fd: pair[0], buffer: &input)
    }
  }
}
