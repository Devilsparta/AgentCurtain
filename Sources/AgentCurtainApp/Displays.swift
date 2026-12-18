import AgentCurtainCore
import AppKit

private final class ExitButton: NSButton {
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

private final class Surface: NSView {
  private let exit = ExitButton()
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
    exit.target = self
    exit.action = #selector(leave)
    exit.frame = layout.button
    exit.isBordered = false
    exit.font = .systemFont(ofSize: 14, weight: .medium)
    exit.contentTintColor = .white
    exit.appearance = NSAppearance(named: .darkAqua)
    exit.wantsLayer = true
    exit.layer?.cornerRadius = layout.button.height / 2
    exit.layer?.backgroundColor = NSColor(white: 0.17, alpha: 1).cgColor
    exit.layer?.borderColor = NSColor(white: 0.55, alpha: 0.5).cgColor
    exit.layer?.borderWidth = 0.7
    exit.alphaValue = 0
    addSubview(exit)
    addTrackingArea(
      NSTrackingArea(
        rect: layout.corner,
        options: [.mouseEnteredAndExited, .activeAlways, .enabledDuringMouseDrag], owner: self,
        userInfo: nil))
    if preview {
      counter.textColor = .white
      counter.font = .monospacedDigitSystemFont(ofSize: 48, weight: .medium)
      counter.alignment = .center
      counter.frame = NSRect(x: 0, y: bounds.midY, width: bounds.width, height: 64)
      let hint = NSTextField(
        labelWithString: chinese ? "安全预览  ·  按 Esc 退出" : "Preview  ·  Esc to dismiss")
      hint.alignment = .center
      hint.textColor = .lightGray
      hint.font = .systemFont(ofSize: 15, weight: .medium)
      hint.frame = NSRect(x: 0, y: bounds.midY - 34, width: bounds.width, height: 24)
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
      exit.animator().alphaValue = active ? 0.86 : 0
    }
  }
  func countdown(_ seconds: Int) { counter.stringValue = "\(seconds)s" }
  func hit(_ point: CGPoint) -> PointerResponse {
    layout.pointer(at: point, revealed: revealed && exit.alphaValue > 0.1)
  }
}

private final class CoverWindow: NSWindow {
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
      if let surface = contentView as? Surface, surface.hit(event.locationInWindow) == .exitButton {
        super.sendEvent(event)
      } else if !isKeyWindow {
        makeKey()
      }
    case .rightMouseDown, .otherMouseDown, .rightMouseUp, .otherMouseUp, .scrollWheel,
      .rightMouseDragged, .otherMouseDragged, .leftMouseDragged:
      break
    case .mouseMoved:
      if let surface = contentView as? Surface {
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

  func show(mode: CurtainMode, reason: String?, remaining: Int?) throws {
    let layouts = try CoverLayout.screens(NSScreen.screens.map(\.frame))
    if windows.isEmpty { previousApp = NSWorkspace.shared.frontmostApplication }
    let old = windows
    windows = layouts.map { layout in
      let window = CoverWindow(
        contentRect: layout.frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.setFrame(layout.frame, display: false)
      window.backgroundColor = .black
      window.isOpaque = true
      window.isReleasedWhenClosed = false
      window.hasShadow = false
      window.canHide = false
      window.ignoresMouseEvents = false
      window.acceptsMouseMovedEvents = true
      window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.assistiveTechHighWindow)))
      window.collectionBehavior = [
        .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
      ]
      window.dismiss = dismiss
      let surface = Surface(layout: layout, preview: mode == .preview)
      surface.dismiss = dismiss
      window.contentView = surface
      window.orderFrontRegardless()
      return window
    }
    if let remaining { countdown(remaining) }
    NSApp.activate()
    windows.first?.makeKeyAndOrderFront(nil)
    old.forEach { $0.close() }
    guard windows.allSatisfy({ $0.isVisible }) else {
      throw CurtainError("display_error", "Could not cover every display.")
    }
  }

  func countdown(_ seconds: Int) {
    windows.forEach { ($0.contentView as? Surface)?.countdown(seconds) }
  }

  func hide() {
    windows.forEach { $0.close() }
    windows.removeAll()
    if NSApp.isActive && LiveSessionDetector().current() == .unlocked {
      previousApp?.activate(options: [])
    }
    previousApp = nil
  }
}
