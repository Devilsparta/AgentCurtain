import AppKit
import SQLite3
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
    #expect(json.contains("PrivateApp") == (mode == .detailed || mode == .apps))
    #expect(json.contains("PrivateData") == (mode == .detailed))
    let hud = PromptHUD([finding, finding], settings: f.store.config)
    #expect((hud == nil) == (mode == .off))
    #expect((hud?.summary != nil) == (mode == .detailed))
    if mode == .redacted {
      #expect(hud?.title == "2 Blocking Prompts Waiting")
      let expected =
        Locale.preferredLanguages.first?.hasPrefix("zh") == true ? "等待 01:28" : "Wait 01:28"
      #expect(hud?.timer == expected)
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

extension PromptTests {
  @Test func hudAliasesAndLegacyConfiguration() throws {
    let config = try decode(CurtainConfig.self, Data(#"{"prompt_hud_mode":"detailed"}"#.utf8))
    #expect(config.notification_hud_mode == .count && config.notification_hud_position == .topLeft)
    #expect(config.prompt_hud_mode == .detailed && config.prompt_hud_position == .topRight)
    #expect(try Arguments(["notifications", "--json"]).change == nil)
    for (name, mode) in [
      ("count", PromptHUDMode.redacted), ("preview", .detailed), ("apps", .apps),
    ] {
      #expect(try Arguments(["prompt-hud", "mode", name]).change == .hudMode(mode))
    }
    for mode in NotificationHUDMode.allCases {
      #expect(
        try Arguments(["notifications", "mode", mode.rawValue]).change == .notificationMode(mode))
    }
    for (alias, mode) in [("redacted", NotificationHUDMode.count), ("detailed", .preview)] {
      #expect(try Arguments(["notifications", "mode", alias]).change == .notificationMode(mode))
    }
    for pos in PromptHUDPosition.allCases {
      #expect(
        try Arguments(["notifications", "position", pos.rawValue]).change
          == .notificationPosition(pos))
    }
    for flags in [
      ["mode"], ["style", "pill"], ["mode", "invalid"], ["position", "bottom-right"],
    ] {
      #expect(throws: CurtainError.self) { try Arguments(["notifications"] + flags) }
    }
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    for change in [PreferenceChange.notificationMode(.apps), .notificationPosition(.bottomLeft)] {
      let reply = f.controller.handle(Request(.configure, change: change))
      #expect(reply.error == nil)
    }
    let saved = try decode(CurtainConfig.self, encode(f.store.config))
    #expect(saved.notification_hud_mode == .apps && saved.notification_hud_position == .bottomLeft)
    #expect(f.desktop.covers == 1)
  }

  @Test func verificationSecrets() {
    #expect(PromptText.sanitize("验证码 482910，5分钟内有效") == "验证码 [REDACTED]，5分钟内有效")
    for line in [
      "校验码：1234", "动态码 12345678", "Verification Code: 123456",
      "123456 is your OTP", "Passcode 12345", "123456 是您的验证码", "auth code=1234",
      "Security code is 12345678",
    ] {
      #expect(PromptText.sanitize(line).contains("[REDACTED]"))
      #expect(!PromptText.sanitize(line).contains("1234"))
    }
    #expect(PromptText.sanitize("build 12345") == "build 12345")
    #expect(
      SystemNotificationItem(app: "Mail", title: "验证码", summary: "123456").summary == "[REDACTED]")
  }

  @Test func wrappedControlsAndExternalDeduplication() {
    for (label, expected) in [
      ("Run ⌘⏎", "run"), (" Allow (Enter) ", "allow"), ("Reject (Esc)", "reject"),
    ] {
      #expect(BlockingPromptDetector.normalizeButtonLabel(label) == expected)
    }
    for (yes, no, kind) in [
      ("Run ⌘⏎", "Reject (Esc)", "approval_card"),
      ("Allow (Enter)", "Decline", "approval_card"), ("允许执行", "不允许", "approval_card"),
      ("提交", "跳过", "question_card"), ("Submit", "Skip", "question_card"),
    ] {
      var tree = card(yes, no)
      tree.nodes.insert(
        contentsOf: [
          PromptNode(role: "AXGenericElement", parent: 0), PromptNode(role: "AXSection", parent: 1),
          PromptNode(role: "AXLayoutArea", parent: 2), PromptNode(role: "AXSplitGroup", parent: 3),
          PromptNode(role: "AXToolbar", parent: 0),
        ], at: 1)
      tree.nodes[6].parent = 4
      tree.nodes[7].parent = 5
      for mode in PromptHUDMode.allCases {
        var detector = BlockingPromptDetector(baseline: [], ownPID: 999)
        let external = AgentWaitingScanner.Candidate(
          id: "codex:123", app: "ChatGPT", summary: "Private")
        let first = detector.detect(
          windows: [], trees: [tree], now: 0, mode: mode, external: [external])
        #expect(first.map(\.kind) == ["agent_waiting"])
        let result = detector.detect(
          windows: [], trees: [tree], now: 4, mode: mode, external: [external])
        #expect(result.map(\.kind) == [kind])
        #expect((result.first?.app != nil) == (mode == .apps || mode == .detailed))
        #expect((result.first?.summary != nil) == (mode == .detailed))
      }
    }
    var settings = CurtainConfig()
    settings.prompt_hud_mode = .apps
    #expect(PromptHUD([finding], settings: settings)?.title == "PrivateApp · Waiting")
    #expect(PromptHUD([finding, finding], settings: settings)?.title == "PrivateApp (2)")
  }

  private var messages: [SystemNotificationItem] {
    ["WeChat", "Mail", "WeChat"].map {
      SystemNotificationItem(app: $0, title: "PrivateTitle", summary: "验证码 482910")
    }
  }

  @Test(arguments: NotificationHUDMode.allCases)
  func notificationPrivacy(_ mode: NotificationHUDMode) throws {
    let f = Fixture()
    f.store.config.notification_hud_mode = mode
    let config = f.store.config
    var reply = f.controller.handle(Request(.show))
    reply.setNotifications(messages)
    let report = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store, reply: reply)
    #expect(report.notification_hud_mode == mode && report.notification_hud_position == .topLeft)
    #expect(
      report.system_notification_count == 3
        && report.system_notifications == reply.system_notifications)
    for json in [try encode(report), try encode(reply)] {
      let text = String(decoding: json, as: UTF8.self)
      #expect(text.contains("WeChat") == (mode == .apps || mode == .preview))
      #expect(text.contains("PrivateTitle") == (mode == .preview))
      #expect(text.contains("[REDACTED]") == (mode == .preview))
      #expect(!text.contains("482910"))
    }
    let hud = SystemNotificationHUD(messages, settings: config, chinese: false)
    switch mode {
    case .count:
      #expect(hud?.title == "3 System Notifications")
      #expect(SystemNotificationHUD(messages, settings: config, chinese: true)?.title == "3 条系统通知")
    case .apps: #expect(hud?.title == "WeChat (2) · Mail (1)")
    case .preview:
      #expect(hud?.previews.count == 2 && hud?.badge == "+1 more")
      #expect(hud?.previews.first == "WeChat · PrivateTitle — 验证码 [REDACTED]")
    case .off: #expect(hud == nil)
    }
    if mode != .preview { #expect(hud?.previews.isEmpty != false) }
    for var inactive in [
      Reply(mode: .hidden, settings: config),
      Reply(mode: .active, lockExit: .requested, settings: config),
    ] {
      inactive.setNotifications(messages)
      #expect(inactive.system_notifications == [] && inactive.system_notification_count == 0)
    }
    f.desktop.state = .screenLocked
    let locked = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store, reply: reply)
    #expect(locked.system_notifications.isEmpty && locked.system_notification_count == 0)
  }

  @MainActor @Test func disjointHUDViews() throws {
    let promptView = PromptHUDView(frame: .zero)
    let notificationView = SystemNotificationHUDView(frame: .zero)
    var settings = CurtainConfig()
    settings.prompt_hud_mode = .detailed
    settings.notification_hud_mode = .preview
    for style in PromptHUDStyle.allCases {
      settings.prompt_hud_style = style
      for p in PromptHUDPosition.allCases {
        settings.prompt_hud_position = p
        let prompt = try #require(PromptHUD([finding], settings: settings))
        for n in PromptHUDPosition.allCases {
          settings.notification_hud_position = n
          let hud = try #require(SystemNotificationHUD(messages, settings: settings, avoiding: p))
          #expect(hud.position == (p == n ? (n == .topLeft ? .topRight : .topLeft) : n))
          for width in [768.0, 1024.0, 1440.0] {
            let rect = CGRect(x: 0, y: 0, width: width, height: 900)
            promptView.present(prompt, in: rect, topInset: 110)
            notificationView.present(hud, in: rect, topInset: 110, avoiding: promptView.frame)
            #expect(!promptView.isHidden && !notificationView.isHidden)
            #expect(!promptView.frame.intersects(notificationView.frame))
            #expect(!notificationView.frame.intersects(CoverLayout(frame: rect).button))
            #expect(
              notificationView.hitTest(
                NSPoint(x: notificationView.frame.midX, y: notificationView.frame.midY)) == nil)
          }
        }
      }
    }
    notificationView.present(nil, in: .zero)
    #expect(notificationView.isHidden && notificationView.frame == .zero)
  }
}

