import Foundation
import Testing

@testable import AgentCurtainCore

struct HotkeyTests {
  @Test func defaultAndCustom() {
    let f = Fixture()
    f.manager.start()
    #expect(f.keys.active == ["L"])
    #expect(!f.manager.status.hotkey_hijacked)
    f.store.config = ShortcutConfig(additional: "p")
    f.manager.start()
    #expect(f.keys.active == ["L", "P"])
    #expect(f.manager.status.configured == ["⌃⌥⌘L", "⌃⌥⌘P"])
    #expect(f.store.writes == 0)
  }
  @Test func togglePreservesAdditional() {
    let f = Fixture()
    f.store.config = ShortcutConfig(additional: "K")
    f.manager.start()
    #expect(f.controller.handle(Request(.restoreHotkey)).shortcuts?.registered == false)
    #expect(f.keys.active.isEmpty)
    #expect(f.store.config.additional == "K")
    #expect(f.controller.handle(Request(.enableHotkey)).shortcuts?.registered == true)
    #expect(f.keys.active == ["L", "K"])
    #expect(f.store.writes == 2)
  }
  @Test func reservedLettersAndInvalidValues() {
    for value in ["q", "Q", "l", "LL", "é", "", "7", "⌘"] {
      #expect(throws: CurtainError.self) { try ShortcutConfig(additional: value).validated() }
    }
  }
  @Test func conflictIsAtomic() {
    let f = Fixture()
    f.store.config = ShortcutConfig(additional: "P")
    f.keys.conflict = "P"
    f.manager.start()
    #expect(f.keys.active.isEmpty)
    #expect(f.manager.status.issue != nil)
    #expect(f.store.writes == 0)
  }
  @Test func saveFailureRollsBack() {
    let f = Fixture()
    f.manager.start()
    f.store.writable = false
    #expect(throws: CurtainError.self) { try f.manager.setEnabled(false) }
    #expect(f.keys.active == ["L"])
    #expect(f.manager.status.registered)
  }
  @Test func disabledDoesNotRegister() {
    let f = Fixture()
    f.store.config = ShortcutConfig(enabled: false)
    f.manager.start()
    #expect(f.keys.active.isEmpty)
    #expect(!f.manager.status.enabled)
  }
}

struct CommandTests {
  @Test func commandSurface() throws {
    for cmd in ["daemon", "start", "stop", "show", "hide", "lock", "status", "doctor", "preview"] {
      let args = try Arguments([cmd, "--json"])
      #expect(args.command == cmd)
      #expect(args.json)
    }
    for cmd in ["status", "enable", "restore"] {
      #expect(try Arguments(["hotkey", cmd]).command == "hotkey " + cmd)
    }
    #expect(try Arguments(["preview"]).seconds == 4)
    #expect(try Arguments(["preview", "--duration", "6"]).seconds == 6)
  }
  @Test func malformedCommands() {
    for argv in [
      ["exec"], ["hotkey"], ["status", "--"], ["preview", "--duration", "0"],
      ["preview", "--duration", "-1"], ["preview", "--duration", "61"], ["show", "--reason", "\n"],
      ["exec", "--reason", "reason", "--", "tool"], ["lock", "--reason", "--json"],
      ["hotkey", "restore", "--duration", "1"],
      ["exec", "--lock-after", "--lock-after", "--", "tool"],
    ] {
      #expect(throws: CurtainError.self) { try Arguments(argv) }
    }
  }
  @Test func passthroughBoundary() throws {
    let tail = ["agent-desktop", "--json", "--lock-after", "--", "a b"]
    let args = try Arguments(["exec", "--"] + tail)
    #expect(!args.json)
    let runner = MockCommand()
    let result = try execute(args, detector: MockDesktop(), runner: runner) { _ in
      Issue.record("Unexpected curtain")
    }
    #expect(runner.received == tail)
    #expect(result.exit_code == 37)
    #expect(result.curtain_visible == nil)
  }
  @Test func postCommandCurtain() throws {
    let args = try Arguments(["exec", "--lock-after", "--reason", "Plan", "--", "tool"])
    let runner = MockCommand()
    var shown = false
    let result = try execute(args, detector: MockDesktop(), runner: runner) { reason in
      #expect(runner.ran)
      #expect(reason == "Plan")
      shown = true
    }
    #expect(shown)
    #expect(result.exit_code == 37)
    #expect(!result.curtain_locked)
  }
  @Test func blockedSession() throws {
    let args = try Arguments(["exec", "--", "tool"])
    let runner = MockCommand()
    let desk = MockDesktop()
    desk.state = .screenLocked
    #expect(throws: CurtainError.self) {
      try execute(args, detector: desk, runner: runner) { _ in }
    }
    #expect(!runner.ran)
  }
  @Test func diagnosticsAreReadOnly() {
    let f = Fixture()
    let report = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store, reply: nil)
    #expect(!report.daemon_running)
    #expect(!report.curtain_locked)
    #expect(!report.accessibility_trusted)
    #expect(!Doctor(report, installed: true).next_steps.isEmpty)
    #expect(f.store.writes == 0)
    #expect(f.desktop.covers == 0)
    #expect(f.keys.active.isEmpty)
  }
  @Test func visualAndSystemStateAreDistinct() {
    let f = Fixture()
    let reply = f.controller.handle(Request(.lock))
    let report = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store, reply: reply)
    #expect(report.curtain_visible)
    #expect(!report.curtain_locked)
    #expect(!report.os_screen_locked)
    #expect(!report.hotkey_hijacked)
    #expect(report.daemon_running)
  }
  @Test func jsonEnvelopes() throws {
    let good = try encode(Envelope("status", data: ["active": false]))
    let bad = try encode(Envelope<String>("status", error: unavailable))
    for (bytes, ok) in [(good, true), (bad, false)] {
      let obj = try #require(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
      #expect(obj["ok"] as? Bool == ok)
      #expect(obj["version"] as? String == "0.1.0")
      #expect(obj["command"] as? String == "status")
      #expect((obj["error"] == nil) == ok)
      #expect((obj["data"] != nil) == ok)
    }
  }
}
