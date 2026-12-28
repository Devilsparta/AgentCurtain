import AppKit
import ApplicationServices

struct NotificationDelivery: Equatable {
  let bundleID: String
  let uuid: String

  // Ignore the rest of the record, including category, request identifier and any payload.
  private static let record = try! NSRegularExpression(
    pattern:
      #"Presenting <NotificationRecord app:"([A-Za-z0-9_.-]+)"[^\r\n]*?\buuid:"([A-Fa-f0-9]{8}(?:-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{4}-[A-Fa-f0-9]{12})?)""#
  )

  static func parse(_ line: String) -> Self? {
    guard let match = record.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
      let bundle = Range(match.range(at: 1), in: line), let id = Range(match.range(at: 2), in: line)
    else { return nil }
    return Self(bundleID: String(line[bundle]), uuid: line[id].lowercased())
  }
}

// Identity is only for correlation within the current curtain. Never include it in IPC.
struct NotificationBanner: Equatable {
  let item: SystemNotificationItem
  var uuid: String? = nil
}

struct NotificationSession {
  private enum Source { case banner, delivery, paired }
  private struct Entry {
    let time: TimeInterval
    let appKey: Int?
    var uuid: String?
    var source: Source
    var item: SystemNotificationItem
  }
  private var records = [Entry]()
  private var visibleBanners = Set<Int>()
  private var deliveries = Set<String>()
  private(set) var total = 0

  mutating func update(visible: Bool, mode: NotificationHUDMode) {
    if !visible || mode == .off {
      self = Self()
    } else {
      for i in records.indices { records[i].item = records[i].item.filtered(mode) }
    }
  }

  mutating func ingest(
    _ delivery: NotificationDelivery, appName: String, now: TimeInterval, mode: NotificationHUDMode
  ) {
    guard mode != .off, deliveries.insert(delivery.uuid).inserted else { return }
    add(
      SystemNotificationItem(app: appName, title: nil, summary: nil),
      source: .delivery, uuid: delivery.uuid, now: now, mode: mode)
  }

  mutating func ingest(
    _ banners: [NotificationBanner], now: TimeInterval, mode: NotificationHUDMode
  ) {
    guard mode != .off else { return }
    var seen = Set<Int>()
    for banner in banners {
      let item = banner.item
      var hash = Hasher()
      hash.combine(item.app)
      hash.combine(item.title)
      hash.combine(item.summary)
      let id = banner.uuid?.hashValue ?? hash.finalize()
      if seen.insert(id).inserted && !visibleBanners.contains(id) {
        add(item, source: .banner, uuid: banner.uuid, now: now, mode: mode)
      }
    }
    visibleBanners = seen
  }

  private mutating func add(
    _ item: SystemNotificationItem, source: Source, uuid: String?, now: TimeInterval,
    mode: NotificationHUDMode
  ) {
    // Only pair opposite sources, once each. Two same-app deliveries are distinct.
    let key = item.app?.lowercased().filter { !$0.isWhitespace }.hashValue
    let other: Source = source == .banner ? .delivery : .banner
    // usernoted can abbreviate the AX identifier to its first eight characters.
    // Localized names may differ between Launch Services and the native banner.
    let exact = uuid.flatMap { id in
      records.firstIndex {
        guard let existing = $0.uuid else { return false }
        return id.hasPrefix(existing) || existing.hasPrefix(id)
      }
    }
    let nearby = records.firstIndex {
      $0.source == other && key != nil && $0.appKey == key && abs(now - $0.time) <= 3
        && (uuid == nil || $0.uuid == nil)
    }
    if let index = exact ?? nearby {
      let old = records[index]
      guard old.source == other else { return }
      let banner = source == .banner ? item : old.item
      let delivery = source == .delivery ? item : old.item
      records[index].source = .paired
      records[index].uuid = old.uuid ?? uuid
      records[index].item = SystemNotificationItem(
        app: delivery.app ?? banner.app, title: banner.title, summary: banner.summary
      ).filtered(mode)
      return
    }
    total += 1
    records.insert(
      Entry(time: now, appKey: key, uuid: uuid, source: source, item: item.filtered(mode)), at: 0)
    if records.count > 50 { records.removeLast() }
  }

  func items(now: TimeInterval) -> [SystemNotificationItem] {
    records.map {
      var item = $0.item
      item.age_seconds = max(0, Int(now - $0.time))
      return item
    }
  }
}

/// A single current-user stream. The worker owns only the read end, never the monitor.
/// Closing the session invalidates already queued callbacks before terminating the child.
private final class DeliveryStream {
  private let process = Process()
  var running: Bool { process.isRunning }

