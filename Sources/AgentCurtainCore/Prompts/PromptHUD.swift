import AppKit

public struct PromptHUD: Equatable {
  public let style: PromptHUDStyle
  public let position: PromptHUDPosition
  let title: String
  let timer: String
  let summary: String?
  let badge: String?

  public init?(
    _ prompts: [BlockingPrompt], settings: CurtainConfig,
    chinese: Bool = Locale.preferredLanguages.first?.hasPrefix("zh") == true
  ) {
    guard settings.prompt_hud_mode != .off,
      let first = prompts.max(by: { $0.waiting_seconds < $1.waiting_seconds })
    else { return nil }
    style = settings.prompt_hud_style
    position = settings.prompt_hud_position
    let seconds = first.waiting_seconds
    timer = (chinese ? "等待 " : "Wait ") + String(format: "%02d:%02d", seconds / 60, seconds % 60)
    let plural = prompts.count == 1 ? "" : "s"
    if settings.prompt_hud_mode == .apps {
      let names = prompts.map { PromptText.sanitize($0.app ?? "Application") }
      title = names.count == 1 ? names[0] + " · Waiting" : HUDAppCounts.format(names)
      summary = nil
      badge = nil
    } else if settings.prompt_hud_mode == .detailed {
      let app = PromptText.sanitize(first.app ?? "Application")
      title = style == .mono ? "WAIT · " + app.uppercased() : app
      summary = PromptText.sanitize(first.summary ?? "Waiting for review")
      badge = prompts.count > 1 ? "+\(prompts.count - 1) more waiting" : nil
    } else {
      title =
        style == .mono
        ? "PAUSED · \(prompts.count) PROMPT\(plural.uppercased()) WAITING"
        : "\(prompts.count) Blocking Prompt\(plural) Waiting"
      summary = nil
      badge = nil
    }
  }

  public func frame(in bounds: CGRect, topInset: CGFloat = 0) -> CGRect {
    let safeWidth = bounds.width - 56 - (position == .bottomLeft ? 204 : 0)
    let width = min(summary == nil && title.count < 27 ? 372 : 466, max(0, safeWidth))
    let height: CGFloat = summary == nil ? 78 : 164
    let x: CGFloat
    switch position {
    case .topLeft, .bottomLeft: x = bounds.minX + 28
    case .topRight: x = bounds.maxX - width - 28
    case .topCenter: x = bounds.midX - width / 2
    }
    let y = position == .bottomLeft ? bounds.minY + 28 : bounds.maxY - height - 28 - topInset
    return CGRect(x: x, y: y, width: width, height: height)
  }
}

// This is a subview of the opaque input shield. No additional window, target or action.
public final class PromptHUDView: NSView {
  public override func hitTest(_ point: NSPoint) -> NSView? { nil }
  private let glass = NSVisualEffectView()
  private let tint = NSView()
  private let dot = CALayer()
  private let bar = CALayer()
  private let glow = CAGradientLayer()
  private let headline = NSTextField(labelWithString: "")
  private let timer = NSTextField(labelWithString: "")
  private let detail = NSTextField(wrappingLabelWithString: "")
  private let hint = NSTextField(labelWithString: "Press Esc or ⌃⌘L to review")
  private let badge = NSTextField(labelWithString: "")
  private var current: PromptHUD?

  public override init(frame: NSRect) {
    super.init(frame: frame)
    wantsLayer = true
    glass.blendingMode = .withinWindow
    glass.material = .hudWindow
    glass.state = .active
    glass.appearance = NSAppearance(named: .darkAqua)
    glass.wantsLayer = true
    glass.layer?.masksToBounds = true
    addSubview(glass)
    tint.wantsLayer = true
    tint.layer?.masksToBounds = true
    glass.addSubview(tint)
    for deco in [glow, bar, dot] { tint.layer?.addSublayer(deco) }
    for field in [headline, timer, detail, hint, badge] {
      field.isSelectable = false
      field.isEditable = false
      field.textColor = .white
      field.lineBreakMode = .byTruncatingTail
      tint.addSubview(field)
    }
    detail.maximumNumberOfLines = 4
    detail.lineBreakMode = .byWordWrapping
    timer.alignment = .right
    badge.alignment = .center
    badge.wantsLayer = true
    badge.layer?.cornerRadius = 7
    isHidden = true
  }
  required init?(coder: NSCoder) { nil }

