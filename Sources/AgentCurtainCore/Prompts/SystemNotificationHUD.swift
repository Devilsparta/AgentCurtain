import AppKit

public enum NotificationHUDMode: String, Codable, CaseIterable {
  case count, apps, preview, off
  public init?(argument: String) {
    self.init(rawValue: ["redacted": "count", "detailed": "preview"][argument] ?? argument)
  }
}

public struct SystemNotificationItem: Codable, Equatable {
  public let app: String?
  public let title: String?
  public let summary: String?
  public var age_seconds: Int

  public init(app: String?, title: String?, summary: String?, age_seconds: Int = 0) {
    self.app = app.map(PromptText.sanitize)
    self.title = title.map { PromptText.sanitize($0, adjacentTo: summary) }
    self.summary = summary.map { PromptText.sanitize($0, adjacentTo: title) }
    self.age_seconds = max(0, age_seconds)
  }

  public func filtered(_ mode: NotificationHUDMode) -> Self {
    Self(
      app: mode == .apps || mode == .preview ? app : nil,
      title: mode == .preview ? title : nil, summary: mode == .preview ? summary : nil,
      age_seconds: age_seconds)
  }
}

enum HUDAppCounts {
  static func format(_ names: [String]) -> String {
    var order = [String]()
    var counts = [String: Int]()
    for name in names {
      if counts[name] == nil { order.append(name) }
      counts[name, default: 0] += 1
    }
    return order.map { "\($0) (\(counts[$0, default: 0]))" }.joined(separator: " · ")
  }
}

public struct SystemNotificationHUD: Equatable {
  public let position: PromptHUDPosition
  let style: PromptHUDStyle
  let title: String
  let previews: [String]
  let badge: String?

  public static func resolvedPosition(
    preferred: PromptHUDPosition, avoiding occupied: PromptHUDPosition?
  )
    -> PromptHUDPosition
  {
    guard preferred == occupied else { return preferred }
    return preferred == .topLeft ? .topRight : .topLeft
  }

  /// The session supplies newest first, including ties within one polling interval.
  public init?(
    _ items: [SystemNotificationItem], settings: CurtainConfig,
    avoiding occupied: PromptHUDPosition? = nil, totalCount: Int? = nil,
    chinese: Bool = Locale.preferredLanguages.first?.hasPrefix("zh") == true
  ) {
    let mode = settings.notification_hud_mode
    guard !items.isEmpty, mode != .off else { return nil }
    position = Self.resolvedPosition(
      preferred: settings.notification_hud_position, avoiding: occupied)
    style = settings.prompt_hud_style
    let other = chinese ? "应用" : "Application"
    let count = max(totalCount ?? 0, items.count)
    if mode == .apps {
      title = HUDAppCounts.format(items.map { PromptText.sanitize($0.app ?? other) })
    } else {
      title = chinese ? "\(count) 条系统通知" : "\(count) System Notification\(count == 1 ? "" : "s")"
    }
    previews =
      mode == .preview
      ? items.prefix(2).map {
        let item = $0.filtered(.preview)
        var line = item.app ?? other
        if let title = item.title, !title.isEmpty { line += " · " + title }
        if let body = item.summary, !body.isEmpty { line += " — " + body }
        return line
      } : []
    badge =
      mode == .preview && count > 2 ? (chinese ? "另有 \(count - 2) 条" : "+\(count - 2) more") : nil
  }

  public func frame(in bounds: CGRect, topInset: CGFloat = 0, avoiding prompt: CGRect? = nil)
    -> CGRect
  {
    let area = bounds.insetBy(dx: 28, dy: 28)
    let height = CGFloat(70 + previews.count * 40)
    let width: CGFloat = previews.isEmpty ? 372 : 438
    let reserved = prompt?.insetBy(dx: -14, dy: -14)
    // Distinct anchors alone don't guarantee separation on narrow/portrait displays.
    // Try the intended anchor first, then free corners, reserving the bottom-right exit.
    for anchor in [position, .topLeft, .topRight, .bottomLeft] {
      let bottom = anchor == .bottomLeft
      let y = bottom ? area.minY : area.maxY - topInset - height
      guard y >= area.minY, y + height <= area.maxY - topInset else { continue }
      var left = area.minX
      var right = area.maxX - (bottom ? 204 : 0)
      if let reserved, reserved.minY < y + height, reserved.maxY > y {
        if anchor == .topRight || (anchor == .topCenter && reserved.midX < area.midX) {
          left = max(left, reserved.maxX)
        } else {
          right = min(right, reserved.minX)
        }
      }
      let w = min(width, right - left)
      guard w >= 220 else { continue }
      let x: CGFloat
      switch anchor {
      case .topRight: x = right - w
      case .topCenter: x = min(max(area.midX - w / 2, left), right - w)
      default: x = left
      }
      return CGRect(x: x, y: y, width: w, height: height)
    }
    return .zero
  }
}

