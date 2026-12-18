import Foundation

public struct Lease: Codable, Equatable {
  public let lease_id: UUID
  public let expires_at: Date
  public let reason: String
}
public enum EndReason: String {
  case completed, stopped, leaseExpired, takeover, interrupted, monitorLost, sessionChanged,
    guardianLost
}

// All state transitions run on the Guardian's main queue. Wall time is for display only.
public final class BrokerEngine {
  private let clock: () -> TimeInterval
  private let wall: () -> Date
  private let onRequireRelock: (EndReason) -> Void
  private var deadline: TimeInterval = 0
  public private(set) var lease: Lease?
  public private(set) var ended: EndReason?
  public init(
    now: @escaping () -> TimeInterval, wall: @escaping () -> Date = Date.init,
    onRequireRelock: @escaping (EndReason) -> Void
  ) {
    clock = now
    self.wall = wall
    self.onRequireRelock = onRequireRelock
  }
  public var remaining: Int { max(0, Int(ceil(deadline - clock()))) }
  public func start(seconds: Int, reason: String, curtainConfirmed: Bool, session: Session) throws
    -> Lease
  {
    guard session == .unlocked, curtainConfirmed, lease == nil, ended == nil else {
      throw CurtainError("unavailable", "An idle, covered, unlocked desktop is required.")
    }
    return try update(id: UUID(), reason: reason, seconds: seconds)
  }
  private func update(id: UUID, reason: String, seconds: Int) throws -> Lease {
    guard (1...3600).contains(seconds) else {
      throw CurtainError("invalid_ttl", "Expected 1 to 3600 seconds.")
    }
    deadline = clock() + Double(seconds)
    let value = Lease(
      lease_id: id, expires_at: wall().addingTimeInterval(Double(seconds)), reason: reason)
    lease = value
    return value
  }
  public func tick() {
    if lease != nil && clock() >= deadline { end(.leaseExpired) }
  }
  @discardableResult public func renew(id: UUID, seconds: Int) throws -> Lease {
    tick()
    guard let active = lease, active.lease_id == id else { throw Self.missing }
    return try update(id: id, reason: active.reason, seconds: seconds)
  }
  public func stop(id: UUID?) throws {
    tick()
    guard let active = lease, id == nil || active.lease_id == id else { throw Self.missing }
    end(.stopped)
  }
  public func end(_ reason: EndReason) {
    guard lease != nil else { return }
    lease = nil
    ended = reason
    if reason != .completed && reason != .sessionChanged { onRequireRelock(reason) }
  }
  public static let missing = CurtainError(
    "no_lease", "No matching active lease.", "Run agent-curtain lease status.")
}

public final class TakeoverMonitor {
  private let source: InputMonitoring
  private var filter = PhysicalTakeoverFilter()
  public init(_ source: InputMonitoring) { self.source = source }
  public func arm(preview: Bool, interrupt: @escaping (EndReason) -> Void) throws {
    try source.start { [weak self] input in
      guard let self else { return }
      guard let input else {
        interrupt(.monitorLost)
        return
      }
      if preview || self.filter.classify(input) == .humanTakeover { interrupt(.takeover) }
    }
  }
  public func stop() { source.stop() }
  deinit { stop() }
}
