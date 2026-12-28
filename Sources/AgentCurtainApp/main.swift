import AgentCurtainCore
import AppKit

final class MenuApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private static let fullCurtainPresentationOptions: NSApplication.PresentationOptions = [
    .hideDock, .hideMenuBar, .disableProcessSwitching, .disableForceQuit,
  ]
  private let displays = Displays()
  private let monitor = PromptMonitor()
  private let notificationMonitor = SystemNotificationMonitor()
  private var notifications = [SystemNotificationItem]()
  private let lidClient = LidClient()
  private var prompts = [BlockingPrompt]()
  private var gpuPaused = false
  private var closed = false
  private var authorizing = false
  private let registry = CarbonShortcuts()
  private let screenLocker = SystemScreenLocker()
  private lazy var shortcuts = HotkeyManager(store: FileConfig(), registry: registry)
  private lazy var curtain = CurtainController(
    display: displays, session: LiveSessionDetector(), hotkeys: shortcuts,
    power: PairedAssertions(driver: DisplayPower()),
    screenLocker: screenLocker, readPower: PowerReading.current)
  private lazy var watchdog = MainThreadWatchdog(
    onLock: { [screenLocker] in _ = screenLocker.lockScreen() })
  private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  private var server: DaemonServer?
  private var timer: Timer?
  private var reclaimScheduled = false
  private var chinese: Bool { Locale.preferredLanguages.first?.hasPrefix("zh") == true }
  private func tr(_ en: String, _ zh: String) -> String { chinese ? zh : en }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      server = try DaemonServer(
        handler: { [weak self] request in
          DispatchQueue.main.sync {
            guard let self else { return Reply(error: unavailable) }
            var reply = self.curtain.handle(request)
            self.update()
            reply.prompts = self.prompts
            reply.setNotifications(self.notifications, total: self.notificationMonitor.totalCount)
            reply.lid = self.lidClient.status
            reply.clamshell = self.closed
            reply.gpuPaused = self.gpuPaused
            return reply
          }
        },
        afterReply: { [weak self] in
          DispatchQueue.main.async {
            if let self, self.curtain.stopping { NSApp.terminate(nil) }
          }
        })
    } catch {
      let failure = CurtainError.wrap(error)
      if failure.code != "busy" { alert(failure.message) }
      NSApp.terminate(nil)
      return
    }
    curtain.onGuardChange = { [weak self] state in
      self?.applyGuard(state)
    }
    displays.requestExit = { [weak self] in
      self?.curtain.requestOSLockAndDismiss()
      self?.update()
    }
    displays.onPrimaryResignKey = { [weak self] in
      let frontmost = NSWorkspace.shared.frontmostApplication
      self?.scheduleFocusReclaim(
        activatedBundleID: frontmost?.bundleIdentifier,
        isOwnProcess: frontmost?.processIdentifier == ProcessInfo.processInfo.processIdentifier,
        hasKeyWindow: false)
    }
    registry.toggle = { [weak self] in self?.toggle() }
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(locked(_:)),
      name: Notification.Name(SessionEvent.screenLocked.rawValue), object: nil,
      suspensionBehavior: .deliverImmediately)
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(unlocked(_:)),
      name: Notification.Name(SessionEvent.screenUnlocked.rawValue), object: nil,
      suspensionBehavior: .deliverImmediately)
    let center = NSWorkspace.shared.notificationCenter
    center.addObserver(
      self, selector: #selector(applicationActivated(_:)),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    center.addObserver(
      self, selector: #selector(active(_:)), name: NSWorkspace.sessionDidBecomeActiveNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(woke(_:)), name: NSWorkspace.didWakeNotification, object: nil)
    center.addObserver(
      self, selector: #selector(inactive(_:)), name: NSWorkspace.sessionDidResignActiveNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(sleeping(_:)), name: NSWorkspace.willSleepNotification, object: nil)
    center.addObserver(
      self, selector: #selector(shutdown(_:)), name: NSWorkspace.willPowerOffNotification,
      object: nil)
    center.addObserver(
      self, selector: #selector(refreshAppearance(_:)),
      name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(refreshAppearance(_:)), name: .NSProcessInfoPowerStateDidChange,
      object: nil)
    shortcuts.start()
    let menu = NSMenu()
    menu.delegate = self
    item.menu = menu
    update()
  }

  private func applyGuard(_ state: CurtainGuardState) {
    let options: NSApplication.PresentationOptions =
      state.presentationLock == .fullCurtain ? Self.fullCurtainPresentationOptions : []
    if NSApp.presentationOptions != options {
      NSApp.presentationOptions = options
    }
    if state.watchdogActive {
      watchdog.start()
    } else {
      watchdog.stop()
    }
  }

  private func scheduleFocusReclaim(
    activatedBundleID: String?, isOwnProcess: Bool, hasKeyWindow: Bool = true
  ) {
    let session = LiveSessionDetector().current()
    if session != .unlocked {
      curtain.tick()
      update()
      return
    }
    guard
      FocusGuard.shouldReclaimFocus(
        guardState: curtain.guardState,
        session: session,
        activatedBundleID: activatedBundleID,
        isOwnProcess: isOwnProcess,
        hasKeyWindow: hasKeyWindow)
    else { return }
    guard !reclaimScheduled else { return }
    reclaimScheduled = true
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      self.reclaimScheduled = false
      let currentSession = LiveSessionDetector().current()
      if currentSession != .unlocked {
        self.curtain.tick()
        self.update()
        return
      }
      let frontmost = NSWorkspace.shared.frontmostApplication
      guard
        FocusGuard.shouldReclaimFocus(
          guardState: self.curtain.guardState,
          session: currentSession,
          activatedBundleID: frontmost?.bundleIdentifier,
          isOwnProcess: frontmost?.processIdentifier == ProcessInfo.processInfo.processIdentifier,
          hasKeyWindow: NSApp.keyWindow != nil)
      else { return }
      self.applyGuard(self.curtain.guardState)
      self.displays.focusPrimaryWindow()
    }
  }

  @objc private func applicationActivated(_ note: Notification) {
    let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
    scheduleFocusReclaim(
      activatedBundleID: app?.bundleIdentifier,
      isOwnProcess: app?.processIdentifier == ProcessInfo.processInfo.processIdentifier)
  }

  private func synchronizeSession() {
    let visible = curtain.mode != .hidden
    let settings = curtain.preference
    let suspended = curtain.suspending || (visible && LiveSessionDetector().current() != .unlocked)
    closed = Lid.property("AppleClamshellState") ?? false
    let external =
      visible && closed
      && NSScreen.screens.contains { screen in
        guard
          let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")]
            as? CGDirectDisplayID
        else { return false }
        return CGDisplayIsActive(id) != 0 && CGDisplayIsBuiltin(id) == 0
      }
    gpuPaused = visible && Lid.pause(closed: closed, external: external)
    lidClient.sync(
      mode: suspended ? .off : curtain.lidMode, guardPercent: settings.low_battery_guard_percent)
    prompts = monitor.update(
      visible: visible, suspended: suspended || gpuPaused, mode: settings.prompt_hud_mode)
    notifications = notificationMonitor.update(
      visible: visible, suspended: suspended || gpuPaused, mode: settings.notification_hud_mode)
    let prompt = PromptHUD(prompts, settings: settings)
    displays.updateSurface(
      paused: gpuPaused, hud: prompt,
      notifications: SystemNotificationHUD(
        notifications, settings: settings, avoiding: prompt?.position,
        totalCount: notificationMonitor.totalCount),
      preview: curtain.mode == .preview)
  }

  private func update() {
    synchronizeSession()
    let visible = curtain.mode != .hidden
    let symbol = visible ? "rectangle.inset.filled" : "rectangle.on.rectangle"
    item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "AgentCurtain")
    item.button?.toolTip = "AgentCurtain"
    applyGuard(curtain.guardState)
    scheduleTick()
  }

  private func scheduleTick() {
    guard let delay = curtain.nextTickDelay else {
      timer?.invalidate()
      timer = nil
      return
    }
    // IPC traffic must never postpone a scheduled freeze.
    if let timer, timer.fireDate.timeIntervalSinceNow <= delay { return }
    timer?.invalidate()
    let tick = Timer(fire: Date(timeIntervalSinceNow: delay), interval: 0, repeats: false) {
      [weak self] _ in
      guard let self else { return }
      self.timer = nil
      self.curtain.tick()
      if self.curtain.mode == .hidden {
        self.update()
      } else {
        self.synchronizeSession()
        self.scheduleTick()
      }
    }
    RunLoop.main.add(tick, forMode: .common)
    timer = tick
  }

  func menuNeedsUpdate(_ menu: NSMenu) {
    menu.removeAllItems()
    func add(_ label: String, _ action: Selector) -> NSMenuItem {
      let entry = NSMenuItem(title: label, action: action, keyEquivalent: "")
      entry.target = self
      menu.addItem(entry)
      return entry
    }
    let title: String
    switch curtain.mode {
    case .hidden: title = tr("Show curtain", "显示隐私遮罩")
    case .active: title = tr("Lock Mac", "锁屏并退出幕布")
    case .preview: title = tr("Exit preview", "退出预览")
    }
    let label =
      shortcuts.status.registered
      ? "     " + shortcuts.status.configured.joined(separator: "  ") : ""
    _ = add(title + label, #selector(toggle))
    if curtain.mode.allowsDesktopMenuActions {
      _ = add(tr("Preview for 4 seconds", "预览 4 秒"), #selector(preview))
    }
    menu.addItem(.separator())
    let themes = NSMenu()
    let sub = NSMenuItem(title: tr("Curtain theme", "幕布主题"), action: nil, keyEquivalent: "")
    sub.submenu = themes
    menu.addItem(sub)
    for theme in Theme.allCases {
      let option = NSMenuItem(
        title: theme.title(chinese: chinese), action: #selector(changeTheme(_:)), keyEquivalent: "")
      option.representedObject = theme.rawValue
      option.target = self
      option.state = curtain.theme == theme ? .on : .off
      themes.addItem(option)
    }
    addPreferences(to: menu)
    menu.addItem(.separator())
    let shortcut = add(tr("Enable app shortcuts", "启用应用快捷键"), #selector(changeShortcut))
    shortcut.state = shortcuts.status.registered ? .on : .off
    guard curtain.mode.allowsDesktopMenuActions else { return }
    _ = add(tr("Diagnostics…", "状态诊断…"), #selector(diagnose))
    menu.addItem(.separator())
    _ = add(tr("Quit AgentCurtain", "退出 AgentCurtain"), #selector(quit))
  }

  @objc private func changeTheme(_ sender: NSMenuItem) {
    guard let name = sender.representedObject as? String, let theme = Theme(rawValue: name) else {
      return
    }
    perform(.setTheme, theme: theme)
  }
  private func addPreferences(to menu: NSMenu) {
    let settings = curtain.preference
    let device = DeviceStatus.current()
    func submenu(_ title: String, in parent: NSMenu) -> NSMenu {
      let child = NSMenu()
      let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
      item.submenu = child
      parent.addItem(item)
      return child
    }
    func option(_ child: NSMenu, _ label: String, _ change: PreferenceChange, _ checked: Bool) {
      let entry = NSMenuItem(title: label, action: #selector(configure(_:)), keyEquivalent: "")
      entry.target = self
      entry.representedObject = change
      entry.state = checked ? .on : .off
      child.addItem(entry)
    }
    func info(_ child: NSMenu, _ label: String) {
      child.addItem(NSMenuItem(title: label, action: nil, keyEquivalent: ""))
    }
    let hud = submenu(tr("Prompt Alerts (HUD)", "阻塞弹窗提醒 (HUD)"), in: menu)
    for (mode, title) in [
      (PromptHUDMode.redacted, tr("Redacted Count Only (Default)", "仅显示数量（默认）")),
      (.apps, tr("Apps & Count", "应用与数量")),
      (.detailed, tr("Detailed App & Summary (Read-Only)", "应用与摘要（只读）")),
      (.off, tr("Off", "关闭提醒")),
    ] { option(hud, title, .hudMode(mode), settings.prompt_hud_mode == mode) }
    hud.addItem(.separator())
    for (style, title) in [
      (PromptHUDStyle.pill, tr("Style A · Frosted Pill (Default)", "A · 灵动磨砂胶囊（默认）")),
      (.mono, tr("Style B · Mono Ribbon", "B · 极客仪器光带")),
      (.ambient, tr("Style C · Warm Ambient", "C · 微光氛围玉牌")),
    ] { option(hud, title, .hudStyle(style), settings.prompt_hud_style == style) }
    hud.addItem(.separator())
    for (position, title) in [
      (PromptHUDPosition.topRight, tr("Top Right (Default)", "右上（默认）")),
      (.topCenter, tr("Top Center", "顶部居中")),
      (.topLeft, tr("Top Left", "左上")),
      (.bottomLeft, tr("Bottom Left", "左下")),
    ] { option(hud, title, .hudPosition(position), settings.prompt_hud_position == position) }

    let alerts = submenu(tr("System Notifications (HUD)", "系统通知栏 (HUD)"), in: menu)
    for (mode, title) in [
      (NotificationHUDMode.count, tr("Count Only (Default)", "仅显示数量（默认）")),
      (.apps, tr("Apps & Count", "应用与数量")),
      (.preview, tr("Content Preview (Sanitized)", "内容摘要（脱敏只读）")),
      (.off, tr("Off", "关闭通知栏")),
    ] { option(alerts, title, .notificationMode(mode), settings.notification_hud_mode == mode) }
    alerts.addItem(.separator())
    for (position, title) in [
      (PromptHUDPosition.topLeft, tr("Top Left (Default)", "左上（默认）")),
      (.topCenter, tr("Top Center", "顶部居中")),
      (.topRight, tr("Top Right", "右上")),
      (.bottomLeft, tr("Bottom Left", "左下")),
    ] {
      option(
        alerts, title, .notificationPosition(position),
        settings.notification_hud_position == position)
    }

    let lid = submenu(tr("Closed-Lid Protection", "合盖防休眠"), in: menu)
    for (mode, title) in [
      (ClosedLidMode.off, tr("Off (Allow Lid Sleep · Default)", "关闭（允许合盖休眠，默认）")),
      (.curtain, tr("While Curtain Active", "本次幕布期间")),
      (.hour, tr("1 Hour", "1 小时")), (.twoHours, tr("2 Hours", "2 小时")),
      (.fourHours, tr("4 Hours", "4 小时")),
    ] { option(lid, title, .lid(mode), settings.closed_lid_mode == mode) }
    lid.addItem(.separator())
    let status = lidClient.status
    let minutes = status.minutes.map { " · \($0) min" } ?? ""
    info(
      lid,
      LidInstallation.installed
        ? status.reason + minutes : tr("Helper missing or outdated", "助手未安装或需更新"))
    if curtain.mode == .hidden {
      for (action, title) in [
        (
          LidAction.install, tr("Install Closed-Lid Helper (One-Time Admin)...", "安装合盖助手（一次管理员授权）…")
        ),
        (.uninstall, tr("Uninstall Closed-Lid Helper...", "卸载合盖助手…")),
        (.manual, tr("Copy Manual pmset Commands", "复制手动 pmset 命令")),
      ] {
        let entry = NSMenuItem(title: title, action: #selector(helperAction(_:)), keyEquivalent: "")
        entry.target = self
        entry.representedObject = action
        lid.addItem(entry)
      }
    }
    let speed = submenu(tr("Motion speed", "3D 动画速度"), in: menu)
    for value in MotionSpeed.allCases {
      let label: String
      switch value {
      case .still: label = tr("Still 0×", "静止 0×")
      case .slow: label = tr("Slow 0.5×", "舒缓 0.5×")
      case .normal: label = tr("Normal 1.0×", "标准 1.0×")
      case .brisk: label = tr("Brisk 1.5×", "轻快 1.5×")
      }
      option(speed, label, .speed(value), settings.motion_speed == value)
    }
    let fps = submenu(tr("Frame rate", "渲染帧率"), in: menu)
    if let hz = device.maximumFPS {
      info(fps, tr("Main display up to ", "主屏最高 ") + "\(hz) Hz")
      fps.addItem(.separator())
    }
    for value in FrameRate.allCases {
      let label: String
      switch value {
      case .auto:
        label = tr("Auto", "智能自适应 Auto") + " · \(value.target(lowPower: device.lowPower)) fps"
      case .promotion: label = "120 fps ProMotion"
      case .smooth: label = tr("60 fps Smooth", "60 fps 丝滑")
      case .balanced: label = tr("30 fps Balanced", "30 fps 均衡")
      case .efficient: label = tr("15 fps Efficient", "15 fps 省电")
      case .static: label = tr("Static", "静态省电 Static")
      }
      option(fps, label, .fps(value), settings.frame_rate == value)
    }

    let power = submenu(tr("Power & keep awake", "电源与防休眠"), in: menu)
    for preset in PowerPreset.allCases {
      let label: String
      switch preset {
      case .curtain: label = tr("While the curtain is up", "跟随幕布防休眠")
      case .halfHour: label = tr("30 minutes", "限时 30 分钟")
      case .hour: label = tr("1 hour", "限时 1 小时")
      case .twoHours: label = tr("2 hours", "限时 2 小时")
      case .fourHours: label = tr("4 hours", "限时 4 小时")
      case .off: label = tr("Allow idle sleep", "关闭防休眠")
      }
      option(power, label, .power(preset), settings.powerPreset == preset)
    }
    power.addItem(.separator())
    let threshold = settings.low_battery_guard_percent
    let guardLabel = tr("Low battery guard", "低电量保护") + " (≤\(threshold == 0 ? 20 : threshold)%)"
    option(power, guardLabel, .guardPercent(threshold == 0 ? 20 : 0), threshold > 0)
    let levels = submenu(tr("Battery threshold", "保护阈值"), in: power)
    for level in [10, 20, 30] {
      option(levels, "\(level)%", .guardPercent(level), threshold == level)
    }
    power.addItem(.separator())
    let reading = device.power
    var source: String
    switch reading.source {
    case .ac: source = tr("AC power", "已插电")
    case .battery: source = tr("Battery", "电池供电")
    case .unknown: source = tr("Power source unknown", "电源未知")
    }
    if let percent = reading.percent { source += " · \(percent)%" }
    if device.lowPower { source += tr(" · Low Power Mode", " · 低电量模式") }
    info(power, source)
    var state: String
    switch curtain.awakeReason {
    case .active: state = tr("Keeping display and Mac awake", "屏幕与系统防休眠中")
    case .inactive: state = tr("Curtain down", "幕布未开启")
    case .disabled: state = tr("Idle sleep allowed", "允许自动休眠")
    case .locking: state = tr("Waiting for lock", "等待系统锁屏")
    case .lowBattery: state = tr("Released · Low battery", "已释放 · 电量过低")
    case .expired: state = tr("Released · Timer ended", "已释放 · 计时结束")
    case .unavailable: state = tr("Power assertion error", "防休眠断言异常")
    }
    if let minutes = curtain.remainingMinutes, minutes > 0 {
      state += tr(" · \(minutes) min left", " · 剩余 \(minutes) 分钟")
    }
    info(power, state)
    if curtain.mode.allowsDesktopMenuActions {
      power.addItem(.separator())
      let open = NSMenuItem(
        title: tr("Open Lock Screen Settings…", "打开系统锁屏设置…"),
        action: #selector(openSettings), keyEquivalent: "")
      open.target = self
      power.addItem(open)
    }
  }

  @objc private func openSettings() {
    guard curtain.mode.allowsDesktopMenuActions,
      let url = URL(string: "x-apple.systempreferences:com.apple.Lock-Screen-Settings.extension")
    else { return }
    NSWorkspace.shared.open(url)
  }
  @objc private func configure(_ sender: NSMenuItem) {
    guard let change = sender.representedObject as? PreferenceChange else { return }
    if case .lid(let mode) = change, mode != .off, !LidInstallation.installed {
      authorize(.install, then: change)
    } else {
      perform(.configure, change: change)
    }
  }

  @objc private func helperAction(_ sender: NSMenuItem) {
    guard let action = sender.representedObject as? LidAction else { return }
    if action == .manual {
      NSPasteboard.general.clearContents()
      NSPasteboard.general.setString(LidAction.commands, forType: .string)
    } else {
      authorize(action)
    }
  }

  private func authorize(_ action: LidAction, then change: PreferenceChange? = nil) {
    guard !authorizing, curtain.mode == .hidden, LiveSessionDetector().current() == .unlocked else {
      return
    }
    authorizing = true
    DispatchQueue.global(qos: .userInitiated).async {
      let result = Result { try LidInstallation.authorize(action) }
      DispatchQueue.main.async {
        self.authorizing = false
        switch result {
        case .success:
          if let change {
            self.perform(.configure, change: change)
          } else if action == .uninstall {
            self.perform(.configure, change: .lid(.off))
          }
        case .failure(let error):
          if self.curtain.mode == .hidden { self.alert(CurtainError.wrap(error).message) }
        }
      }
    }
  }
  @objc private func refreshAppearance(_ notification: Notification) {
    DispatchQueue.main.async { [weak self] in self?.curtain.refreshPlayback() }
  }
  private func perform(
    _ action: Request.Action, theme: Theme? = nil, change: PreferenceChange? = nil
  ) {
    let reply = curtain.handle(Request(action, theme: theme, change: change))
    update()
    if let error = reply.error, curtain.mode == .hidden,
      LiveSessionDetector().current() == .unlocked
    {
      alert(error.message)
    }
  }
  @objc private func toggle() { perform(.toggle) }
  private func sessionChanged(_ event: SessionEvent) {
    curtain.sessionChanged(event)
    update()
  }
  @objc private func locked(_ note: Notification) { sessionChanged(.screenLocked) }
  @objc private func unlocked(_ note: Notification) { sessionChanged(.screenUnlocked) }
  @objc private func active(_ note: Notification) { sessionChanged(.active) }
  @objc private func woke(_ note: Notification) {
    curtain.tick()
    update()
  }
  @objc private func inactive(_ note: Notification) { sessionChanged(.inactive) }
  @objc private func sleeping(_ note: Notification) { sessionChanged(.sleep) }
  @objc private func shutdown(_ note: Notification) { sessionChanged(.powerOff) }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    curtain.canTerminate ? .terminateNow : .terminateCancel
  }
  @objc private func preview() { perform(.preview) }
  @objc private func changeShortcut() {
    perform(shortcuts.status.registered ? .restoreHotkey : .enableHotkey)
  }
  @objc private func quit() {
    guard curtain.mode.allowsDesktopMenuActions else { return }
    perform(.stop)
    NSApp.terminate(nil)
  }
  @objc private func diagnose() {
    let status = shortcuts.status
    let keys =
      status.issue
      ?? (status.registered ? status.configured.joined(separator: "  ") : tr("Off", "已停用"))
    alert(
      [
        tr("Session", "会话") + "  " + LiveSessionDetector().current().rawValue,
        tr("Shortcut", "快捷键") + "  " + keys,
        tr(
          "Full curtain blocks snooping, stray input, ⌘Tab and ⌥⌘Esc, and locks macOS on exit. Session stays unlocked for AX/CDP agents; press ⌃⌘Q anytime to lock macOS directly.",
          "全封锁幕布可防窥、拦截键鼠与 ⌘Tab/⌥⌘Esc 绕过，退出时先触发系统锁屏。为保障 AX/CDP 智能体运行，底层会话保持未锁定；随时可按 ⌃⌘Q 直接系统锁屏。"),
      ].joined(separator: "\n"))
  }
  private func alert(_ text: String) {
    guard curtain.mode.allowsDesktopMenuActions else { return }
    if curtain.mode == .preview { curtain.requestOSLockAndDismiss() }
    update()
    let panel = NSAlert()
    panel.messageText = "AgentCurtain"
    panel.informativeText = text
    NSApp.activate()
    panel.runModal()
  }
  func applicationDidChangeScreenParameters(_ notification: Notification) {
    defer { synchronizeSession() }
    // Headless lid transitions can temporarily report no screens. Keep existing opaque windows.
    guard !NSScreen.screens.isEmpty else { return }
    do { try curtain.refreshDisplays() } catch { alert(CurtainError.wrap(error).message) }
  }
  func applicationWillTerminate(_ notification: Notification) {
    notificationMonitor.stop()
    notifications.removeAll()
    NotificationCenter.default.removeObserver(self)
    DistributedNotificationCenter.default().removeObserver(self)
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    watchdog.stop()
    _ = curtain.handle(Request(.stop))
    if !NSApp.presentationOptions.isEmpty {
      NSApp.presentationOptions = []
    }
    server = nil
    timer?.invalidate()
  }
}

let app = NSApplication.shared
let delegate = MenuApp()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