  init?(_ deliver: @escaping (DeliveryStream, NotificationDelivery) -> Void) {
    let pipe = Pipe()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
    process.arguments = [
      "stream", "--style", "compact", "--level", "info", "--user", String(geteuid()),
      "--predicate",
      #"process == "usernoted" AND eventMessage CONTAINS "Presenting <NotificationRecord""#,
    ]
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    do { try process.run() } catch { return nil }
    let reader = pipe.fileHandleForReading
    DispatchQueue.global(qos: .utility).async { [weak self] in
      defer { try? reader.close() }
      var line = Data()
      while self != nil {
        let bytes = reader.availableData
        if bytes.isEmpty { break }
        for byte in bytes {
          if byte == 10 {
            if let record = NotificationDelivery.parse(String(decoding: line, as: UTF8.self)) {
              DispatchQueue.main.async { [weak self] in
                if let self { deliver(self, record) }
              }
            }
            line.removeAll(keepingCapacity: true)
          } else if line.count < 4096 {
            line.append(byte)
          }
        }
      }
    }
  }

  deinit { if process.isRunning { process.terminate() } }
}

enum NotificationBanners {
  private static let chrome: Set<String> = [
    "关闭", "close", "选项", "options", "清除", "clear", "clear all", "全部清除", "更多", "more",
  ]

  // Prefer explicit cards over their wrappers. Never treat an entire history list as one banner.
  static func parse(_ nodes: [PromptNode], knownApps: Set<String>) -> [NotificationBanner] {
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
      let id = UUID(uuidString: nodes[root].identity)?.uuidString.lowercased()
      return NotificationBanner(
        item: SystemNotificationItem(
          app: app, title: fields.first, summary: body.isEmpty ? nil : body),
        uuid: id)
    }
  }

  static func read(pid: pid_t, knownApps: Set<String>, active: () -> Bool)
    -> [NotificationBanner]?
  {
    guard AXIsProcessTrusted(), active() else { return nil }
    let reader = AXReader(budgetNanos: 80_000_000, callTimeout: 0.015)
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
        kAXTitleAttribute, "AXHidden", kAXMinimizedAttribute, "AXVisible", kAXIdentifierAttribute,
      ] as CFArray
    var result = [NotificationBanner]()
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
          let values = array as? [Any], values.count == 9, let role = values[0] as? String,
          values[5] as? Bool != true, values[6] as? Bool != true, values[7] as? Bool != false
        else { continue }
        let label = values[2...4].compactMap { $0 as? String }.first { !$0.isEmpty } ?? ""
        nodes.append(
          PromptNode(
            role: role, parent: parent, subrole: values[1] as? String ?? "",
            label: String(label.prefix(1024)), identity: values[8] as? String ?? ""))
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

  private var stream: DeliveryStream?
  private var retryAfter = 0.0
  private var appNames = [String: String]()

  public init() {}

  public func stop() {
    scan?.cancel()
    scan = nil
    stream = nil
    retryAfter = 0
    next = 0
    appNames.removeAll()
    session = NotificationSession()
  }

  private func observeDeliveries(now: TimeInterval) {
    guard stream?.running != true, now >= retryAfter else { return }
    retryAfter = now + 10
    stream = DeliveryStream { [weak self] source, delivery in
      guard let self, self.stream === source else { return }
      let name = self.appName(for: delivery.bundleID)
      self.session.ingest(
        delivery, appName: name, now: ProcessInfo.processInfo.systemUptime,
        mode: self.lastMode)
    }
  }

  private func appName(for bundleID: String) -> String {
    if let name = appNames[bundleID] { return name }
    var name =
      NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
      .map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID
    if name.lowercased().hasSuffix(".app") { name.removeLast(4) }
    appNames[bundleID] = name
    return name
  }

  public func update(visible: Bool, suspended: Bool, mode: NotificationHUDMode)
    -> [SystemNotificationItem]
  {
    let now = ProcessInfo.processInfo.systemUptime
    guard visible && mode != .off else {
      stop()
      lastMode = mode
      return []
    }
    if suspended || mode != lastMode {
      scan?.cancel()
      scan = nil
      next = 0
      if mode != lastMode { session.update(visible: true, mode: mode) }
      lastMode = mode
      if suspended {
        stream = nil
        retryAfter = 0
        return []
      }
    }
    observeDeliveries(now: now)
    if scan == nil && now >= next {
      next = now + 1.2
      let apps = NSWorkspace.shared.runningApplications
      if let pid = apps.first(where: { $0.bundleIdentifier == "com.apple.notificationcenterui" })?
        .processIdentifier
      {
        let names = Set(apps.compactMap { $0.localizedName?.lowercased() }).union(
          appNames.values.map { $0.lowercased() })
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
