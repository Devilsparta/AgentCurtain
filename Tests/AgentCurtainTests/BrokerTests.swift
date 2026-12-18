import Foundation
import Testing

@testable import AgentCurtainCore

final class BrokerTests {
  private var elapsed = 0.0
  private var reasons = [EndReason]()
  private let lock = MockLock()
  private lazy var broker = BrokerEngine(
    now: { [unowned self] in self.elapsed },
    wall: { [unowned self] in Date(timeIntervalSince1970: self.elapsed) },
    onRequireRelock: { [unowned self] reason in
      self.reasons.append(reason)
      self.lock.lock()
    })
  @discardableResult private func start() throws -> Lease {
    try broker.start(seconds: 10, reason: "test", curtainConfirmed: true, session: .unlocked)
  }

  @Test func testRequiresCurtainAndUnlockedConsole() throws {
    for state in [Session.offConsole, .screenLocked, .unlocked] {
      #expect(throws: (any Error).self) {
        try broker.start(seconds: 10, reason: "", curtainConfirmed: false, session: state)
      }
      if state != .unlocked {
        #expect(throws: (any Error).self) {
          try broker.start(seconds: 10, reason: "", curtainConfirmed: true, session: state)
        }
      }
    }
    #expect(broker.lease == nil)
    #expect(throws: (any Error).self) { try broker.stop(id: nil) }
    #expect((lock.count) == 0)
  }
  @Test func testRenewAndStop() throws {
    let lease = try start()
    #expect(throws: (any Error).self) { try start() }
    elapsed = 9.1
    #expect((broker.remaining) == 1)
    let renewed = try broker.renew(id: lease.lease_id, seconds: 30)
    #expect(abs(renewed.expires_at.timeIntervalSince1970 - 39.1) < 1e-5)
    elapsed = 11
    broker.tick()
    #expect((broker.lease) == renewed)
    try broker.stop(id: lease.lease_id)
    #expect(broker.lease == nil)
    #expect(throws: (any Error).self) { try broker.stop(id: nil) }
    #expect((reasons) == [.stopped])
  }
  @Test func testReadOnlyStatusAtDeadline() throws {
    try start()
    elapsed = 10
    #expect(!broker.handle(Request(.status)).active)
    #expect(lock.count == 0)
    broker.tick()
    #expect(lock.count == 1)
  }

  @Test func testExpiryCannotBeRenewed() throws {
    let lease = try start()
    elapsed = 10
    #expect(throws: (any Error).self) { try broker.renew(id: lease.lease_id, seconds: 5) }
    broker.tick()
    #expect((reasons) == [.leaseExpired])
    #expect((lock.count) == 1)
    #expect(throws: (any Error).self) { try start() }
  }
  @Test func testBadRenewAndWrongStopDoNotAffectLease() throws {
    let lease = try start()
    #expect(throws: (any Error).self) { try broker.renew(id: UUID(), seconds: 1) }
    #expect(throws: (any Error).self) { try broker.renew(id: lease.lease_id, seconds: -1) }
    #expect(throws: (any Error).self) { try broker.stop(id: UUID()) }
    #expect((broker.lease) == lease)
  }
  @Test func testMonitorLossLocksOnce() throws {
    let input = MockInput()
    let monitor = TakeoverMonitor(input)
    try start()
    try monitor.arm(preview: false) { self.broker.end($0) }
    input.handler?(Input(.key, pid: 42))
    #expect((lock.count) == 0)
    input.handler?(nil)
    input.handler?(Input(.key, pid: 0))
    #expect((reasons) == [.monitorLost])
  }
  @Test func testWatchdogDisarmAndLoss() {
    let policy = WatchdogPolicy(locker: lock)
    #expect(policy.finish(message: WatchdogPolicy.disarm))
    #expect(lock.count == 0)
    #expect(policy.finish(message: nil))
    #expect(lock.count == 1)
    #expect(policy.finish(message: Data([255])))
    #expect(lock.count == 2)
  }
  @Test func testTakeoverLocksAndEndsLease() throws {
    let input = MockInput()
    let monitor = TakeoverMonitor(input)
    try start()
    try monitor.arm(preview: false) { self.broker.end($0) }
    input.handler?(Input(.movement(2, 0), pid: 0))
    #expect(lock.count == 0)
    input.handler?(Input(.scroll, pid: 0))
    #expect(reasons == [.takeover])
    #expect(broker.lease == nil)
  }
  @Test func testEndPolicy() throws {
    for reason in [EndReason.completed, .sessionChanged, .guardianLost, .takeover, .interrupted] {
      let mock = MockLock()
      let engine = BrokerEngine(now: { 0 }) { _ in mock.lock() }
      _ = try engine.start(seconds: 5, reason: "", curtainConfirmed: true, session: .unlocked)
      engine.end(reason)
      engine.end(.interrupted)
      #expect((mock.count) == ([.completed, .sessionChanged].contains(reason) ? 0 : 1))
    }
  }
  @Test func testSocketRoundTrip() throws {
    let dir = "/tmp/ac-test-" + UUID().uuidString
    defer { try? FileManager.default.removeItem(atPath: dir) }
    let path = dir + "/control.sock"
    let lease = try start()
    let client = BrokerClient(path: path)
    let server = try BrokerServer(path: path, handler: broker.handle)
    try withExtendedLifetime(server) {
      #expect(throws: (any Error).self) { try BrokerServer(path: path, handler: broker.handle) }
      #expect((try client.call(Request(.status)).lease) == lease)
      #expect(throws: (any Error).self) { try client.call(Request(.renew, id: UUID(), ttl: 22)) }
      let new = try client.call(Request(.renew, id: lease.lease_id, ttl: 22))
      #expect((new.lease?.expires_at) == Date(timeIntervalSince1970: 22))
      #expect(try client.call(Request(.stop)).active == false)
      #expect(try client.call(Request(.status)).active == false)
      #expect(throws: (any Error).self) { try client.call(Request(.stop)) }
      #expect((lock.count) == 1)
    }
  }
  @Test func testSocketLimitsAndUnknownOperations() {
    for path in [
      "relative", "/tmp/" + String(repeating: "x", count: 95),
      "/" + String(repeating: "é", count: 50),
    ] {
      #expect { try BrokerClient(path: path).call(Request(.status)) } throws: {
        ($0 as? CurtainError)?.code == "socket_path"
      }
    }
    #expect(throws: (any Error).self) { try decode(Request.self, Data("VERIFY_UNLOCK\n".utf8)) }
    #expect(throws: (any Error).self) {
      try decode(Request.self, Data("{\"action\":\"unlock\"}".utf8))
    }
  }
}
