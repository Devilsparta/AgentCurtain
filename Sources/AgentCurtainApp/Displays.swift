import AgentCurtainCore
import AppKit

private final class ExitButton: NSButton {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class Surface: NSView {
  private let exit = ExitButton()
  private let capsule = NSVisualEffectView()
  private let layout: CoverLayout
  private(set) var revealed = false
  private let counter = NSTextField(labelWithString: "")
  var dismiss: (() -> Void)?

  init(layout: CoverLayout, preview: Bool) {
    self.layout = layout
    super.init(frame: CGRect(origin: .zero, size: layout.frame.size))
    let chinese = Locale.preferredLanguages.first?.hasPrefix("zh") == true
    exit.title = chinese ? "退出黑幕 (Esc)" : "Exit curtain (Esc)"
    exit.setAccessibilityLabel(exit.title)
    exit.setAccessibilityHelp(Presentation.exitHelp)
    exit.target = self
    exit.action = #selector(leave)
    capsule.frame = layout.button
    capsule.material = .hudWindow
    capsule.blendingMode = .withinWindow
    capsule.state = .active
    capsule.appearance = NSAppearance(named: .darkAqua)
    capsule.wantsLayer = true
    capsule.layer?.cornerRadius = layout.button.height / 2
    capsule.layer?.masksToBounds = true
    capsule.layer?.borderColor = NSColor.white.withAlphaComponent(0.23).cgColor
    capsule.layer?.borderWidth = 0.7
    capsule.alphaValue = 0
    exit.frame = capsule.bounds
    exit.isBordered = false
    exit.font = .systemFont(ofSize: 14, weight: .medium)
    exit.contentTintColor = .white
    capsule.addSubview(exit)
    addSubview(capsule)
    addTrackingArea(
      NSTrackingArea(
        rect: layout.corner,
        options: [.mouseEnteredAndExited, .activeAlways, .enabledDuringMouseDrag], owner: self,
        userInfo: nil))
    if preview {
      counter.textColor = .white
      counter.font = .monospacedDigitSystemFont(ofSize: 48, weight: .medium)
      counter.alignment = .center
      counter.frame = NSRect(x: 0, y: bounds.height - 94, width: bounds.width, height: 64)
      let hint = NSTextField(
        labelWithString: chinese ? "安全预览  ·  按 Esc 退出" : "Preview  ·  Esc to dismiss")
      hint.alignment = .center
      hint.textColor = .lightGray
      hint.font = .systemFont(ofSize: 15, weight: .medium)
      hint.frame = NSRect(x: 0, y: bounds.height - 120, width: bounds.width, height: 24)
      addSubview(counter)
      addSubview(hint)
    }
  }
  required init?(coder: NSCoder) { nil }
  @objc private func leave() { dismiss?() }
  override func mouseEntered(with event: NSEvent) { reveal(true) }
  override func mouseExited(with event: NSEvent) { reveal(false) }
  func reveal(_ active: Bool) {
    guard active != revealed else { return }
    revealed = active
    NSAnimationContext.runAnimationGroup { context in
      context.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.14
      capsule.animator().alphaValue = active ? 0.86 : 0
    }
  }
  func countdown(_ seconds: Int) { counter.stringValue = "\(seconds)s" }
  func hit(_ point: CGPoint) -> PointerResponse {
    layout.pointer(at: point, revealed: revealed && capsule.alphaValue > 0.1)
  }
}

private final class CoverWindow: NSWindow {
  weak var surface: Surface?
  weak var artwork: Artwork?
  var dismiss: (() -> Void)?
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { dismiss?() }

  private func response(_ event: NSEvent) -> KeyResponse {
    let modifiers = event.modifierFlags.intersection([
      .command, .option, .control, .shift, .function,
    ])
    return CurtainInteraction.key(
      escape: event.keyCode == 53,
      commandOnly: modifiers == .command, character: event.charactersIgnoringModifiers)
  }
  override func performKeyEquivalent(with event: NSEvent) -> Bool {
    switch response(event) {
    case .consume: return true
    case .dismiss:
      dismiss?()
      return true
    case .forward: return super.performKeyEquivalent(with: event)
    }
  }
  override func keyDown(with event: NSEvent) {
    switch response(event) {
    case .consume: break
    case .dismiss: dismiss?()
    case .forward: super.keyDown(with: event)
    }
  }
  override func sendEvent(_ event: NSEvent) {
    switch event.type {
    case .leftMouseDown:
      if let surface, surface.hit(event.locationInWindow) == .exitButton {
        super.sendEvent(event)
      } else if !isKeyWindow {
        makeKey()
      }
    case .rightMouseDown, .otherMouseDown, .rightMouseUp, .otherMouseUp, .scrollWheel,
      .rightMouseDragged, .otherMouseDragged, .leftMouseDragged:
      break
    case .mouseMoved:
      if let surface {
        surface.reveal(CoverLayout(frame: frame).corner.contains(event.locationInWindow))
      }
    default: super.sendEvent(event)
    }
  }
}

final class Displays: CurtainDisplaying {
  private var windows = [CoverWindow]()
  private var previousApp: NSRunningApplication?
  var dismiss: (() -> Void)?

  func show(mode: CurtainMode, theme: Theme, reason: String?, remaining: Int?) throws {
    let layouts = try CoverLayout.screens(NSScreen.screens.map(\.frame))
    if windows.isEmpty { previousApp = NSWorkspace.shared.frontmostApplication }
    let old = windows
    let reduce = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    windows = layouts.enumerated().map { index, layout in
      let plan = Presentation(
        theme: theme, primary: index == 0, reduceMotion: reduce, lowPower: lowPower)
      let window = CoverWindow(
        contentRect: layout.frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.setFrame(layout.frame, display: false)
      window.backgroundColor = .black
      window.isOpaque = true
      window.isReleasedWhenClosed = false
      window.hasShadow = false
      window.canHide = false
      window.title = Presentation.windowTitle
      window.setAccessibilityTitle(Presentation.accessibilityTitle)
      window.setAccessibilityHelp(Presentation.accessibilityHelp)
      window.ignoresMouseEvents = plan.ignoresMouseEvents
      window.acceptsMouseMovedEvents = true
      window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.assistiveTechHighWindow)))
      window.collectionBehavior = [
        .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
      ]
      window.dismiss = dismiss
      let surface = Surface(layout: layout, preview: mode == .preview)
      surface.dismiss = dismiss
      let container = NSView(frame: surface.frame)
      container.wantsLayer = true
      surface.wantsLayer = true
      if plan.background != .black {
        let art = Artwork(frame: container.bounds, theme: theme, plan: plan)
        container.addSubview(art)
        window.artwork = art
      }
      container.addSubview(surface)
      window.surface = surface
      window.contentView = container
      window.orderFrontRegardless()
      return window
    }
    if let remaining { countdown(remaining) }
    NSApp.activate()
    windows.first?.makeKeyAndOrderFront(nil)
    old.forEach {
      $0.artwork?.stop()
      $0.close()
    }
    guard windows.allSatisfy({ $0.isVisible }) else {
      throw CurtainError("display_error", "Could not cover every display.")
    }
  }

  func countdown(_ seconds: Int) {
    windows.forEach { $0.surface?.countdown(seconds) }
  }

  func hide() {
    windows.forEach {
      $0.artwork?.stop()
      $0.close()
    }
    windows.removeAll()
    if NSApp.isActive && LiveSessionDetector().current() == .unlocked {
      previousApp?.activate(options: [])
    }
    previousApp = nil
  }
}
