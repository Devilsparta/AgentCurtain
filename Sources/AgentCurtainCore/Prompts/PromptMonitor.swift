import AppKit
import ApplicationServices

private struct App {
  let pid: pid_t
  let name: String
  let bundle: String
  let regular: Bool
  var priority: Bool {
    [
      "antigravity", "chatgpt", "codex", "claude", "cursor", "windsurf", "grok", "doubao", "豆包",
      "workbuddy", "terminal", "iterm", "warp", "ghostty", "wezterm", "google chrome", "arc",
      "safari",
      "brave browser",
    ].contains(where: name.lowercased().contains)
  }
}

private func onScreenWindows(_ apps: [pid_t: App]) -> [PromptWindow] {
  guard
    let list = CGWindowListCopyWindowInfo(
      [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
      as? [[String: Any]]
  else { return [] }
  return list.compactMap { row in
    guard let id = row[kCGWindowNumber as String] as? UInt32,
      let pid = row[kCGWindowOwnerPID as String] as? Int32,
      let rect = row[kCGWindowBounds as String] as? [String: Any],
      let frame = CGRect(dictionaryRepresentation: rect as CFDictionary)
    else { return nil }
    let owner = row[kCGWindowOwnerName as String] as? String ?? apps[pid]?.name ?? ""
    let window = PromptWindow(
      id: id, pid: pid, owner: owner, bundle: apps[pid]?.bundle ?? "",
      title: row[kCGWindowName as String] as? String ?? "", frame: frame,
      layer: row[kCGWindowLayer as String] as? Int ?? 0,
      visible: row[kCGWindowIsOnscreen as String] as? Bool ?? true,
      alpha: row[kCGWindowAlpha as String] as? Double ?? 1)
    return window.eligible(excluding: getpid()) ? window : nil
  }
}

private struct AXReader {
  let deadline = Lid.uptime + 25_000_000
  func budget(_ element: AXUIElement) -> Bool {
    let now = Lid.uptime
    guard now + 250_000 < deadline else { return false }
    let timeout = min(Float(deadline - now) / 1_000_000_000, 0.004)
    return AXUIElementSetMessagingTimeout(element, timeout) == .success
  }
  func children(_ element: AXUIElement, _ key: String, limit: Int) -> [AXUIElement] {
    var values: CFArray?
    guard limit > 0, budget(element),
      AXUIElementCopyAttributeValues(element, key as CFString, 0, limit, &values) == .success
    else { return [] }
    return values as? [AXUIElement] ?? []
  }

  func scan(_ app: App, windows: [PromptWindow]) -> [PromptTree] {
    let root = AXUIElementCreateApplication(app.pid)
    let list = children(root, kAXWindowsAttribute, limit: 32)
    var remaining = windows
    var trees = [PromptTree]()
    let keys =
      [
        kAXRoleAttribute, kAXSubroleAttribute, kAXModalAttribute, kAXEnabledAttribute,
        kAXTitleAttribute, kAXDescriptionAttribute, kAXIdentifierAttribute, kAXPositionAttribute,
        kAXMinimizedAttribute, "AXHidden",
      ] as CFArray
    for window in list {
      guard !remaining.isEmpty, Lid.uptime < deadline else { break }
      var queue: [(AXUIElement, Int?, Int)] = [(window, nil, 0)]
      var cursor = 0
      var nodes = [PromptNode]()
      var match: Int?
      while cursor < queue.count {
        let (element, parent, depth) = queue[cursor]
        cursor += 1
        guard budget(element) else {
          if depth == 0 { break }
          continue
        }
        var attributes: CFArray?
        guard AXUIElementCopyMultipleAttributeValues(element, keys, [], &attributes) == .success,
          let values = attributes as? [Any], values.count == 10, let role = values[0] as? String,
          (values[9] as? Bool) != true
        else {
          if depth == 0 { break }
          continue
        }
        if depth == 0 {
          guard values[8] as? Bool != true else { break }
          if CFGetTypeID(values[7] as CFTypeRef) == AXValueGetTypeID() {
            var point = CGPoint.zero
            if AXValueGetValue(values[7] as! AXValue, .cgPoint, &point) {
              match = remaining.firstIndex {
                abs($0.frame.minX - point.x) < 3 && abs($0.frame.minY - point.y) < 3
              }
            }
          }
          if match == nil, remaining.count == 1 { match = 0 }
          guard match != nil else { break }
        }
        var label = values[4] as? String ?? ""
        if label.isEmpty { label = values[5] as? String ?? "" }
        if role == kAXStaticTextRole, label.isEmpty, budget(element) {
          var value: CFTypeRef?
          if AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value)
            == .success
          {
            label = value as? String ?? ""
          }
        }
        let node = PromptNode(
          role: role, parent: parent, subrole: values[1] as? String ?? "",
          modal: values[2] as? Bool == true, enabled: values[3] as? Bool == true,
          label: String(label.prefix(1024)), identity: values[6] as? String ?? "")
        nodes.append(node)
        if node.dialog { break }
        if depth < 7 && role != kAXButtonRole && role != kAXStaticTextRole {
          let descendants = children(element, kAXChildrenAttribute, limit: 240 - queue.count)
          queue += descendants.map { ($0, nodes.count - 1, depth + 1) }
        }
      }
      if let match { trees.append(PromptTree(window: remaining.remove(at: match), nodes: nodes)) }
    }
    return trees
  }
}

/// Called from the main run loop. AX IPC is isolated from the main-thread watchdog.
/// Discard completions across curtain transitions, including late detailed results.
public final class PromptMonitor {
  private let worker = DispatchQueue(label: "dev.agentcurtain.prompt-scan", qos: .utility)
  private var detector: BlockingPromptDetector?
  private var token = UUID()
  private final class Scan {
    private let lock = NSLock()
    private var cancelled = false
    func cancel() { lock.withLock { cancelled = true } }
    var active: Bool { lock.withLock { !cancelled } }
  }
  private var scan: Scan?
  private var busy = false
  private var next = 0.0
  private var paused = false
  private var observed = 0.0
  private var findings = [BlockingPrompt]()
  private var lastMode = PromptHUDMode.redacted
  public init() {}

  public func update(visible: Bool, suspended: Bool, mode: PromptHUDMode) -> [BlockingPrompt] {
    let now = ProcessInfo.processInfo.systemUptime
    if !visible || suspended || mode != lastMode {
      if !paused || lastMode != mode || (!visible && detector != nil) {
        scan?.cancel()
        token = UUID()
        busy = false
        next = 0
        findings.removeAll()
        if !visible { detector = nil }
        lastMode = mode
      }
      paused = !visible || suspended
      if paused { return [] }
    }
    paused = false
    if !busy && now >= next {
      let apps = NSWorkspace.shared.runningApplications.map {
        App(
          pid: $0.processIdentifier, name: $0.localizedName ?? "",
          bundle: $0.bundleIdentifier ?? "",
          regular: $0.activationPolicy == .regular)
      }
      let byID = Dictionary(apps.map { ($0.pid, $0) }, uniquingKeysWith: { a, _ in a })
      let windows = onScreenWindows(byID)
      let initial = detector == nil
      if initial { detector = BlockingPromptDetector(baseline: Set(windows.map(\.id))) }
      let current = token
      next = now + 2
      busy = true
      let item = Scan()
      scan = item
      worker.async {
        var trees = [PromptTree]()
        if AXIsProcessTrusted() {
          let grouped = Dictionary(grouping: windows.filter { $0.system == nil }, by: \.pid)
          let candidates = apps.filter {
            $0.regular && $0.pid != getpid() && grouped[$0.pid] != nil
          }
          for app in candidates.sorted(by: { $0.priority && !$1.priority }) {
            guard item.active else { break }
            guard let targets = grouped[app.pid] else { continue }
            trees += AXReader().scan(app, windows: targets)
          }
        }
        let scanned = trees
        DispatchQueue.main.async {
          guard self.token == current else { return }
          self.findings =
            self.detector?.detect(
              windows: windows, trees: scanned, now: now,
              initial: initial, mode: mode) ?? []
          self.observed = now
          self.busy = false
        }
      }
    }
    return findings.map {
      var item = $0.filtered(mode)
      item.waiting_seconds += max(0, Int(now - observed))
      return item
    }
  }
}
