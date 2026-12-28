import AppKit
import ApplicationServices

struct NotificationSession {
  private var records = [(time: TimeInterval, item: SystemNotificationItem)]()
  private var visibleBanners = Set<Int>()
  private(set) var total = 0

  mutating func update(visible: Bool, mode: NotificationHUDMode) {
    if !visible || mode == .off {
      self = Self()
    } else {
      records = records.map { ($0.time, $0.item.filtered(mode)) }
    }
  }

  mutating func ingest(
    _ banners: [SystemNotificationItem], now: TimeInterval, mode: NotificationHUDMode
  ) {
    guard mode != .off else { return }
    var seen = Set<Int>()
    for item in banners {
      var hash = Hasher()
      hash.combine(item.app)
      hash.combine(item.title)
      hash.combine(item.summary)
      let id = hash.finalize()
      if seen.insert(id).inserted && !visibleBanners.contains(id) {
        total += 1
        records.insert((now, item.filtered(mode)), at: 0)
      }
    }
    visibleBanners = seen
    records = Array(records.prefix(50))
  }

  func items(now: TimeInterval) -> [SystemNotificationItem] {
    records.map {
      var item = $0.item
      item.age_seconds = max(0, Int(now - $0.time))
      return item
    }
  }
}

enum NotificationBanners {
  private static let chrome: Set<String> = [
    "关闭", "close", "选项", "options", "清除", "clear", "clear all", "全部清除", "更多", "more",
  ]

  // Prefer explicit cards over their wrappers. Never treat an entire history list as one banner.
  static func parse(_ nodes: [PromptNode], knownApps: Set<String>) -> [SystemNotificationItem] {
    let explicit = nodes.indices.filter {
      ["AXNotificationCenterBanner", "AXNotificationCenterAlert"].contains(nodes[$0].subrole)
    }
    let roots =
      explicit.isEmpty
      ? nodes.indices.filter {
        nodes[$0].role == "AXGroup" && nodes[$0].parent == 0
      } : explicit
    var owners = [Int: Int]()
    var parts = [Int: [String]]()
    var descriptions = [Int: String]()
    for (index, node) in nodes.enumerated() {
      guard let root = roots.contains(index) ? index : node.parent.flatMap({ owners[$0] }) else {
        continue
      }
      owners[index] = root
      let text = PromptText.sanitize(node.label)
      guard !text.isEmpty, !chrome.contains(text.lowercased()) else { continue }
      if node.role == "AXStaticText" {
        parts[root, default: []].append(text)
      } else if index == root || node.role == "AXImage" {
        descriptions[root] = text
      }
    }
    return roots.compactMap { root in
      var fields = parts[root] ?? []
      if let description = descriptions[root],
        fields.isEmpty
          || knownApps.contains(description.lowercased()) && fields.first != description
      {
        fields.insert(description, at: 0)
      }
      if fields.count == 1, let label = fields.first {
        let tokens = label.split(maxSplits: 2, whereSeparator: { $0 == "," || $0 == "，" })
          .map { $0.trimmingCharacters(in: .whitespaces) }
        if let first = tokens.first, knownApps.contains(first.lowercased()) { fields = tokens }
      }
      guard let first = fields.first else { return nil }
      // Only a recognized application name may cross the apps-only privacy boundary.
      let app = knownApps.contains(first.lowercased()) ? fields.removeFirst() : nil
      guard !explicit.isEmpty || (app != nil && !fields.isEmpty) else { return nil }
      let body = fields.dropFirst().joined(separator: " ")
      return SystemNotificationItem(
        app: app, title: fields.first, summary: body.isEmpty ? nil : body)
    }
  }

  static func read(pid: pid_t, knownApps: Set<String>, active: () -> Bool)
    -> [SystemNotificationItem]?
  {
    guard AXIsProcessTrusted(), active() else { return nil }
    let reader = AXReader()
    let root = AXUIElementCreateApplication(pid)
    var windows: CFArray?
    guard reader.budget(root) else { return nil }
    let resultCode = AXUIElementCopyAttributeValues(
      root, kAXWindowsAttribute as CFString, 0, 16, &windows)
    if resultCode == .noValue { return [] }
    guard resultCode == .success, let list = windows as? [AXUIElement] else { return nil }
    let keys =
      [
        kAXRoleAttribute, kAXSubroleAttribute, kAXValueAttribute, kAXDescriptionAttribute,
        kAXTitleAttribute, "AXHidden", kAXMinimizedAttribute, "AXVisible",
      ] as CFArray
    var result = [SystemNotificationItem]()
    for window in list {
      var queue: [(AXUIElement, Int?, Int)] = [(window, nil, 0)]
      var nodes = [PromptNode]()
      var cursor = 0
      while cursor < queue.count {
        let (element, parent, depth) = queue[cursor]
        cursor += 1
        guard active(), reader.budget(element) else { return nil }
        var array: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, keys, [], &array) == .success,
          let values = array as? [Any], values.count == 8, let role = values[0] as? String,
          values[5] as? Bool != true, values[6] as? Bool != true, values[7] as? Bool != false
        else { continue }
        let label = values[2...4].compactMap { $0 as? String }.first { !$0.isEmpty } ?? ""
        nodes.append(
          PromptNode(
            role: role, parent: parent, subrole: values[1] as? String ?? "",
            label: String(label.prefix(1024))))
        if depth < 12 && role != kAXStaticTextRole && role != kAXButtonRole {
          queue += reader.children(element, kAXChildrenAttribute, limit: 240 - queue.count)
            .map { ($0, nodes.count - 1, depth + 1) }
        }
      }
      result += parse(nodes, knownApps: knownApps)
    }
    return result
  }
}

public final class SystemNotificationMonitor {
  private let worker = DispatchQueue(label: "dev.agentcurtain.notification-scan", qos: .utility)
  private var session = NotificationSession()
  public var totalCount: Int { session.total }
  private var next: TimeInterval = 0
  private var scan: HUDScan?
  private var lastMode = NotificationHUDMode.count

  public init() {}

  public func update(visible: Bool, suspended: Bool, mode: NotificationHUDMode)
    -> [SystemNotificationItem]
  {
    let now = ProcessInfo.processInfo.systemUptime
    if !visible || suspended || mode == .off || mode != lastMode {
      scan?.cancel()
      scan = nil
      next = 0
      if !visible || mode != lastMode { session.update(visible: visible, mode: mode) }
      lastMode = mode
      if !visible || suspended || mode == .off { return [] }
    }
    if scan == nil && now >= next {
      next = now + 1.2
      let apps = NSWorkspace.shared.runningApplications
      if let pid = apps.first(where: { $0.bundleIdentifier == "com.apple.notificationcenterui" })?
        .processIdentifier
      {
        let names = Set(apps.compactMap { $0.localizedName?.lowercased() })
        let item = HUDScan()
        scan = item
        worker.async {
          let banners = NotificationBanners.read(
            pid: pid, knownApps: names, active: { item.active })
          guard item.active else { return }
          DispatchQueue.main.async {
            guard self.scan === item else { return }
            self.scan = nil
            if let banners { self.session.ingest(banners, now: now, mode: mode) }
          }
        }
      }
    }
    return session.items(now: now)
  }
}