extension PromptTests {
  @Test func visibleBannerLifecycle() throws {
    let nodes = [
      PromptNode(role: "AXWindow"),
      PromptNode(role: "AXGroup", parent: 0, subrole: "AXNotificationCenterBanner"),
      PromptNode(role: "AXStaticText", parent: 1, label: "Mail"),
      PromptNode(role: "AXStaticText", parent: 1, label: "Title"),
      PromptNode(role: "AXStaticText", parent: 1, label: "OTP 123456"),
      PromptNode(role: "AXStaticText", parent: 1, label: "关闭"),
      PromptNode(role: "AXGroup", parent: 0, subrole: "AXNotificationCenterAlert", label: "WeChat"),
      PromptNode(role: "AXStaticText", parent: 6, label: "Private"),
      PromptNode(role: "AXStaticText", parent: 6, label: "Options"),
    ]
    let cards = NotificationBanners.parse(nodes, knownApps: ["mail", "wechat"])
    #expect(cards.map(\.item.app) == ["Mail", "WeChat"])
    #expect(cards.first?.item.summary == "OTP [REDACTED]" && cards.last?.item.title == "Private")
    let unknown = NotificationBanners.parse(nodes, knownApps: [])
    #expect(unknown.allSatisfy { $0.item.app == nil })
    var fallback = Array(nodes.prefix(6))
    fallback[1].subrole = ""
    #expect(NotificationBanners.parse(fallback, knownApps: ["mail"]) == Array(cards.prefix(1)))
    var session = NotificationSession()
    session.ingest(cards + cards, now: 1, mode: .preview)
    session.ingest(cards, now: 2, mode: .preview)
    #expect(session.items(now: 4).map(\.age_seconds) == [3, 3])
    session.ingest([], now: 5, mode: .preview)
    session.ingest(cards, now: 6, mode: .preview)
    #expect(session.items(now: 7).map(\.age_seconds) == [1, 1, 6, 6])
    session.update(visible: true, mode: .count)
    session.update(visible: true, mode: .preview)
    #expect(
      session.items(now: 8).allSatisfy { $0.app == nil && $0.title == nil && $0.summary == nil })
    for i in 1...51 {
      session.ingest(
        [
          NotificationBanner(
            item: SystemNotificationItem(app: "Mail", title: String(i), summary: nil))
        ], now: Double(i + 10),
        mode: .preview)
    }
    let recent = session.items(now: 62)
    #expect(recent.count == 50 && recent.first?.title == "51" && recent.last?.title == "2")
    #expect(session.total == 55)
    var reply = Reply(mode: .active)
    reply.setNotifications(recent, total: session.total)
    #expect(reply.system_notification_count == 55 && reply.system_notifications?.count == 50)
    session.update(visible: false, mode: .preview)
    #expect(session.total == 0)
    #expect(session.items(now: 65).isEmpty)
    session.ingest(cards, now: 66, mode: .count)
    #expect(session.items(now: 66).count == 2)
  }

  private func write(_ value: String, to file: URL) throws {
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data(value.utf8).write(to: file)
  }

  @Test func claudeWaitingOnlyForLiveProcesses() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: home) }
    let scanner = AgentWaitingScanner(home: home)
    let dir = home.appendingPathComponent(".claude/sessions")
    let waiting = #"{"status":"waiting","sessionId":"valid","pid":\#(getpid())}"#
    try write(waiting, to: dir.appendingPathComponent("a.json"))
    try write(
      waiting.replacingOccurrences(of: "waiting", with: "running"),
      to: dir.appendingPathComponent("b.json"))
    try write(
      #"{"status":"waiting","pid":0,"sessionId":"invalid"}"#,
      to: dir.appendingPathComponent("c.json"))
    try write(
      String(repeating: " ", count: 65537) + waiting, to: dir.appendingPathComponent("big.json"))
    let results = scanner.scan()
    #expect(results.map(\.id) == ["claude:valid"])
    #expect(results.first?.app == "Claude Code" && results.first?.kind == "agent_waiting")
    #expect(scanner.scan(active: { false }).isEmpty)
  }

  @Test func codexPendingCallsAndTailLimits() throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: home) }
    let scanner = AgentWaitingScanner(home: home)
    let date = Date()
    let day = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
    let today = String(format: "%04d/%02d/%02d", day.year!, day.month!, day.day!)
    let file = home.appendingPathComponent(".codex/sessions/\(today)/rollout-live.jsonl")
    let call =
      #"{"type":"response_item","payload":{"type":"function_call","name":"request_user_input","arguments":"{\"questions\":[{\"question\":\"OTP 123456\"}]}","call_id":"q"}}"#
    let output =
      #"{"type":"response_item","payload":{"type":"function_call_output","call_id":"q"}}"#
    let padding = String(repeating: "X", count: 132000)
    try write(padding + "\n" + call, to: file)
    let results = scanner.scan(now: date)
    #expect(results.map(\.id) == ["codex:rollout-live"])
    #expect(results.first?.summary == "OTP [REDACTED]")
    for end in [
      output, padding, #"{"type":"event_msg","payload":{"type":"task_complete"}}"#,
      #"{"type":"event_msg","payload":{"type":"turn_aborted"}}"#,
    ] {
      try write(call + "\n" + end, to: file)
      #expect(scanner.scan(now: date).isEmpty)
    }
    let previous = home.appendingPathComponent(".codex/sessions/2020/01/02/rollout-old.jsonl")
    let custom =
      #"{"type":"response_item","payload":{"type":"custom_tool_call","name":"request_user_input_async","input":{"question":"Which?"},"call_id":"q"}}"#
    try write(custom, to: previous)
    #expect(scanner.scan(now: date).first?.summary == "Which?")
    try FileManager.default.setAttributes(
      [.modificationDate: date.addingTimeInterval(-1801)], ofItemAtPath: previous.path)
    #expect(scanner.scan(now: date).isEmpty)
    try write(
      custom + "\n"
        + output.replacingOccurrences(of: "function_call_output", with: "custom_tool_call_output"),
      to: file)
    #expect(scanner.scan(now: date).isEmpty)
  }

  @Test(arguments: [false, true]) func antigravityTopLevelAndToolIndex(wal: Bool) throws {
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: home) }
    let base = home.appendingPathComponent(".gemini/antigravity")
    let scanner = AgentWaitingScanner(home: home)
    try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
    let file = base.appendingPathComponent("conversation_summaries.db")
    var db: OpaquePointer?
    try #require(sqlite3_open(file.path, &db) == SQLITE_OK)
    defer { sqlite3_close(db) }
    let sql = """
      PRAGMA journal_mode=\(wal ? "WAL" : "DELETE");
      CREATE TABLE conversation_summaries(conversation_id TEXT, parent_conversation_id TEXT,
          nesting_depth INTEGER,killed INTEGER,not_fully_idle INTEGER,status TEXT);
      INSERT INTO conversation_summaries VALUES
        ('a','',0,0,0,'CASCADE_RUN_STATUS_RUNNING'),('child','a',1,0,1,''),
        ('dead','',0,1,1,''),('idle','',0,0,0,'');
      """
    try #require(sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK)
    let start =
      #"{"type":"PLANNER_RESPONSE","tool_calls":[{"name":"check"},{"name":"ask_question","args":{"question":"Continue?"}}]}"#
    let generic = #"\#n{"type":"GENERIC"}"#
    func log(_ id: String) -> URL {
      base.appendingPathComponent("brain/\(id)/.system_generated/logs/transcript.jsonl")
    }
    for id in ["a", "child", "dead", "idle"] { try write(start + generic, to: log(id)) }
    if !wal {
      try #require(sqlite3_exec(db, "BEGIN EXCLUSIVE", nil, nil, nil) == SQLITE_OK)
      #expect(scanner.scan().map(\.id) == ["antigravity:a"])
      try #require(sqlite3_exec(db, "ROLLBACK", nil, nil, nil) == SQLITE_OK)
    }
    let before = try Data(contentsOf: file)
    let results = scanner.scan()
    #expect(results.map(\.id) == ["antigravity:a"])
    #expect(results.first?.summary == "Continue?")
    for terminal in ["GENERIC", "USER_INPUT", "ERROR_MESSAGE", "PLANNER_RESPONSE"] {
      try write(start + generic + "\n" + #"{"type":"\#(terminal)"}"#, to: log("a"))
      #expect(scanner.scan().isEmpty)
    }
    #expect(try Data(contentsOf: file) == before)
  }
}

