import AppKit
import QuartzCore

final class PreviewWindow: NSWindow {
  override var canBecomeKey: Bool { true }
}

final class Curtain {
  private var windows = [NSWindow]()
  private var counter: NSTextField?
  private let preview: Bool
  private let reason: String

  init(preview: Bool, reason: String) {
    self.preview = preview
    self.reason = reason
  }

  func cover(seconds: Int) -> Bool {
    let old = windows
    let screens = NSScreen.screens
    windows = screens.enumerated().map { index, screen in
      let window = PreviewWindow(
        contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
      window.setFrame(screen.frame, display: false)
      window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()) + 1)
      window.isOpaque = true
      window.backgroundColor = .black
      window.hasShadow = false
      window.isReleasedWhenClosed = false
      window.collectionBehavior = [
        .canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle,
      ]
      window.ignoresMouseEvents = !preview
      window.acceptsMouseMovedEvents = preview
      if index == 0, let content = window.contentView { addCard(to: content) }
      window.orderFrontRegardless()
      window.displayIfNeeded()
      return window
    }
    if preview {
      NSApp.activate()
      windows.first?.makeKeyAndOrderFront(nil)
    }
    update(seconds)
    CATransaction.flush()
    old.forEach { $0.orderOut(nil) }
    return !windows.isEmpty && windows.allSatisfy { $0.isVisible }
  }

  func update(_ seconds: Int) {
    counter?.stringValue = String(format: "%02d:%02d", seconds / 60, seconds % 60)
  }

  func remove() {
    windows.forEach { $0.orderOut(nil) }
    windows.removeAll()
  }

  private func addCard(to content: NSView) {
    let card = NSVisualEffectView()
    card.material = .hudWindow
    card.state = .active
    card.appearance = NSAppearance(named: .darkAqua)
    card.wantsLayer = true
    card.layer?.cornerRadius = 26
    card.layer?.masksToBounds = true
    card.layer?.borderColor = NSColor.white.withAlphaComponent(0.14).cgColor
    card.layer?.borderWidth = 1
    card.translatesAutoresizingMaskIntoConstraints = false
    content.addSubview(card)
    let accent = NSColor(srgbRed: 0.32, green: 0.94, blue: 0.70, alpha: 1)
    func label(_ text: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor)
      -> NSTextField
    {
      let field = NSTextField(labelWithString: text)
      field.font = .systemFont(ofSize: size, weight: weight)
      field.textColor = color
      field.alignment = .center
      field.lineBreakMode = .byTruncatingTail
      field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
      return field
    }
    let dot = NSView()
    dot.wantsLayer = true
    dot.layer?.backgroundColor = accent.cgColor
    dot.layer?.cornerRadius = 4
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      let pulse = CABasicAnimation(keyPath: "opacity")
      pulse.fromValue = 0.35
      pulse.toValue = 1
      pulse.duration = 1.35
      pulse.autoreverses = true
      pulse.repeatCount = .infinity
      dot.layer?.add(pulse, forKey: "pulse")
    }
    let state = label(preview ? "PREVIEW" : "SESSION ACTIVE", 11, .bold, accent)
    let badge = NSStackView(views: [dot, state])
    badge.alignment = .centerY
    let title = label("AgentCurtain Privacy Shield", 25, .semibold, .white)
    let task = label(reason, 16, .regular, .init(white: 0.82, alpha: 1))
    let time = label("", 52, .medium, .white)
    time.font = .monospacedDigitSystemFont(ofSize: 52, weight: .medium)
    counter = time
    let hint = label(
      preview
        ? "Move mouse or press any key to exit preview"
        : "Move mouse or press any key to interrupt & lock", 13, .regular, .lightGray)
    let stack = NSStackView(views: [badge, title, task, time, hint])
    stack.translatesAutoresizingMaskIntoConstraints = false
    stack.orientation = .vertical
    stack.alignment = .centerX
    stack.spacing = 12
    stack.setCustomSpacing(22, after: badge)
    stack.setCustomSpacing(22, after: time)
    card.addSubview(stack)
    NSLayoutConstraint.activate([
      dot.widthAnchor.constraint(equalToConstant: 8),
      dot.heightAnchor.constraint(equalToConstant: 8),
      card.centerXAnchor.constraint(equalTo: content.centerXAnchor),
      card.centerYAnchor.constraint(equalTo: content.centerYAnchor),
      card.widthAnchor.constraint(equalToConstant: max(160, min(500, content.bounds.width - 32))),
      stack.topAnchor.constraint(equalTo: card.topAnchor, constant: 36),
      stack.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -36),
      stack.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 24),
      stack.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -24),
      task.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
    ])
  }
}
