import AgentCurtainCore
import AppKit

private final class CoverWindow: NSWindow {
  var dismiss: (() -> Void)?
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { dismiss?() }
  override func sendEvent(_ event: NSEvent) {
    switch event.type {
    case .leftMouseDown, .rightMouseDown, .otherMouseDown: dismiss?()
    case .keyDown where event.keyCode == 53: dismiss?()
    default: super.sendEvent(event)
    }
  }
}

final class Displays: CurtainDisplaying {
  private var windows = [CoverWindow]()
  private var counters = [NSTextField]()
  private var previousApp: NSRunningApplication?
  var dismiss: (() -> Void)?

  func show(mode: CurtainMode, reason: String?, remaining: Int?) throws {
    let screens = NSScreen.screens
    guard !screens.isEmpty else { throw CurtainError("no_display", "No display is available.") }
    if windows.isEmpty { previousApp = NSWorkspace.shared.frontmostApplication }
    let old = windows
    counters.removeAll()
    windows = screens.enumerated().map { index, screen in
      let window = CoverWindow(
        contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.setFrame(screen.frame, display: false)
      window.backgroundColor = .black
      window.isOpaque = true
      window.isReleasedWhenClosed = false
      window.hasShadow = false
      window.level = .floating
      window.collectionBehavior = [
        .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
      ]
      window.dismiss = dismiss
      if let view = window.contentView {
        let badge = label(
          "AGENTCURTAIN   /   " + (mode == .preview ? "PREVIEW" : "PRIVACY CURTAIN"), 12, .semibold,
          .init(srgbRed: 0.53, green: 0.88, blue: 0.79, alpha: 1))
        let hint = label(
          "Esc or click to dismiss  ·  Mac is unlocked", 14, .medium, .init(white: 0.8, alpha: 1))
        let stack = NSStackView(views: [badge, hint])
        stack.orientation = .vertical
        stack.spacing = 10
        stack.alignment = .centerX
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
          stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
          stack.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -56),
          stack.widthAnchor.constraint(lessThanOrEqualTo: view.widthAnchor, constant: -24),
        ])
        if index == 0, let reason {
          let text = label(reason, 18, .medium, .white)
          text.lineBreakMode = .byTruncatingTail
          text.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
          stack.insertArrangedSubview(text, at: 1)
          text.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor).isActive = true
        }
        if remaining != nil {
          let counter = label("", 48, .medium, .white)
          counter.font = .monospacedDigitSystemFont(ofSize: 48, weight: .medium)
          stack.insertArrangedSubview(counter, at: 1)
          counters.append(counter)
        }
      }
      window.orderFrontRegardless()
      return window
    }
    if let remaining { countdown(remaining) }
    NSApp.activate()
    windows.first?.makeKeyAndOrderFront(nil)
    old.forEach { $0.orderOut(nil) }
    guard windows.allSatisfy({ $0.isVisible }) else {
      throw CurtainError("display_error", "Could not cover every display.")
    }
  }

  private func label(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor)
    -> NSTextField
  {
    let field = NSTextField(labelWithString: text)
    field.alignment = .center
    field.textColor = color
    field.font = .systemFont(ofSize: size, weight: weight)
    return field
  }

  func countdown(_ seconds: Int) {
    for counter in counters { counter.stringValue = "\(seconds)s" }
  }
  func hide() {
    windows.forEach { $0.orderOut(nil) }
    windows.removeAll()
    counters.removeAll()
    if NSApp.isActive { previousApp?.activate(options: []) }
    previousApp = nil
  }
}
