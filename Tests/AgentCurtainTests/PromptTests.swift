import AppKit
import Testing

@testable import AgentCurtainCore

struct PromptTests {
  let window = PromptWindow(id: 45, pid: 123, owner: "Codex")
  let finding = BlockingPrompt(
    app: "PrivateApp", kind: "approval_card", waiting_seconds: 88, summary: "PrivateData")
  func card(
    _ positive: String = "Allow", _ negative: String = "Deny", text: String = "Run?",
    enabled: Bool = true
  ) -> PromptTree {
    PromptTree(
      window: window,
      nodes: [
        PromptNode(role: "AXGroup", label: text),
        PromptNode(role: "AXButton", parent: 0, enabled: true, label: positive),
        PromptNode(role: "AXButton", parent: 0, enabled: enabled, label: negative),
      ])
  }

  @Test func systemWindowsWithoutAX() {
    var engine = BlockingPromptDetector(baseline: [], ownPID: 999)
    let names = [
      "SecurityAgent", "UserNotificationCenter", "CoreServicesUIAgent",
      "SoftwareUpdateNotificationManager", "Updater", "Example",
    ]
    var windows = names.enumerated().map {
      PromptWindow(id: UInt32($0.offset), pid: 123, owner: $0.element)
    }
    windows[4].bundle = "org.sparkle-project.Sparkle.Updater"
    windows[5].title = "Software Update Available"
    let items = engine.detect(windows: windows, trees: [], now: 0, mode: .detailed)
    #expect(items.count == 6)
    #expect(items.filter { $0.kind == "software_update" }.count == 3)
    #expect(
      items.contains {
        $0.kind == "system_security" && $0.app == "macOS Security"
          && $0.summary == "macOS Security / Admin Authorization Prompt"
      })
    #expect(items.contains { $0.summary == "macOS Permission Prompt" })
    #expect(items.contains { $0.summary == "macOS Gatekeeper Prompt" })
  }

  @Test func filteredWindows() {
    var engine = BlockingPromptDetector(baseline: [1, 6], ownPID: 900)
    var windows = (1...7).map { PromptWindow(id: UInt32($0), pid: 123, owner: "SecurityAgent") }
    windows[1].pid = 900
    windows[2].visible = false
    windows[3].alpha = 0
    windows[4].frame.size = CGSize(width: 119, height: 60)
    windows[5].layer = 8
    windows[6].frame.size = CGSize(width: 140, height: 20)
    let found = engine.detect(windows: windows, trees: [], now: 1, mode: .redacted)
    #expect(found.count == 1)
    #expect(found.first?.app == nil && found.first?.summary == nil)
  }

  @Test func modalVariants() {
    for node in [
      PromptNode(role: "AXSheet"), PromptNode(role: "AXDialog"),
      PromptNode(role: "AXWindow", subrole: "AXDialog"),
      PromptNode(role: "AXWindow", subrole: "AXSystemDialog"),
      PromptNode(role: "AXGroup", modal: true),
    ] {
      var engine = BlockingPromptDetector(baseline: [45], ownPID: 999)
      let tree = PromptTree(window: window, nodes: [PromptNode(role: "AXWindow"), node])
      let initial = engine.detect(
        windows: [], trees: [tree], now: 1, initial: true, mode: .redacted)
      let later = engine.detect(windows: [], trees: [tree], now: 5, mode: .redacted)
      #expect(initial.isEmpty)
      #expect(later.first?.waiting_seconds == 4)
      var fresh = BlockingPromptDetector(baseline: [], ownPID: 999)
      let found = fresh.detect(windows: [], trees: [tree], now: 1, mode: .detailed)
      #expect(found.first?.kind == "app_modal")
    }
  }

  @Test func sheetAddedToExistingWindow() {
    var engine = BlockingPromptDetector(baseline: [45], ownPID: 999)
    let plain = PromptTree(window: window, nodes: [PromptNode(role: "AXWindow")])
    _ = engine.detect(windows: [], trees: [plain], now: 0, initial: true, mode: .redacted)
    let sheet = PromptTree(window: window, nodes: plain.nodes + [PromptNode(role: "AXSheet")])
    let found = engine.detect(windows: [], trees: [sheet], now: 2, mode: .redacted)
    #expect(found.count == 1)
  }

  @Test func pairedApprovalTimingAndTransientCards() {
    for candidate in [card(), card("批准", "跳过"), card("RUN", "Cancel"), card(" Trust ", "Block")] {
      var engine = BlockingPromptDetector(baseline: [45], ownPID: 999)
      for time in [0.0, 2.0, 3.999] {
        let items = engine.detect(windows: [], trees: [candidate], now: time, mode: .redacted)
        #expect(items.isEmpty)
      }
      let stalled = engine.detect(windows: [], trees: [candidate], now: 4, mode: .detailed)
      #expect(stalled.first?.kind == "approval_card")
      let next = engine.detect(
        windows: [], trees: [card(text: "Different")], now: 6, mode: .detailed)
      #expect(next.isEmpty)
      _ = engine.detect(windows: [], trees: [], now: 8, mode: .detailed)
      let reappeared = engine.detect(windows: [], trees: [candidate], now: 12, mode: .detailed)
      #expect(reappeared.isEmpty)
    }
  }

  @Test func requireEnabledButtonsInOneGroup() {
    var other = card()
    other.nodes.append(PromptNode(role: "AXGroup"))
    other.nodes[2].parent = 3
    for item in [card(enabled: false), other, card("Save", "Cancel"), card("Run", "Approve")] {
      var engine = BlockingPromptDetector(baseline: [], ownPID: 999)
      _ = engine.detect(windows: [], trees: [item], now: 0, mode: .detailed)
      let result = engine.detect(windows: [], trees: [item], now: 6, mode: .detailed)
      #expect(result.isEmpty)
    }
  }

  @Test func nestedCardIsCountedOnce() {
    var engine = BlockingPromptDetector(baseline: [], ownPID: 999)
    let wrapped = PromptTree(
      window: window,
      nodes: [
        PromptNode(role: "AXGroup"), PromptNode(role: "AXGroup", parent: 0),
        PromptNode(role: "AXGroup", parent: 1), PromptNode(role: "AXGroup", parent: 1),
        PromptNode(role: "AXButton", parent: 2, enabled: true, label: "Run"),
        PromptNode(role: "AXButton", parent: 3, enabled: true, label: "Cancel"),
      ])
    _ = engine.detect(windows: [], trees: [wrapped], now: 0, mode: .off)
    let items = engine.detect(windows: [], trees: [wrapped], now: 4, mode: .off)
    #expect(items.count == 1 && items.first?.summary == nil)
  }

  @Test func sanitization() {
    let secrets = [
      "sk-1234567890_AB", "ghp_1234567890abcdefgh", "AIza0123456789abcdefghij",
      "Bearer   private", "token=private", "api-key : private", "PASSWORD=private",
      "secret:private", "token: Bearer private",
    ]
    for secret in secrets {
      #expect(PromptText.sanitize(" a\n \t" + secret + "\u{0}   b") == "a [REDACTED] b")
    }
    #expect(PromptText.sanitize(String(repeating: "👩🏽‍💻", count: 160)).count == 140)
    #expect(PromptText.sanitize("a\u{202e}b") == "ab")
  }

  @Test(arguments: PromptHUDMode.allCases)
  func statusPrivacy(_ mode: PromptHUDMode) throws {
    let f = Fixture()
    f.store.config.prompt_hud_mode = mode
    var reply = f.controller.handle(Request(.show))
    reply.prompts = [finding]
    let report = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store, reply: reply)
    let json = String(decoding: try encode(report), as: UTF8.self)
    #expect(report.blocking_prompt_detected && report.blocking_prompt_count == 1)
    #expect(report.blocking_prompt_oldest_seconds == 88)
    #expect(json.contains("PrivateApp") == (mode == .detailed))
    #expect(json.contains("PrivateData") == (mode == .detailed))
    let hud = PromptHUD([finding, finding], settings: f.store.config)
    #expect((hud == nil) == (mode == .off))
    #expect((hud?.summary != nil) == (mode == .detailed))
    if mode == .redacted {
      #expect(hud?.title == "2 Blocking Prompts Waiting")
      #expect(hud?.timer == "01:28")
    }
    if mode == .detailed { #expect(hud?.badge == "+1 more waiting") }
    f.desktop.state = .screenLocked
    let locked = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store, reply: reply)
    #expect(locked.blocking_prompts.isEmpty)
  }

  @MainActor @Test func transparentHUDAllStylesAndPositions() throws {
    let rect = CGRect(x: 0, y: 0, width: 1440, height: 900)
    let view = PromptHUDView(frame: .zero)
    var config = CurtainConfig()
    for style in PromptHUDStyle.allCases {
      for position in PromptHUDPosition.allCases {
        config.prompt_hud_style = style
        config.prompt_hud_position = position
        let model = try #require(PromptHUD([finding], settings: config))
        view.present(model, in: rect)
        #expect(
          !view.isHidden && view.hitTest(NSPoint(x: view.frame.midX, y: view.frame.midY)) == nil)
        #expect(!view.frame.intersects(CoverLayout(frame: rect).button))
        #expect(view.frame.minX >= 28 && view.frame.maxX <= 1412)
        #expect(view.frame.minY == 28 || view.frame.maxY == 872)
      }
    }
    view.present(nil, in: rect)
    #expect(view.isHidden)
  }

  @Test func cliAndSettings() throws {
    let old = try decode(CurtainConfig.self, Data("{}".utf8))
    #expect(old.prompt_hud_mode == .redacted && old.prompt_hud_style == .pill)
    #expect(old.prompt_hud_position == .topRight && old.closed_lid_mode == .off)
    for style in PromptHUDStyle.allCases {
      #expect(try Arguments(["prompt-hud", "style", style.rawValue]).change == .hudStyle(style))
    }
    for (alias, style) in zip(["a", "b", "c"], PromptHUDStyle.allCases) {
      #expect(try Arguments(["prompt-hud", "style", alias]).change == .hudStyle(style))
    }
    for pos in PromptHUDPosition.allCases {
      #expect(try Arguments(["prompt-hud", "position", pos.rawValue]).change == .hudPosition(pos))
    }
    for mode in PromptHUDMode.allCases {
      #expect(try Arguments(["prompt-hud", "mode", mode.rawValue]).change == .hudMode(mode))
    }
    for mode in ClosedLidMode.allCases {
      #expect(try Arguments(["power", "lid", mode.rawValue, "--json"]).change == .lid(mode))
    }
    for action in LidAction.allCases {
      #expect(try Arguments(["power", "lid", action.rawValue]).lidAction == action)
    }
    #expect(try Arguments(["power", "lid", "always"]).change == .lid(.curtain))
    #expect(try Arguments(["power", "lid"]).change == nil)
    #expect(try Arguments(["prompt-hud"]).change == nil)
    for args in [
      ["prompt-hud", "mode"], ["prompt-hud", "style", "d"],
      ["prompt-hud", "position", "bottom-right"],
      ["power", "lid", "30m"], ["power", "lid", "install-helper", "extra"],
    ] {
      #expect(throws: CurtainError.self) { try Arguments(args) }
    }
  }

  @Test func changesRoundTripWithoutRebuilding() throws {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    for change in [
      PreferenceChange.hudMode(.detailed), .hudStyle(.ambient), .hudPosition(.bottomLeft),
      .lid(.twoHours),
    ] {
      let reply = f.controller.handle(Request(.configure, change: change))
      #expect(reply.error == nil)
    }
    let saved = try decode(CurtainConfig.self, encode(f.store.config))
    #expect(saved.prompt_hud_mode == .detailed && saved.prompt_hud_position == .bottomLeft)
    #expect(saved.prompt_hud_style == .ambient && saved.closed_lid_mode == .twoHours)
    #expect(f.desktop.covers == 1)
  }
}
