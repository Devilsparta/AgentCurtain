import Foundation
import Testing

@testable import AgentCurtainCore

struct MockSessionDetector: SessionDetecting {
  var state: Session
  init(locked: Bool) { state = locked ? .screenLocked : .unlocked }
  init(_ state: Session) { self.state = state }
  func current() -> Session { state }
}

final class MockLock: ScreenLockController {
  var count = 0
  @discardableResult func lock() -> Bool {
    count += 1
    return true
  }
}

final class MockInput: InputMonitoring {
  var handler: ((Input?) -> Void)?
  func start(_ handler: @escaping (Input?) -> Void) throws { self.handler = handler }
  func stop() { handler = nil }
}

struct MockInventory: InventoryReading, PermissionChecking {
  var present = false
  func inspect() -> [Component] {
    [Component(path: "Guardian", present: present, installed: version)]
  }
  func read() -> Permissions { Permissions(accessibility: true, input: false) }
}

final class CLITests {
  @Test func testLockedAndOffConsoleNeverSpawn() throws {
    let args = try Arguments(["exec", "--", "/usr/bin/true"])
    for state in [Session.screenLocked, .offConsole] {
      let mock = MockSessionDetector(state)
      #expect { try runPassthrough(args, detector: mock, output: .nullDevice) } throws: {
        ($0 as? CurtainError)?.code == state.rawValue
      }
      #expect(throws: (any Error).self) { try ExecutionGate(mock).mode(shield: true) }
    }
  }

  @Test func testSessionClassification() {
    #expect((Session.classify(console: true, loggedIn: true, locked: nil)) == .unlocked)
    #expect((Session.classify(console: true, loggedIn: false, locked: false)) == .offConsole)
    #expect((Session.classify(console: false, loggedIn: true, locked: false)) == .offConsole)
    #expect((Session.classify(console: true, loggedIn: true, locked: true)) == .screenLocked)
  }

  @Test func testTrue() throws {
    let args = try Arguments(["exec", "--", "/usr/bin/true"])
    #expect(
      (try runPassthrough(args, detector: MockSessionDetector(locked: false), output: .nullDevice))
        == 0)
  }

  @Test func testExecutableResolution() throws {
    let child = try makeChild(["echo", "x=y", "--json"])
    #expect(child.arguments == ["x=y", "--json"])
    #expect(throws: CurtainError.self) { try makeChild(["X=example"]) }
    #expect(throws: CurtainError.self) { try makeChild(["/usr/bin"]) }
  }

  @Test func testRawBytesAndExitCode() throws {
    let pipe = Pipe()
    let args = try Arguments(["exec", "--", "/bin/sh", "-c", "printf 'a\\000b\\n'; exit 37"])
    #expect(
      (try runPassthrough(
        args, detector: MockSessionDetector(locked: false), output: pipe.fileHandleForWriting))
        == 37)
    try pipe.fileHandleForWriting.close()
    #expect((try pipe.fileHandleForReading.readToEnd()) == Data([97, 0, 98, 10]))
  }

  @Test func testChildArgumentsStayIntact() throws {
    let tail = ["tool", "--json", "--", "--always-curtain", "arg with spaces"]
    let args = try Arguments(["exec", "--"] + tail)
    #expect(!(args.json))
    #expect(!(args.shield))
    #expect((args.child) == tail)
    #expect(try Arguments(["--json", "exec", "--always-curtain", "--"] + tail).shield)
  }

  @Test func testRejectsInvalidParameters() {
    for args in [
      ["exec"], ["lease", "renew"], ["lease", "start", "--ttl", "0"],
      ["exec", "--ttl", "3601", "--", "echo"], ["status", "--reason", "bad"],
      ["lease", "stop", "--lease-id", "oops"], ["preview-curtain", "--duration", "-1"],
      ["exec", "--reason", "\n", "--", "echo"], ["doctor", "--"], ["bad"],
    ] {
      #expect(throws: (any Error).self) { try Arguments(args) }
    }
  }

  @Test func testDefaultsAndSubcommands() throws {
    #expect((try Arguments(["preview-curtain"]).seconds) == 4)
    #expect((try Arguments(["lease", "start"]).seconds) == 120)
    let id = UUID()
    let a = try Arguments(["lease", "renew", "--json", "--lease-id", id.uuidString, "--ttl", "33"])
    #expect((a.leaseID) == id)
    #expect((a.seconds) == 33)
    #expect(a.json)
    #expect((a.command) == "lease renew")
  }

  @Test func testEnvelope() throws {
    let good = try encode(Envelope("exec", data: ExitReport(mode: "passthrough", code: 7)))
    let bad = try encode(Envelope<String>("exec", error: BrokerEngine.missing))
    for (bytes, ok) in [(good, true), (bad, false)] {
      let obj = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
      #expect((obj["ok"] as? Bool) == ok)
      #expect((obj["version"] as? String) == "0.1.0")
      #expect((obj["command"] as? String) == "exec")
      #expect((obj["error"] == nil) == ok)
      #expect((obj["data"] != nil) == ok)
    }
  }

  @Test func testDiagnosticAndPlanAreReadOnly() {
    let inventory = MockInventory()
    let status = StatusReport(
      session: MockSessionDetector(locked: true), inventory: inventory,
      permissions: inventory, broker: nil)
    #expect(!(status.supports_unlock))
    #expect(!(status.broker_connected))
    #expect((Doctor(status).next_steps.count) == 3)
    let plan = InstallerPlan(inventory)
    #expect(plan.dry_run && plan.system_changes.isEmpty)
    #expect((plan.authentication_policy) == "unchanged")
    #expect(!(plan.guardian_ready))
    #expect(InstallerPlan(MockInventory(present: true)).guardian_ready)
  }
}

final class InputTests {
  @Test func testSynthetic() {
    var filter = PhysicalTakeoverFilter()
    #expect((filter.classify(Input(.key, pid: 0, userData: 0x4143_5552))) == .syntheticIgnored)
    #expect((filter.classify(Input(.movement(100, 0), pid: 2))) == .syntheticIgnored)
    #expect((filter.classify(Input(.movement(1, 0), pid: 0))) == .belowThreshold)
    var strict = PhysicalTakeoverFilter(allowSynthetic: false)
    #expect((strict.classify(Input(.click, pid: 3))) == .humanTakeover)
  }
  @Test func testPhysicalInput() {
    var filter = PhysicalTakeoverFilter()
    for kind in [InputKind.key, .click, .scroll] {
      #expect((filter.classify(Input(kind, pid: 0))) == .humanTakeover)
    }
  }
  @Test func testCumulativeDistance() {
    var filter = PhysicalTakeoverFilter()
    for x in [2.0, -2, 2] {
      #expect((filter.classify(Input(.movement(x, 0), pid: 0))) == .belowThreshold)
    }
    #expect((filter.classify(Input(.movement(0, 0.1), pid: 0))) == .humanTakeover)
  }
  @Test func testPreviewRespondsToTinyMotionWithoutLock() throws {
    let input = MockInput()
    let monitor = TakeoverMonitor(input)
    var events: [EndReason] = []
    try monitor.arm(preview: true) { events.append($0) }
    input.handler?(Input(.movement(0, 1), pid: 0))
    monitor.stop()
    #expect(input.handler == nil)
    #expect((events) == [.takeover])
  }
}
