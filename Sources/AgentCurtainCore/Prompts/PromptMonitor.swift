import AppKit
import ApplicationServices
import SQLite3

private struct App {
  let pid: pid_t
  let name: String
  let bundle: String
  let regular: Bool
  var deepAgent: Bool {
    let host = (name + " " + bundle).lowercased()
    return [
      "antigravity", "chatgpt", "codex", "claude", "cursor", "windsurf",
      "workbuddy", "doubao", "豆包",
    ].contains(where: host.contains)
  }
  var priority: Bool {
    deepAgent
      || [
        "grok", "terminal", "iterm", "warp", "ghostty", "wezterm", "google chrome", "arc",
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

struct AXReader {
  let deadline: UInt64
  let callTimeout: Float
  init(deepAgent: Bool = false) {
    self.init(budgetNanos: deepAgent ? 45_000_000 : 25_000_000, callTimeout: 0.004)
  }
  init(budgetNanos: UInt64, callTimeout: Float) {
    deadline = Lid.uptime + budgetNanos
    self.callTimeout = callTimeout
  }
  func budget(_ element: AXUIElement) -> Bool {
    let now = Lid.uptime
    guard now + 250_000 < deadline else { return false }
    let timeout = min(Float(deadline - now) / 1_000_000_000, callTimeout)
    return AXUIElementSetMessagingTimeout(element, timeout) == .success
  }
  func children(_ element: AXUIElement, _ key: String, limit: Int) -> [AXUIElement] {
    var values: CFArray?
    guard limit > 0, budget(element),
      AXUIElementCopyAttributeValues(element, key as CFString, 0, limit, &values) == .success
    else { return [] }
    return values as? [AXUIElement] ?? []
  }

  fileprivate func scan(_ app: App, windows: [PromptWindow]) -> [PromptTree] {
    let maxDepth = app.deepAgent ? 36 : 7
    let maxNodes = app.deepAgent ? 3600 : 240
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
        if depth < maxDepth && role != kAXButtonRole && role != kAXStaticTextRole {
          let descendants = children(element, kAXChildrenAttribute, limit: maxNodes - queue.count)
          queue += descendants.map { ($0, nodes.count - 1, depth + 1) }
        }
      }
      if let match { trees.append(PromptTree(window: remaining.remove(at: match), nodes: nodes)) }
    }
    return trees
  }
}

final class HUDScan {
  private let lock = NSLock()
  private var cancelled = false
  func cancel() { lock.withLock { cancelled = true } }
  var active: Bool { lock.withLock { !cancelled } }
}

/// Called from the main run loop. AX IPC is isolated from the main-thread watchdog.
/// Discard completions across curtain transitions, including late detailed results.
public final class PromptMonitor {
  private let worker = DispatchQueue(
    label: "dev.agentcurtain.prompt-scan", qos: .utility, autoreleaseFrequency: .workItem)
  private var detector: BlockingPromptDetector?
  private var token = UUID()
  private var scan: HUDScan?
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
      let snapshot = detector ?? BlockingPromptDetector(baseline: Set(windows.map(\.id)))
      let current = token
      next = now + 2
      busy = true
      let item = HUDScan()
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
            trees += AXReader(deepAgent: app.deepAgent).scan(app, windows: targets)
          }
        }
        guard item.active else { return }
        let external = AgentWaitingScanner().scan(mode: mode, active: { item.active })
        guard item.active else { return }
        var engine = snapshot
        let findings = engine.detect(
          windows: windows, trees: trees, now: now, initial: initial, mode: mode, external: external
        )
        let updated = engine
        DispatchQueue.main.async {
          guard self.token == current else { return }
          self.detector = updated
          self.findings = findings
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

/// Only explicit waiting states and question fields leave this worker. Never surface raw log lines.
struct AgentWaitingScanner {
  struct Candidate {
    let id: String
    let app: String
    let kind = "agent_waiting"
    let summary: String
  }
  private typealias Record = [String: Any]
  private static let fallback = "Waiting for confirmation or answer"
  let home: URL
  init(home: URL = FileManager.default.homeDirectoryForCurrentUser) { self.home = home }

  func scan(mode: PromptHUDMode = .detailed, now: Date = Date(), active: () -> Bool = { true })
    -> [Candidate]
  {
    var found = [Candidate]()
    let detailed = mode == .detailed
    let deadline = Lid.uptime + 180_000_000
    func available() -> Bool { active() && Lid.uptime < deadline }

    let sessions = home.appendingPathComponent(".claude/sessions")
    guard available() else { return [] }
    for file in files(sessions, suffix: ".json", limit: 64) {
      guard available() else { return found }
      guard let data = read(file, limit: 65536, whole: true),
        let row = try? JSONSerialization.jsonObject(with: data) as? Record,
        row["status"] as? String == "waiting", let pid = row["pid"] as? Int32, pid > 0,
        kill(pid, 0) == 0 || errno == EPERM,
        let id = (row["sessionId"] ?? row["session_id"]) as? String, !id.isEmpty
      else { continue }
      found.append(Candidate(id: "claude:" + id, app: "Claude Code", summary: Self.fallback))
    }

    let base = home.appendingPathComponent(".gemini/antigravity")
    guard available() else { return found }
    for id in conversations(base.appendingPathComponent("conversation_summaries.db")) {
      guard available() else { return found }
      guard !id.isEmpty, id != ".", id != "..", !id.contains("/") else { continue }
      let file = base.appendingPathComponent("brain/\(id)/.system_generated/logs/transcript.jsonl")
      if let data = read(file, limit: 65536), let summary = antigravity(data, detailed: detailed) {
        found.append(Candidate(id: "antigravity:" + id, app: "Antigravity", summary: summary))
      }
    }

    let root = home.appendingPathComponent(".codex/sessions")
    let calendar = Calendar(identifier: .gregorian)
    let today = calendar.dateComponents([.year, .month, .day], from: now)
    let current = String(format: "%04d/%02d/%02d", today.year!, today.month!, today.day!)
    var days = [root.appendingPathComponent(current)]
    // Sessions can continue after midnight. Bound the archive walk independently of file size.
    for year in directories(root).prefix(3) {
      for month in directories(year) {
        for day in directories(month)
        where day.pathComponents.suffix(3).joined(separator: "/") != current {
          guard available(), days.count < 96 else { break }
          days.append(day)
        }
        if days.count >= 96 || !available() { break }
      }
      if days.count >= 96 || !available() { break }
    }
    var remaining = 32
    for day in days {
      guard remaining > 0, available() else { break }
      for file in files(day, suffix: ".jsonl", limit: 128)
      where file.lastPathComponent.hasPrefix("rollout-") {
        guard remaining > 0, available() else { return found }
        if day != days[0] {
          guard
            let date = try? file.resourceValues(forKeys: [.contentModificationDateKey])
              .contentModificationDate,
            now.timeIntervalSince(date) <= 1800
          else { continue }
        }
        remaining -= 1
        if let data = read(file, limit: 131072), let summary = codex(data, detailed: detailed) {
          found.append(
            Candidate(
              id: "codex:" + file.deletingPathExtension().lastPathComponent,
              app: "Codex", summary: summary))
        }
      }
    }
    return found
  }

  private func files(_ dir: URL, suffix: String, limit: Int) -> [URL] {
    guard
      let entries = FileManager.default.enumerator(
        at: dir, includingPropertiesForKeys: [],
        options: [.skipsHiddenFiles, .skipsSubdirectoryDescendants])
    else { return [] }
    return entries.prefix(limit).compactMap { $0 as? URL }
      .filter { $0.lastPathComponent.hasSuffix(suffix) }
      .sorted { $0.lastPathComponent > $1.lastPathComponent }
  }

  private func directories(_ dir: URL) -> [URL] {
    files(dir, suffix: "", limit: 40).filter { Int($0.lastPathComponent) != nil }
  }

  private func read(_ url: URL, limit: Int, whole: Bool = false) -> Data? {
    let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
    guard fd >= 0 else { return nil }
    let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? file.close() }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
      !whole || info.st_size <= limit
    else { return nil }
    let offset = max(0, info.st_size - off_t(limit))
    do {
      try file.seek(toOffset: UInt64(offset))
      guard let bytes = try file.read(upToCount: limit) else { return nil }
      return bytes
    } catch { return nil }
  }

  private func records(_ data: Data) -> [Record] {
    data.split(separator: 10).suffix(1024).compactMap {
      try? JSONSerialization.jsonObject(with: $0) as? Record
    }
  }

  private func question(_ input: Any?, detailed: Bool) -> String {
    guard detailed else { return Self.fallback }
    var args = input as? Record
    if let json = input as? String {
      args = try? JSONSerialization.jsonObject(with: Data(json.utf8)) as? Record
    }
    guard let args else { return Self.fallback }
    let questions = (args["questions"] ?? args["Questions"]) as? [Record] ?? []
    for row in questions + [args] {
      for key in ["question", "Question", "prompt", "title"] {
        if let value = row[key] as? String {
          let result = PromptText.sanitize(value)
          if !result.isEmpty { return result }
        }
      }
    }
    return Self.fallback
  }

  private func codex(_ data: Data, detailed: Bool) -> String? {
    var pending = [(id: String, summary: String)]()
    for record in records(data) {
      guard let payload = record["payload"] as? Record, let type = payload["type"] as? String else {
        continue
      }
      if record["type"] as? String == "event_msg",
        ["task_complete", "turn_aborted", "task_started", "user_message"].contains(type)
      {
        pending.removeAll()
      }
      guard record["type"] as? String == "response_item" else { continue }
      let id = payload["call_id"] as? String ?? ""
      switch type {
      case "function_call", "custom_tool_call":
        guard let name = payload["name"] as? String,
          ["request_user_input", "request_user_input_async"].contains(name)
        else { continue }
        pending.append((id, question(payload["arguments"] ?? payload["input"], detailed: detailed)))
      case "function_call_output", "custom_tool_call_output":
        pending.removeAll { $0.id == id }
      default: break
      }
    }
    return pending.last?.summary
  }

  private func antigravity(_ data: Data, detailed: Bool) -> String? {
    var replies = 0
    for row in records(data).reversed() {
      let type = (row["type"] ?? row["stepType"] ?? row["step_type"]) as? String ?? ""
      if type.hasSuffix("USER_INPUT") || type.hasSuffix("ERROR_MESSAGE") { return nil }
      if type.hasSuffix("GENERIC") { replies += 1 }
      guard type.hasSuffix("PLANNER_RESPONSE") else { continue }
      let planner = (row["plannerResponse"] ?? row["planner_response"]) as? Record ?? row
      let calls =
        (planner["toolCalls"] ?? planner["tool_calls"] ?? planner["tools"]) as? [Record] ?? []
      for (index, call) in calls.enumerated() where index >= replies {
        let tool = call["function"] as? Record ?? call
        guard (tool["name"] ?? tool["toolName"] ?? tool["tool_name"]) as? String == "ask_question"
        else { continue }
        return question(tool["args"] ?? tool["arguments"] ?? tool["input"], detailed: detailed)
      }
      return nil
    }
    return nil
  }

  private func conversations(_ url: URL) -> [String] {
    let fm = FileManager.default
    var info = stat()
    guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_size >= 100 else {
      return []
    }
    // A read-only connection can still create shared-memory sidecars in WAL mode.
    // Keep those files, including any WAL recovery, confined to the private snapshot.
    let wal = URL(fileURLWithPath: url.path + "-wal")
    let header = try? FileHandle(forReadingFrom: url)
    let walMode = (try? header?.read(upToCount: 20))?.last == 2
    try? header?.close()
    if !walMode && !fm.fileExists(atPath: wal.path) {
      let (code, ids) = query(url)
      if code != SQLITE_BUSY && code != SQLITE_LOCKED { return ids }
    }
    guard info.st_size <= 64 * 1024 * 1024 else { return [] }
    let temp = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      try fm.createDirectory(
        at: temp, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
      defer { try? fm.removeItem(at: temp) }
      let copy = temp.appendingPathComponent(url.lastPathComponent)
      try fm.copyItem(at: url, to: copy)
      if lstat(wal.path, &info) == 0 {
        guard info.st_mode & S_IFMT == S_IFREG, info.st_size <= 32 * 1024 * 1024 else { return [] }
        try fm.copyItem(at: wal, to: temp.appendingPathComponent(wal.lastPathComponent))
      }
      return query(copy).1
    } catch { return [] }
  }

  private func query(_ url: URL) -> (Int32, [String]) {
    var db: OpaquePointer?
    let rc = sqlite3_open_v2(
      url.absoluteString + "?mode=ro", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)
    defer { sqlite3_close(db) }
    guard rc == SQLITE_OK else { return (rc, []) }
    sqlite3_busy_timeout(db, 5)
    var deadline = Lid.uptime + 15_000_000
    return withUnsafeMutablePointer(to: &deadline) { pointer in
      sqlite3_progress_handler(
        db, 1000,
        { context in
          guard let context else { return 1 }
          return Lid.uptime >= context.load(as: UInt64.self) ? 1 : 0
        }, pointer)
      defer { sqlite3_progress_handler(db, 0, nil, nil) }
      let sql = """
        SELECT conversation_id FROM conversation_summaries
        WHERE parent_conversation_id = '' AND nesting_depth = 0 AND killed = 0
          AND (not_fully_idle != 0 OR status = 'CASCADE_RUN_STATUS_RUNNING') LIMIT 16
        """
      var statement: OpaquePointer?
      let result = sqlite3_prepare_v2(db, sql, -1, &statement, nil)
      defer { sqlite3_finalize(statement) }
      guard result == SQLITE_OK else { return (result, []) }
      var ids = [String]()
      while true {
        let step = sqlite3_step(statement)
        if step == SQLITE_DONE { return (SQLITE_OK, ids) }
        guard step == SQLITE_ROW else { return (step, []) }
        if let text = sqlite3_column_text(statement, 0) { ids.append(String(cString: text)) }
      }
    }
  }
}
