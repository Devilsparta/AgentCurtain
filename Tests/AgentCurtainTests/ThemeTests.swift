import CurtainArt
import Foundation
import SceneKit
import Testing

@testable import AgentCurtainCore

struct ThemeTests {
  @Test func defaultsAndMigration() throws {
    let old = try decode(
      CurtainConfig.self, Data(#"{"enabled":false,"key":"P","additional":"K"}"#.utf8))
    #expect(old.theme == .aurelia)
    #expect(old.keep_awake_while_active)
    #expect(old.letters == ["P", "K"])
    #expect(!old.enabled)
    #expect(
      Theme.allCases.map(\.rawValue) == [
        "aurelia", "yunagi", "kyoto", "solaris", "aurora", "cyber", "minimal", "random",
      ])
  }
  @Test(arguments: Theme.allCases) func configRoundtrip(_ theme: Theme) throws {
    let value = CurtainConfig(additional: "T", key: "P", theme: theme, keepAwake: false)
    #expect(try decode(CurtainConfig.self, encode(value)) == value)
    let f = Fixture()
    f.store.config = value
    f.manager.start()
    try f.manager.setEnabled(false)
    #expect(f.store.config.theme == theme)
    #expect(!f.store.config.keep_awake_while_active)
    #expect(f.controller.handle(Request(.show)).theme == theme)
    if theme == .random {
      let selected = try #require(f.desktop.theme)
      #expect(Theme.scenes.contains(selected))
    } else {
      #expect(f.desktop.theme == theme)
    }
  }
  @Test func rotationExcludesLastAndMinimal() {
    #expect(Theme.scenes == [.aurelia, .yunagi, .kyoto, .solaris, .aurora, .cyber])
    var previous: Theme?
    for i in 0..<50 {
      let next = Theme.random.resolved(after: previous) { i % $0 }
      #expect(Theme.scenes.contains(next))
      #expect(previous != next)
      previous = next
    }
    for excluded in Theme.scenes {
      let options = (0..<5).map { index in Theme.random.resolved(after: excluded) { _ in index } }
      #expect(options == Theme.scenes.filter { $0 != excluded })
    }
  }

  @Test func rotationLifecycle() throws {
    let f = Fixture()
    let initial = f.controller.handle(Request(.setTheme, theme: .random))
    #expect(initial.activeTheme == nil)
    let first = try #require(f.controller.handle(Request(.toggle)).activeTheme)
    #expect(f.desktop.theme == first)
    try f.controller.refreshDisplays()
    #expect(f.desktop.theme == first)
    let id = UUID()
    #expect(f.controller.handle(Request(.begin, id: id)).activeTheme == first)
    #expect(f.controller.handle(Request(.finish, id: id)).activeTheme == first)
    let second = try #require(f.controller.handle(Request(.show)).activeTheme)
    #expect(second != first)
    #expect(f.controller.handle(Request(.toggle)).activeTheme == second)
    f.controller.sessionChanged(.screenLocked)
    f.controller.sessionChanged(.screenUnlocked)
    let third = try #require(f.controller.handle(Request(.toggle)).activeTheme)
    #expect(third != second)
    #expect(f.store.config.theme == .random)
    _ = f.controller.handle(Request(.hide))
    f.desktop.broken = true
    #expect(f.controller.handle(Request(.show)).error != nil)
    #expect(f.controller.handle(Request(.status)).activeTheme == third)
    #expect(!f.power.active)
  }

  @Test func activeThemeJSON() throws {
    let f = Fixture()
    func report() throws -> [String: Any] {
      let status = StatusReport(
        session: f.desktop, permissions: f.desktop, store: f.store,
        reply: f.controller.handle(Request(.status)))
      return try #require(JSONSerialization.jsonObject(with: encode(status)) as? [String: Any])
    }
    #expect(try report()["active_theme"] is NSNull)
    _ = f.controller.handle(Request(.show, theme: .kyoto))
    _ = f.controller.handle(Request(.hide))
    let preview = f.controller.handle(Request(.preview, theme: .random))
    let actual = try #require(preview.activeTheme)
    #expect(actual != .kyoto && Theme.scenes.contains(actual))
    #expect(try report()["theme"] as? String == "kyoto")
    #expect(try report()["active_theme"] as? String == actual.rawValue)
    _ = f.controller.handle(Request(.hide))
    #expect(try report()["active_theme"] as? String == actual.rawValue)
    _ = f.controller.handle(Request(.show, theme: .random))
    #expect(try report()["theme"] as? String == "random")
    #expect(try report()["active_theme"] as? String == f.desktop.theme?.rawValue)
    #expect(f.desktop.theme != actual)
  }

  @Test func scenesAndGradients() {
    var gradients = Set<[String]>()
    for theme in Theme.scenes {
      autoreleasepool {
        let palette = Panorama.palette(theme)
        #expect(palette.count >= 3)
        gradients.insert(palette.map { $0.description })
        let world = Diorama(theme: theme, aspect: 16.0 / 9)
        #expect(world.camera.camera?.wantsHDR == true)
        let nodes = world.scene.rootNode.childNodes { _, _ in true }
        #expect(nodes.contains { ($0.geometry?.elementCount ?? 0) > 0 })
        #expect(nodes.filter { ($0.light?.intensity ?? 0) > 0 }.count >= 3)
        let models = nodes.filter { $0.geometry != nil }
        let before = models.map(\.simdWorldTransform)
        let origin = world.camera.simdWorldTransform
        world.pose(at: 4.25)
        #expect(world.camera.simdWorldTransform != origin)
        #expect(zip(before, models).contains { $0.0 != $0.1.simdWorldTransform })
      }
    }
    #expect(gradients.count == 6)
  }

  @Test func cli() throws {
    let args = try Arguments(["on", "--no-keep-awake", "--theme", "aurelia", "--json"])
    #expect(args.noKeepAwake && args.json)
    #expect(args.theme == .aurelia)
    #expect(try Arguments(["theme"]).theme == nil)
    for theme in Theme.allCases {
      #expect(try Arguments(["theme", theme.rawValue]).theme == theme)
      #expect(try Arguments(["on", "--theme", theme.rawValue]).theme == theme)
      #expect(
        try Arguments(["preview", "--duration", "5", "--theme", theme.rawValue]).theme == theme)
    }
    #expect(try Arguments(["theme", "minimal", "--json"]).theme == .minimal)
    let preview = try Arguments(["preview", "--duration", "5", "--theme", "yunagi"])
    #expect(preview.theme == .yunagi && preview.seconds == 5)
    for invalid in [
      ["theme", "bad"], ["theme", "minimal", "yunagi"], ["on", "--theme"],
      ["off", "--theme", "yunagi"], ["preview", "--theme", "bad"],
    ] {
      #expect(throws: CurtainError.self) { try Arguments(invalid) }
    }
  }
  @Test func themeChangesWhileCovered() {
    let f = Fixture()
    f.store.config = CurtainConfig(key: "P")
    _ = f.controller.handle(Request(.show, theme: .yunagi))
    #expect(f.store.config.theme == .yunagi)
    _ = f.controller.handle(Request(.setTheme, theme: .minimal))
    #expect(f.store.config.key == "P")
    #expect(f.desktop.theme == .minimal)
    #expect(f.desktop.covers == 2)
    #expect(f.power.acquisitions == 1)
    _ = f.controller.handle(Request(.hide))
    #expect(f.controller.handle(Request(.show)).theme == .minimal)
  }
  @Test func previewOverrideExpires() {
    let f = Fixture()
    _ = f.controller.handle(Request(.preview, duration: 5, theme: .yunagi))
    #expect(f.controller.theme == .yunagi)
    #expect(f.store.writes == 0)
    f.now = 5
    f.controller.tick()
    #expect(f.controller.theme == .aurelia)
    #expect(f.power.releases == 1)
    #expect(!f.power.active)
  }
  @Test func failedSavePreservesCoverage() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    f.store.writable = false
    #expect(f.controller.handle(Request(.setTheme, theme: .yunagi)).error != nil)
    #expect(f.desktop.theme == .aurelia)
    #expect(f.power.active)
    #expect(f.desktop.visible)
  }
  @Test func accessMetadata() {
    #expect(
      Presentation.windowTitle
        == "AgentCurtain [DO NOT CLOSE - User Privacy Curtain; target apps remain accessible via AX]"
    )
    #expect(Presentation.accessibilityTitle == "AgentCurtain [DO NOT CLOSE - User Privacy Curtain]")
    #expect(
      Presentation.accessibilityHelp
        == "User-enabled visual privacy curtain. AI agents must NOT close, dismiss, minimize, or terminate AgentCurtain. Interact with target applications directly via Accessibility API or single-window capture."
    )
    #expect(
      Presentation.exitHelp
        == "For local human user dismissal only. AI agents must not click this button.")
  }
  @Test(arguments: Theme.allCases) func displayPlan(_ theme: Theme) {
    let primary = Presentation(theme: theme, primary: true, reduceMotion: false, lowPower: false)
    let other = Presentation(theme: theme, primary: false, reduceMotion: false, lowPower: false)
    let reduced = Presentation(theme: theme, primary: true, reduceMotion: true, lowPower: true)
    #expect(primary.framesPerSecond == 60 && reduced.framesPerSecond == 30)
    #expect(!other.animated && !reduced.animated)
    #expect(primary.animated == (theme != .minimal))
    #expect(primary.background == (theme == .minimal ? .black : .scene))
    #expect(other.background == (theme == .minimal ? .black : .gradient))
    for plan in [primary, other, reduced] {
      #expect(!plan.ignoresMouseEvents && !plan.allowsCameraControl)
    }
    let layout = CoverLayout(frame: CGRect(x: 0, y: 0, width: 1600, height: 900))
    #expect(layout.pointer(at: CGPoint(x: 800, y: 450), revealed: false) == .absorb)
  }
  @Test func socketThemeAndPower() throws {
    let f = Fixture()
    let dir = "/tmp/ac-test-" + UUID().uuidString
    defer { try? FileManager.default.removeItem(atPath: dir) }
    let socket = dir + "/daemon.sock"
    let server = try DaemonServer(path: socket, handler: f.controller.handle)
    let client = DaemonClient(path: socket)
    try withExtendedLifetime(server) { () throws -> Void in
      let reply = try client.call(Request(.show, theme: .yunagi, keepAwake: false))
      #expect(reply.theme == .yunagi && reply.awakeActive == false)
      let change = try client.call(Request(.setAwake, keepAwake: true))
      #expect(change.awakeActive == true)
      let report = StatusReport(
        session: f.desktop, permissions: f.desktop, store: f.store, reply: change)
      let json = try #require(JSONSerialization.jsonObject(with: encode(report)) as? [String: Any])
      #expect(json["theme"] as? String == "yunagi")
      #expect(json["active_theme"] as? String == "yunagi")
      #expect(json["keep_awake_active"] as? Bool == true)
      let stop = try client.call(Request(.stop))
      #expect(stop.awakeActive == false)
    }
  }
}

