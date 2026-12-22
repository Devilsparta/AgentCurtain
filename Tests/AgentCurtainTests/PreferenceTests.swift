import Foundation
import Testing

@testable import AgentCurtainCore
@testable import CurtainArt

struct PreferenceTests {
  @Test func migrateAndRoundTrip() throws {
    let legacy = try decode(
      CurtainConfig.self,
      Data(#"{"theme":"random","key":"P","keep_awake_while_active":false}"#.utf8))
    #expect(legacy.power_mode == .off && legacy.motion_speed == .normal)
    #expect(legacy.frame_rate == .auto && legacy.low_battery_guard_percent == 20)
    #expect(try decode(CurtainConfig.self, Data("{}".utf8)).power_mode == .curtain)
    var config = legacy
    for change in [
      PreferenceChange.speed(.slow), .fps(.promotion), .power(.twoHours), .guardPercent(30),
    ] {
      config = try change.applying(to: config)
    }
    let copy = try decode(CurtainConfig.self, encode(config.withEnabled(false))).validated()
    #expect(
      copy.keep_awake_while_active && copy.power_mode == .timed && copy.keep_awake_minutes == 120)
    #expect(copy.low_battery_guard_percent == 30 && copy.motion_speed == .slow)
    #expect(copy.frame_rate == .promotion && copy.theme == .random && copy.key == "P")
    #expect(!copy.enabled)
    #expect(throws: CurtainError.self) { try CurtainConfig(keepAwakeMinutes: 5).validated() }
    #expect(throws: CurtainError.self) { try PreferenceChange.guardPercent(-1).applying(to: copy) }
    #expect(throws: CurtainError.self) { try PreferenceChange.guardPercent(101).applying(to: copy) }
  }

  @Test func arguments() throws {
    for speed in MotionSpeed.allCases {
      #expect(try Arguments(["speed", speed.rawValue]).change == .speed(speed))
    }
    for rate in FrameRate.allCases {
      #expect(try Arguments(["fps", rate.rawValue]).change == .fps(rate))
    }
    for preset in PowerPreset.allCases {
      #expect(try Arguments(["power", preset.rawValue]).change == .power(preset))
    }
    for value in [0, 10, 20, 30] {
      let args = try Arguments(["power", "guard", "--json", String(value)])
      #expect(args.command == "power guard" && args.json && args.change == .guardPercent(value))
    }
    for query in [["speed"], ["fps"], ["power"], ["power", "guard"]] {
      #expect(try Arguments(query).change == nil)
    }
    for bad in [
      ["power", "guard", "15"], ["fps", "0"], ["speed", "fast"], ["power", "90m"],
      ["fps", "60", "30"], ["speed", "normal", "--", "test"],
    ] {
      #expect(throws: CurtainError.self) { try Arguments(bad) }
    }
  }

  @Test func playbackMatrix() {
    #expect(MotionSpeed.allCases.map(\.multiplier) == [0, 0.5, 1, 1.5])
    for rate in FrameRate.allCases {
      for speed in MotionSpeed.allCases {
        for low in [false, true] {
          let plan = Presentation(
            theme: .kyoto, primary: true, reduceMotion: false,
            lowPower: low, speed: speed, rate: rate)
          #expect(plan.animated == (speed != .still && rate != .static))
          #expect(plan.speedMultiplier == (rate == .static ? 0 : speed.multiplier))
          #expect(!plan.allowsCameraControl && !plan.ignoresMouseEvents)
          if rate == .auto { #expect(plan.framesPerSecond == (low ? 30 : 60)) }
          if let fps = Int(rate.rawValue) { #expect(plan.framesPerSecond == fps) }
          let reduced = Presentation(
            theme: .cyber, primary: true, reduceMotion: true,
            lowPower: low, speed: speed, rate: rate)
          #expect(!reduced.animated)
        }
      }
    }
  }

  @Test func virtualTimeNeverRescalesHistory() {
    var clock = SceneClock()
    #expect(clock.sample(100) == 0)
    #expect(clock.sample(110) == 10)
    clock.speed = 0.5
    #expect(clock.sample(112) == 11)
    clock.speed = 0
    #expect(clock.sample(2000) == 11)
    clock.speed = 1.5
    #expect(clock.sample(9000) == 11)
    #expect(clock.sample(9002) == 14)
  }

  @Test func liveSocketChangesDoNotRebuildOrDismiss() throws {
    let f = Fixture()
    let folder = "/tmp/ac-test-" + UUID().uuidString
    defer { try? FileManager.default.removeItem(atPath: folder) }
    let path = folder + "/daemon.sock"
    let server = try DaemonServer(path: path, handler: f.controller.handle)
    let client = DaemonClient(path: path)
    try withExtendedLifetime(server) {
      let original = try client.call(Request(.show, theme: .random))
      for change in [
        PreferenceChange.fps(.static), .speed(.brisk), .fps(.promotion), .power(.hour),
        .guardPercent(10),
      ] {
        let reply = try client.call(Request(.configure, change: change))
        #expect(reply.mode == .active && reply.activeTheme == original.activeTheme)
      }
      #expect(f.desktop.speed == .brisk && f.desktop.rate == .promotion)
      #expect(f.desktop.covers == 1 && f.desktop.hideCount == 0)
      #expect(f.store.config.powerPreset == .hour && f.store.config.low_battery_guard_percent == 10)
      f.store.writable = false
      #expect(throws: CurtainError.self) {
        try client.call(Request(.configure, change: .power(.off)))
      }
      #expect(f.power.active && f.desktop.visible)
    }
  }
}

private final class FakeDriver: AssertionDriver {
  var created: [IdleTarget] = []
  var released: [UInt32] = []
  var failedTarget: IdleTarget?
  func create(_ target: IdleTarget) -> UInt32? {
    created.append(target)
    return failedTarget == target ? nil : UInt32(created.count)
  }
  func release(_ id: UInt32) -> Bool {
    released.append(id)
    return true
  }
}

struct PowerPolicyTests {
  @Test func atomicPairAndRollback() {
    let driver = FakeDriver()
    let power = PairedAssertions(driver: driver)
    driver.failedTarget = .system
    power.acquire()
    #expect(!power.active && !power.hasAssertions && driver.released == [1])
    driver.failedTarget = nil
    power.acquire()
    power.acquire()
    #expect(power.active && driver.created == [.display, .system, .display, .system])
    power.release()
    power.release()
    #expect(driver.released.sorted() == [1, 3, 4] && !power.hasAssertions)
  }

  @Test(arguments: [PowerPreset.halfHour, .hour, .twoHours, .fourHours])
  func expiryNeverRemovesWindows(_ preset: PowerPreset) throws {
    let f = Fixture()
    let minutes = try #require(preset.minutes)
    _ = f.controller.handle(Request(.configure, change: .power(preset)))
    f.now = 90
    let start = f.controller.handle(Request(.show))
    #expect(start.remainingMinutes == minutes && f.power.active)
    f.now += Double(minutes * 60 - 1)
    _ = f.controller.handle(Request(.configure, change: .fps(.efficient)))
    _ = f.controller.handle(Request(.show))
    #expect(f.controller.remainingMinutes == 1)
    f.now += 1
    f.controller.tick()
    #expect(!f.power.active && f.controller.awakeReason == .expired)
    #expect(f.controller.remainingMinutes == 0 && f.desktop.visible && f.locker.calls == 0)
    _ = f.controller.handle(Request(.configure, change: .guardPercent(0)))
    _ = f.controller.handle(Request(.setTheme, theme: .solaris))
    #expect(!f.power.active)
    _ = f.controller.handle(Request(.configure, change: .power(preset)))
    #expect(f.power.active && f.controller.remainingMinutes == minutes)
    _ = f.controller.handle(Request(.stop))
    #expect(!f.power.active && f.controller.remainingMinutes == nil)
  }

  @Test func guardTracksSourceWithoutResettingDeadline() throws {
    let f = Fixture()
    f.reading = PowerReading(source: .ac, percent: 5)
    _ = f.controller.handle(Request(.configure, change: .power(.halfHour)))
    _ = f.controller.handle(Request(.show))
    #expect(f.power.active)
    f.reading = PowerReading(source: .battery, percent: 21)
    f.now = 60
    f.controller.tick()
    #expect(f.power.active)
    f.reading = PowerReading(source: .battery, percent: 20)
    f.now = 120
    f.controller.tick()
    #expect(!f.power.active && f.controller.awakeReason == .lowBattery && f.desktop.visible)
    let reply = f.controller.handle(Request(.status))
    let device = DeviceStatus(power: f.reading, maximumFPS: 120, lowPower: true)
    let report = StatusReport(
      session: f.desktop, permissions: f.desktop, store: f.store,
      reply: reply, device: device)
    let doctor = Doctor(report, installed: true)
    #expect(doctor.checks.first { $0.name == "display_power" }?.ok == true)
    let json = try #require(JSONSerialization.jsonObject(with: encode(doctor)) as? [String: Any])
    let status = try #require(json["status"] as? [String: Any])
    #expect(status["display_max_hz"] as? Int == 120)
    #expect(status["low_power_mode"] as? Bool == true)
    #expect(status["power_source"] as? String == "battery")
    #expect(status["battery_percent"] as? Int == 20)
    #expect(status["keep_awake_reason"] as? String == "low_battery")
    #expect(status["keep_awake_remaining_minutes"] as? Int == 28)
    _ = f.controller.handle(Request(.configure, change: .guardPercent(0)))
    #expect(f.power.active)
    _ = f.controller.handle(Request(.configure, change: .guardPercent(30)))
    #expect(!f.power.active)
    f.reading = PowerReading(source: .ac, percent: 10)
    f.now = 180
    f.controller.tick()
    #expect(f.power.active && f.controller.remainingMinutes == 27)
    f.now = 1800
    f.controller.tick()
    #expect(!f.power.active && f.controller.awakeReason == .expired)
  }

  @Test func restrictedMenuWhileActive() {
    let f = Fixture()
    #expect(f.controller.mode.allowsDesktopMenuActions)
    _ = f.controller.handle(Request(.preview))
    #expect(f.controller.mode.allowsDesktopMenuActions)
    _ = f.controller.handle(Request(.show))
    #expect(!f.controller.mode.allowsDesktopMenuActions)
    f.locker.succeeds = false
    f.controller.requestOSLockAndDismiss()
    #expect(!f.controller.mode.allowsDesktopMenuActions && f.desktop.visible)
    f.controller.sessionChanged(.screenLocked)
    #expect(f.desktop.visible && !f.controller.mode.allowsDesktopMenuActions)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(f.controller.mode.allowsDesktopMenuActions)
  }

  @Test func previewAndOverrideDoNotCarryAStaleTimer() {
    let f = Fixture()
    _ = f.controller.handle(Request(.configure, change: .power(.hour)))
    _ = f.controller.handle(Request(.preview))
    f.now += 5
    f.controller.tick()
    #expect(f.controller.remainingMinutes == nil && !f.power.active)
    _ = f.controller.handle(Request(.show, keepAwake: false))
    #expect(f.controller.awakeReason == .disabled && !f.power.active)
    _ = f.controller.handle(Request(.hide))
    _ = f.controller.handle(Request(.show))
    #expect(f.controller.remainingMinutes == 60 && f.power.active)
    _ = f.controller.handle(Request(.configure, change: .power(.off)))
    #expect(!f.power.active && f.desktop.visible && f.controller.remainingMinutes == nil)
    #expect(f.locker.calls == 0)
  }

  @Test func pendingLockCannotBeOverridden() {
    let f = Fixture()
    _ = f.controller.handle(Request(.show))
    _ = f.controller.handle(Request(.configure, change: .power(.hour)))
    f.locker.onRequest = { [unowned f] in
      #expect(!f.power.active && f.desktop.visible)
    }
    f.controller.requestOSLockAndDismiss()
    for change in [
      PreferenceChange.power(.curtain), .speed(.slow), .fps(.promotion), .guardPercent(0),
    ] {
      let reply = f.controller.handle(Request(.configure, change: change))
      #expect(reply.error?.code == "lock_pending")
    }
    f.now = 12
    f.controller.tick()
    #expect(!f.power.active && f.desktop.visible && f.locker.calls == 1)
    f.controller.sessionChanged(.screenLocked)
    #expect(f.desktop.visible && !f.controller.mode.allowsDesktopMenuActions)
    f.controller.sessionChanged(.screenUnlocked)
    #expect(!f.desktop.visible && f.power.releases == 1)
  }
}