extension PromptTests {
  @Test func notificationFileAndDefaultsPersistence() throws {
    let suite = "dev.agentcurtain.tests.\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    let home = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
    defer {
      defaults.removePersistentDomain(forName: suite)
      try? FileManager.default.removeItem(at: home)
    }
    let file = home.appendingPathComponent("config.json")
    let store = FileConfig(file: file, defaults: defaults)
    var config = CurtainConfig()
    config.notification_hud_mode = .preview
    config.notification_hud_position = .bottomLeft
    try store.save(config)
    #expect(try FileConfig(file: file, defaults: nil).load() == config)
    #expect(defaults.string(forKey: "notification_hud_mode") == "preview")
    #expect(defaults.string(forKey: "notification_hud_position") == "bottom-left")
    defaults.set("apps", forKey: "notification_hud_mode")
    defaults.set("top-center", forKey: "notification_hud_position")
    let loaded = try store.load()
    #expect(loaded.notification_hud_mode == .apps && loaded.notification_hud_position == .topCenter)
    #expect(loaded.prompt_hud_mode == .redacted && loaded.prompt_hud_position == .topRight)
  }
}

extension PromptTests {
  @MainActor @Test func labeledWaitTimerFitsAndAligns() throws {
    let view = PromptHUDView(frame: .zero)
    let rect = CGRect(x: 0, y: 0, width: 375, height: 768)
    var settings = CurtainConfig()
    var sample = finding
    sample.waiting_seconds = 12
    func labels(_ v: NSView) -> [NSTextField] {
      v.subviews.compactMap { $0 as? NSTextField } + v.subviews.flatMap(labels)
    }
    for style in PromptHUDStyle.allCases {
      settings.prompt_hud_style = style
      for chinese in [true, false] {
        let hud = try #require(PromptHUD([sample], settings: settings, chinese: chinese))
        #expect(hud.timer == (chinese ? "等待 00:12" : "Wait 00:12"))
        view.present(hud, in: rect)
        let fields = labels(view)
        let timer = try #require(fields.first { $0.stringValue == hud.timer })
        let headline = try #require(fields.first { $0.stringValue == hud.title })
        #expect(timer.font?.pointSize == (style == .mono ? 11.5 : 12))
        #expect(timer.frame.width >= timer.intrinsicContentSize.width)
        #expect(timer.frame.minX > headline.frame.maxX)
        let baseline = headline.frame.maxY - headline.firstBaselineOffsetFromTop
        #expect(abs(timer.frame.maxY - timer.firstBaselineOffsetFromTop - baseline) < 1)
      }
    }
  }