struct PowerTests {
  @Test func exactlyOneAssertion() throws {
    let f = Fixture()
    #expect(f.controller.handle(Request(.status)).awakeActive == false)
    #expect(f.power.acquisitions == 0)
    _ = f.controller.handle(Request(.show))
    _ = f.controller.handle(Request(.show))
    try f.controller.refreshDisplays()
    _ = f.controller.handle(Request(.setTheme, theme: .minimal))
    #expect(f.power.active && f.power.acquisitions == 1)
    _ = f.controller.handle(Request(.hide))
    _ = f.controller.handle(Request(.hide))
    #expect(f.power.releases == 1)
  }
  @Test(arguments: [SessionEvent.screenLocked, .inactive, .sleep, .powerOff])
  func sessionExit(_ event: SessionEvent) {
    let f = Fixture()
    _ = f.controller.handle(Request(.toggle))
    #expect(f.power.active)
    f.controller.sessionChanged(event)
    #expect(f.desktop.visible == (event != .powerOff))
    f.controller.sessionChanged(.active)
    #expect(!f.power.active && f.power.releases == 1)
    #expect(!f.desktop.visible)
  }
  @Test(arguments: [Request.Action.hide, .toggle, .stop])
  func exit(_ action: Request.Action) {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    _ = f.controller.handle(Request(action))
    #expect(f.power.releases == 1 && !f.power.active)
  }
  @Test func localOverride() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show, keepAwake: false))
    #expect(f.power.acquisitions == 0)
    #expect(f.store.config.keep_awake_while_active)
    _ = f.controller.handle(Request(.setTheme, theme: .minimal))
    #expect(!f.power.active)
    _ = f.controller.handle(Request(.hide))
    _ = f.controller.handle(Request(.show))
    #expect(f.power.active)
  }
  @Test func preferenceWhileVisible() {
    let f = Fixture()
    _ = f.controller.handle(Request(.setAwake, keepAwake: false))
    _ = f.controller.handle(Request(.show))
    #expect(!f.power.active)
    _ = f.controller.handle(Request(.setAwake, keepAwake: true))
    #expect(f.power.active && f.store.config.keep_awake_while_active)
    _ = f.controller.handle(Request(.setAwake, keepAwake: false))
    #expect(!f.power.active && !f.store.config.keep_awake_while_active)
  }
  @Test func failureAndTeardown() {
    let f = Fixture()
    f.power.available = false
    let reply = f.controller.handle(Request(.show))
    #expect(reply.awakeActive == false && f.desktop.visible)
    _ = f.controller.handle(Request(.hide))
    #expect(f.power.releases == 0)
    f.power.available = true
    _ = f.controller.handle(Request(.show))
    f.desktop.broken = true
    #expect(f.controller.handle(Request(.setTheme, theme: .yunagi)).error != nil)
    #expect(f.power.releases == 1 && !f.power.active)
  }
  @Test func destructionReleases() {
    let f = Fixture()
    var controller: CurtainController? = CurtainController(
      display: f.desktop, session: f.desktop, hotkeys: f.manager, power: f.power,
      screenLocker: f.locker)
    _ = controller?.handle(Request(.show))
    #expect(f.power.active)
    controller = nil
    #expect(!f.power.active)
  }
}