public final class SystemNotificationHUDView: NSVisualEffectView {
  private let headline = NSTextField(labelWithString: "")
  private let lines = [
    NSTextField(wrappingLabelWithString: ""), NSTextField(wrappingLabelWithString: ""),
  ]
  private let badge = NSTextField(labelWithString: "")
  private let indicator = CALayer()
  private let accent = NSColor(
    srgbRed: 0x38 / 255.0, green: 0xBD / 255.0, blue: 0xF8 / 255.0, alpha: 1)
  private var current: SystemNotificationHUD?

  public override func hitTest(_ point: NSPoint) -> NSView? { nil }

  public override init(frame: NSRect) {
    super.init(frame: frame)
    blendingMode = .withinWindow
    material = .hudWindow
    state = .active
    appearance = NSAppearance(named: .darkAqua)
    wantsLayer = true
    layer?.masksToBounds = true
    layer?.borderWidth = 0.7
    indicator.backgroundColor = accent.cgColor
    layer?.addSublayer(indicator)
    for field in [headline, badge] + lines {
      field.isEditable = false
      field.isSelectable = false
      field.lineBreakMode = .byTruncatingTail
      field.textColor = .white
      addSubview(field)
    }
    badge.textColor = accent
    badge.alignment = .right
    badge.font = .systemFont(ofSize: 12, weight: .semibold)
    isHidden = true
  }
  required init?(coder: NSCoder) { nil }

  public func present(
    _ model: SystemNotificationHUD?, in bounds: CGRect, topInset: CGFloat = 0,
    avoiding prompt: CGRect? = nil
  ) {
    let target = model?.frame(in: bounds, topInset: topInset, avoiding: prompt) ?? .zero
    guard let model, !target.isEmpty else {
      if current != nil {
        current = nil
        isHidden = true
        for field in [headline, badge] + lines { field.stringValue = "" }
        frame = .zero
      }
      return
    }
    guard model != current || frame != target else { return }
    current = model
    frame = target
    isHidden = false
    let w = target.width
    let h = target.height
    let mono = model.style == .mono
    let ambient = model.style == .ambient
    let left: CGFloat = mono ? 18 : 37
    layer?.cornerRadius = mono ? 8 : 18
    layer?.borderColor = accent.withAlphaComponent(ambient ? 0.48 : 0.26).cgColor
    layer?.backgroundColor = NSColor(srgbRed: 0.04, green: 0.08, blue: 0.13, alpha: 0.82).cgColor
    indicator.frame =
      mono
      ? CGRect(x: 0, y: 0, width: 3, height: h)
      : CGRect(x: 18, y: h - 39, width: 9, height: 9)
    indicator.cornerRadius = mono ? 0 : 4.5
    indicator.shadowColor = accent.cgColor
    indicator.shadowOpacity = ambient ? 1 : 0.5
    indicator.shadowRadius = ambient ? 12 : 4
    indicator.shadowOffset = .zero
    headline.frame = CGRect(
      x: left, y: h - 46, width: w - left - (model.badge == nil ? 16 : 98), height: 23)
    headline.font =
      mono
      ? .monospacedSystemFont(ofSize: 15, weight: .semibold)
      : .systemFont(ofSize: 16, weight: .semibold)
    headline.stringValue = model.title
    badge.stringValue = model.badge ?? ""
    badge.frame = CGRect(x: w - 95, y: h - 44, width: 79, height: 18)
    for (index, line) in lines.enumerated() {
      line.stringValue = model.previews.indices.contains(index) ? model.previews[index] : ""
      line.isHidden = line.stringValue.isEmpty
      line.font =
        mono ? .monospacedSystemFont(ofSize: 13, weight: .regular) : .systemFont(ofSize: 14)
      line.maximumNumberOfLines = 2
      line.frame = CGRect(
        x: left, y: h - 94 - CGFloat(index * 40), width: w - left - 16, height: 36)
    }
  }
}