  @Test func parsesOnlyDeliveryMetadata() throws {
    let text =
      #"2026-12-28 usernoted[1] Presenting <NotificationRecord app:"com.apple.ScriptEditor2" ident:"opaque" req:"value" uuid:"5E0C9B09" source:"test"> as banner"#
    let parsed = try #require(NotificationDelivery.parse(text))
    #expect(parsed.bundleID == "com.apple.ScriptEditor2" && parsed.uuid == "5e0c9b09")
    let full = "5E0C9B09-2334-4656-B7C6-123456789012"
    #expect(
      NotificationDelivery.parse(text.replacingOccurrences(of: "5E0C9B09", with: full))?.uuid
        == full.lowercased())
    for invalid in [
      "", "Presenting <NotificationRecord",
      text.replacingOccurrences(of: "Presenting", with: "Removing"),
      text.replacingOccurrences(of: "5E0C9B09", with: "<private>"),
      text.replacingOccurrences(of: "com.apple.ScriptEditor2", with: "<private>"),
    ] {
      #expect(NotificationDelivery.parse(invalid) == nil)
    }
  }

  @Test(arguments: NotificationHUDMode.allCases)
  func notificationDeliveryPrivacy(_ mode: NotificationHUDMode) {
    let log = NotificationDelivery(bundleID: "com.apple.mail", uuid: "00112233")
    let item = NotificationBanner(
      item: SystemNotificationItem(app: "Mail", title: "Subject", summary: "OTP 123456"))
    for bannerFirst in [true, false] {
      var session = NotificationSession()
      if bannerFirst { session.ingest([item], now: 0, mode: mode) }
      session.ingest(log, appName: "Mail", now: 1, mode: mode)
      if !bannerFirst {
        #expect(session.items(now: 1).first?.title == nil)
        session.ingest([item], now: 2, mode: mode)
      }
      session.ingest([item], now: 3, mode: mode)
      session.ingest(log, appName: "Mail", now: 18, mode: mode)
      let values = session.items(now: 18)
      #expect(session.total == (mode == .off ? 0 : 1))
      #expect(values.count == session.total)
      #expect(values.first?.app == (mode == .apps || mode == .preview ? "Mail" : nil))
      #expect(values.first?.title == (mode == .preview ? "Subject" : nil))
      #expect(values.first?.summary == (mode == .preview ? "OTP [REDACTED]" : nil))
      if mode != .off { #expect(values.first?.age_seconds == (bannerFirst ? 18 : 17)) }
      session.update(visible: true, mode: .off)
      #expect(session.total == 0 && session.items(now: 20).isEmpty)
      session.ingest(log, appName: "Mail", now: 21, mode: .count)
      #expect(session.total == 1)
      session.update(visible: false, mode: .count)
      session.ingest(log, appName: "Mail", now: 22, mode: .preview)
      #expect(session.total == 1 && session.items(now: 22).first?.title == nil)
    }
  }

  @Test func coalescingIsOneToOneAndTimeLimited() {
    var session = NotificationSession()
    let a = NotificationDelivery(bundleID: "com.apple.mail", uuid: "00000001")
    let b = NotificationDelivery(bundleID: "com.apple.mail", uuid: "00000002")
    session.ingest(a, appName: "Mail", now: 0, mode: .preview)
    session.ingest(b, appName: "Mail", now: 0.3, mode: .preview)
    let mail = NotificationBanner(
      item: SystemNotificationItem(app: "Mail", title: "First", summary: nil))
    let second = NotificationBanner(
      item: SystemNotificationItem(app: "Mail", title: "Second", summary: nil))
    let other = NotificationBanner(
      item: SystemNotificationItem(app: "Messages", title: "Hello", summary: nil))
    session.ingest([mail, second, other], now: 1, mode: .preview)
    #expect(session.total == 3)
    #expect(Set(session.items(now: 2).compactMap(\.title)) == ["First", "Second", "Hello"])
    session.ingest([], now: 2, mode: .preview)
    session.ingest([mail], now: 3, mode: .preview)
    #expect(session.total == 4)
    let c = NotificationDelivery(bundleID: "com.apple.mail", uuid: "00000003")
    session.ingest(c, appName: "Mail", now: 6.1, mode: .preview)
    #expect(session.total == 5)
    session.update(visible: true, mode: .count)
    #expect(
      session.items(now: 7).allSatisfy { $0.app == nil && $0.title == nil && $0.summary == nil })
  }
}

