import AgentCurtainCore
import AppKit

final class MenuApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
  private let displays = Displays()
  private let registry = CarbonShortcuts()
  private lazy var shortcuts = HotkeyManager(store: FileConfig(), registry: registry)
  private lazy var curtain = CurtainController(
    display: displays, session: LiveSessionDetector(), hotkeys: shortcuts, power: DisplayPower(),
    screenLocker: SystemScreenLocker())
  private lazy var item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
  private var server: DaemonServer?
  private var timer: Timer?
  private var chinese: Bool { Locale.preferredLanguages.first?.hasPrefix("zh") == true }
  private func tr(_ en: String, _ zh: String) -> String { chinese ? zh : en }

  func applicationDidFinishLaunching(_ notification: Notification) {
    do {
      server = try DaemonServer(
        handler: { [weak self] request in
          DispatchQueue.main.sync {
            guard let self else { return Reply(error: unavailable) }
            let reply = self.curtain.handle(request)
            self.update()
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
    displays.requestExit = { [weak self] in
      self?.curtain.requestOSLockAndDismiss()
      self?.update()
    }
    registry.toggle = { [weak self] in self?.toggle() }
    DistributedNotificationCenter.default().addObserver(
      self, selector: #selector(locked(_:)),
      name: Notification.Name(SessionEvent.screenLocked.rawValue), object: nil,
      suspensionBehavior: .deliverImmediately)
    let center = NSWorkspace.shared.notificationCenter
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

  private func update() {
    let visible = curtain.mode != .hidden
    let symbol = visible ? "rectangle.inset.filled" : "rectangle.on.rectangle"
    item.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "AgentCurtain")
    item.button?.toolTip = "AgentCurtain"
    if visible, timer == nil {
      let tick = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in
        guard let self else { return }
        self.curtain.tick()
        if self.curtain.mode == .hidden { self.update() }
      }
      RunLoop.main.add(tick, forMode: .common)
      timer = tick
    } else if !visible {
      timer?.invalidate()
      timer = nil
    }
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
    if curtain.mode != .active {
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
    let awake = add(tr("Keep display awake while active", "幕布期间防止自动息屏"), #selector(toggleAwake))
    awake.state = curtain.keepAwake ? .on : .off
    menu.addItem(.separator())
    let shortcut = add(tr("Enable app shortcuts", "启用应用快捷键"), #selector(changeShortcut))
    shortcut.state = shortcuts.status.registered ? .on : .off
    guard curtain.mode != .active else { return }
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
  @objc private func toggleAwake() { perform(.setAwake, keepAwake: !curtain.keepAwake) }
  @objc private func refreshAppearance(_ notification: Notification) {
    applicationDidChangeScreenParameters(notification)
  }
  private func perform(_ action: Request.Action, theme: Theme? = nil, keepAwake: Bool? = nil) {
    let reply = curtain.handle(Request(action, theme: theme, keepAwake: keepAwake))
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
    guard curtain.mode != .active else { return }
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
        tr("Visual privacy only. Control-Command-Q locks macOS.", "遮罩仅用于防窥。按 ⌃⌘Q 可锁定 macOS。"),
      ].joined(separator: "\n"))
  }
  private func alert(_ text: String) {
    guard curtain.mode != .active else { return }
    if curtain.mode == .preview { curtain.requestOSLockAndDismiss() }
    update()
    let panel = NSAlert()
    panel.messageText = "AgentCurtain"
    panel.informativeText = text
    NSApp.activate()
    panel.runModal()
  }
  func applicationDidChangeScreenParameters(_ notification: Notification) {
    do { try curtain.refreshDisplays() } catch { alert(CurtainError.wrap(error).message) }
  }
  func applicationWillTerminate(_ notification: Notification) {
    NotificationCenter.default.removeObserver(self)
    DistributedNotificationCenter.default().removeObserver(self)
    NSWorkspace.shared.notificationCenter.removeObserver(self)
    _ = curtain.handle(Request(.stop))
    server = nil
    timer?.invalidate()
  }
}

let app = NSApplication.shared
let delegate = MenuApp()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