  public func present(_ model: PromptHUD?, in bounds: CGRect, topInset: CGFloat = 0) {
    guard let model else {
      if current != nil {
        current = nil
        isHidden = true
        dot.removeAllAnimations()
        headline.stringValue = ""
        detail.stringValue = ""
      }
      return
    }
    let target = model.frame(in: bounds, topInset: topInset)
    guard target.width >= 318 else {
      present(nil, in: bounds)
      return
    }
    guard model != current || frame != target else { return }
    let restyle = current?.style != model.style
    current = model
    frame = target
    isHidden = false
    let w = frame.width
    let h = frame.height
    glass.frame = self.bounds
    tint.frame = self.bounds
    let mono = model.style == .mono
    let warm = model.style == .ambient
    func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
      NSColor(
        srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: alpha)
    }
    if restyle {
      let rim = mono ? rgb(0xF59E0B, 0.28) : warm ? rgb(0xFDE047, 0.30) : rgb(0xffffff, 0.16)
      let fill = mono ? rgb(0x0A0C10, 0.86) : warm ? rgb(0x16120E, 0.70) : rgb(0x101218, 0.76)
      layer?.shadowColor = NSColor.black.cgColor
      layer?.shadowOpacity = warm ? 0.48 : 0.28
      layer?.shadowRadius = warm ? 18 : 10
      layer?.shadowOffset = CGSize(width: 0, height: -4)
      glass.layer?.cornerRadius = mono ? 8 : 18
      tint.layer?.cornerRadius = mono ? 8 : 18
      tint.layer?.backgroundColor = fill.cgColor
      tint.layer?.borderColor = rim.cgColor
      tint.layer?.borderWidth = 1 / (window?.backingScaleFactor ?? 2)
      glow.isHidden = !warm
      glow.colors = [rgb(0xF59E0B, 0.18).cgColor, rgb(0xF59E0B, 0).cgColor]
      glow.startPoint = CGPoint(x: 0, y: 1)
      glow.endPoint = CGPoint(x: 0.85, y: 0.25)
      bar.isHidden = !mono
      bar.backgroundColor = rgb(0xF59E0B).cgColor
      dot.isHidden = mono
      dot.cornerRadius = 4.5
      dot.backgroundColor = rgb(0xF59E0B).cgColor
      dot.shadowColor = dot.backgroundColor
      dot.shadowRadius = 6
      dot.shadowOffset = .zero
      dot.shadowOpacity = 1
      dot.removeAllAnimations()
      if !mono && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.5
        pulse.duration = 1.1
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        dot.add(pulse, forKey: "pulse")
      }
    }
    glow.frame = self.bounds
    bar.frame = CGRect(x: 0, y: 0, width: 3, height: h)
    dot.frame = CGRect(x: 18, y: h - 32, width: 9, height: 9)
    let left: CGFloat = mono ? 18 : 37
    timer.font =
      mono
      ? .monospacedSystemFont(ofSize: 11.5, weight: .regular)
      : .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
    timer.textColor = rgb(0xFDE68A, 0.78)
    timer.stringValue = model.timer
    headline.font =
      mono
      ? .monospacedSystemFont(ofSize: 15, weight: .semibold)
      : .systemFont(ofSize: 17, weight: .semibold)
    headline.stringValue = model.title
    let timerSize = timer.intrinsicContentSize
    let timerWidth = max(80, ceil(timerSize.width) + 4)
    let timerX = w - 18 - timerWidth
    headline.frame = CGRect(x: left, y: h - 39, width: timerX - 10 - left, height: 22)
    let baseline = headline.frame.maxY - headline.firstBaselineOffsetFromTop
    timer.frame = CGRect(
      x: timerX, y: baseline + timer.firstBaselineOffsetFromTop - timerSize.height,
      width: timerWidth, height: timerSize.height)
    hint.frame = CGRect(x: left, y: 12, width: w - left - 18, height: 19)
    hint.font = mono ? .monospacedSystemFont(ofSize: 12, weight: .regular) : .systemFont(ofSize: 13)
    hint.textColor = rgb(0xE3E5EB)
    hint.stringValue = mono ? "PRESS ESC OR ⌃⌘L TO REVIEW" : "Press Esc or ⌃⌘L to review"
    detail.frame = CGRect(x: left, y: 37, width: w - left - 20, height: max(0, h - 80))
    detail.font =
      mono ? .monospacedSystemFont(ofSize: 14, weight: .regular) : .systemFont(ofSize: 15)
    detail.stringValue = model.summary ?? ""
    detail.isHidden = model.summary == nil
    badge.frame = CGRect(x: w - 151, y: 12, width: 133, height: 20)
    badge.font =
      mono
      ? .monospacedSystemFont(ofSize: 12, weight: .medium)
      : .systemFont(ofSize: 13, weight: .medium)
    badge.layer?.backgroundColor = rgb(0xF59E0B, 0.22).cgColor
    badge.stringValue = model.badge ?? ""
    badge.isHidden = model.badge == nil
  }
}