extension PromptTests {
  @Test func notificationIdentifiersBridgeLocalizedNames() throws {
    let nodes = [
      PromptNode(role: "AXWindow"),
      PromptNode(
        role: "AXGroup", parent: 0, subrole: "AXNotificationCenterBanner",
        label: "脚本编辑器 Test, Example", identity: "05F68FB1-1111-2222-3333-444444444444"),
      PromptNode(role: "AXStaticText", parent: 1, label: "Test"),
      PromptNode(role: "AXStaticText", parent: 1, label: "Example"),
    ]
    let cards = NotificationBanners.parse(nodes, knownApps: ["script editor"])
    #expect(cards.first?.item.app == nil)
    let delivery = try #require(
      NotificationDelivery.parse(
        #"Presenting <NotificationRecord app:"com.apple.ScriptEditor2" ident:"<private>" uuid:"05F68FB1">"#
      ))
    for first in [true, false] {
      var session = NotificationSession()
      if first { session.ingest(cards, now: 1, mode: .preview) }
      session.ingest(delivery, appName: "Script Editor", now: 2, mode: .preview)
      session.ingest(cards, now: 3, mode: .preview)
      #expect(session.total == 1)
      let item = try #require(session.items(now: 4).first)
      #expect(item.app == "Script Editor" && item.title == "Test" && item.summary == "Example")
      #expect(
        !String(decoding: try encode(item), as: UTF8.self).lowercased().contains(delivery.uuid))
    }
  }
}
