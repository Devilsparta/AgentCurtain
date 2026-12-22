import Foundation
import Testing

@testable import AgentCurtainCore

struct ControllerTests {
  @Test func hiddenAtLaunch() {
    let f = Fixture()
    #expect(f.controller.handle(Request(.status)).mode == .hidden)
    #expect(f.desktop.covers == 0)
    #expect(f.store.writes == 0)
    #expect(f.keys.active.isEmpty)
  }
  @Test func previewDeadline() {
    let f = Fixture()
    #expect(f.controller.handle(Request(.preview)).mode == .preview)
    #expect(f.desktop.remaining == 4)
    f.now = 3.2
    f.controller.tick()
    #expect(f.desktop.remaining == 1)
    f.now = 4
    f.controller.tick()
    #expect(!f.desktop.visible)
    #expect(f.controller.mode == .hidden)
  }
  @Test func previewCanAlwaysBeDismissed() {
    let f = Fixture()
    _ = f.controller.handle(Request(.preview, duration: 60))
    _ = f.controller.handle(Request(.hide))
    _ = f.controller.handle(Request(.hide))
    #expect(f.controller.mode == .hidden)
    #expect(!f.desktop.visible)
  }
  @Test func previewCannotReplacePrivacy() {
    let f = Fixture()
    _ = f.controller.handle(Request(.lock, reason: "Planning"))
    #expect(f.controller.handle(Request(.preview)).error?.code == "already_visible")
    f.now = 120
    f.controller.tick()
    #expect(f.desktop.visible)
    #expect(f.desktop.text == "Planning")
    _ = f.controller.handle(Request(.hide))
    #expect(f.desktop.text == nil)
  }
  @Test func privacyCancelsCountdown() {
    let f = Fixture()
    _ = f.controller.handle(Request(.preview))
    _ = f.controller.handle(Request(.show))
    f.now = 99
    f.controller.tick()
    #expect(f.controller.mode == .active)
    #expect(f.desktop.remaining == nil)
  }
  @Test func screenChanges() throws {
    let f = Fixture()
    try f.controller.refreshDisplays()
    #expect(f.desktop.covers == 0)
    _ = f.controller.handle(Request(.show))
    try f.controller.refreshDisplays()
    #expect(f.desktop.covers == 2)
    f.desktop.broken = true
    #expect(throws: CurtainError.self) { try f.controller.refreshDisplays() }
    #expect(!f.desktop.visible)
    #expect(f.controller.mode == .hidden)
  }
  @Test func failedCoverageIsReported() {
    let f = Fixture()
    f.desktop.broken = true
    let result = f.controller.handle(Request(.lock))
    #expect(result.error?.code == "display")
    #expect(result.mode == .hidden)
  }
  @Test(arguments: [Session.offConsole, .screenLocked]) func sessionChange(_ state: Session) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.desktop.state = state
    f.controller.tick()
    #expect(f.desktop.visible && !f.power.active)
    #expect(f.controller.handle(Request(.show)).error?.code == state.rawValue)
    #expect(f.desktop.hideCount == 0)
    f.controller.sessionChanged(.active)
    #expect(!f.desktop.visible)
  }
  @Test func validationAtSocketBoundary() {
    let f = Fixture()
    for value in [0, -1, 61] {
      #expect(f.controller.handle(Request(.preview, duration: value)).error != nil)
    }
    for text in ["", "line\nbreak", String(repeating: "a", count: 161)] {
      #expect(f.controller.handle(Request(.show, reason: text)).error != nil)
    }
    #expect(f.desktop.covers == 0)
  }
  @Test func stopReleasesEverything() {
    let f = Fixture()
    f.manager.start()
    _ = f.controller.handle(Request(.show))
    #expect(f.controller.handle(Request(.stop)).mode == .hidden)
    #expect(f.controller.stopping)
    #expect(!f.desktop.visible)
    #expect(f.keys.active.isEmpty)
    #expect(f.store.writes == 0)
  }
  @Test func socketRoundTrip() throws {
    let f = Fixture()
    let path = "/tmp/ac-test-" + UUID().uuidString
    defer { try? FileManager.default.removeItem(atPath: path) }
    let socket = path + "/daemon.sock"
    let server = try DaemonServer(path: socket, handler: f.controller.handle)
    let client = DaemonClient(path: socket)
    try withExtendedLifetime(server) { () throws -> Void in
      #expect(throws: CurtainError.self) {
        try DaemonServer(path: socket, handler: f.controller.handle)
      }
      #expect(try client.call(Request(.status)).mode == .hidden)
      #expect(try client.call(Request(.lock, reason: "Testing")).mode == .active)
      #expect(try client.call(Request(.status)).mode == .active)
      #expect(try client.call(Request(.hide)).mode == .hidden)
      #expect(throws: CurtainError.self) { try client.call(Request(.preview, duration: 300)) }
      #expect(try client.call(Request(.preview)).mode == .preview)
      #expect(try client.call(Request(.stop)).mode == .hidden)
    }
  }
  @Test func socketLimits() {
    for path in [
      "relative", "/tmp/" + String(repeating: "x", count: 95),
      "/" + String(repeating: "é", count: 50),
    ] {
      #expect { try DaemonClient(path: path).call(Request(.status)) } throws: {
        ($0 as? CurtainError)?.code == "socket_path"
      }
    }
  }
}
