import Foundation

public enum PromptHUDMode: String, Codable, CaseIterable { case redacted, detailed, off }
public enum PromptHUDStyle: String, Codable, CaseIterable {
  case pill, mono, ambient
  public init?(argument: String) {
    self.init(rawValue: ["a": "pill", "b": "mono", "c": "ambient"][argument] ?? argument)
  }
}
public enum PromptHUDPosition: String, Codable, CaseIterable {
  case topRight = "top-right"
  case topCenter = "top-center"
  case topLeft = "top-left"
  case bottomLeft = "bottom-left"
}

public struct BlockingPrompt: Codable, Equatable {
  public let app: String?
  public let kind: String
  public var waiting_seconds: Int
  public let summary: String?

  public func filtered(_ mode: PromptHUDMode) -> Self {
    guard mode != .detailed else { return self }
    return Self(app: nil, kind: kind, waiting_seconds: waiting_seconds, summary: nil)
  }
}

public enum PromptText {
  private static let secrets = try! NSRegularExpression(
    pattern:
      #"(?i)Bearer\s+\S+|(?:api[_-]?key|token|password|secret)\s*[:=]\s*(?:Bearer\s+)?\S+|sk-[a-z0-9_-]{12,}|gh[pousr]_[a-z0-9]{16,}|AIza[0-9a-z_-]{20,}"#
  )
  public static func sanitize(_ raw: String) -> String {
    let normalized = raw.unicodeScalars.filter {
      $0.properties.isWhitespace || !CharacterSet.controlCharacters.contains($0)
    }
    let line = String(String.UnicodeScalarView(normalized)).split(whereSeparator: \.isWhitespace)
      .joined(separator: " ")
    let result = secrets.stringByReplacingMatches(
      in: line, range: NSRange(line.startIndex..., in: line),
      withTemplate: "[REDACTED]")
    return String(result.prefix(140))
  }
}

struct PromptWindow {
  var id: UInt32
  var pid: Int32
  var owner: String
  var bundle = ""
  var title = ""
  var frame = CGRect(x: 0, y: 0, width: 420, height: 180)
  var layer = 0
  var visible = true
  var alpha = 1.0

  func eligible(excluding ownPID: Int32) -> Bool {
    pid != ownPID && visible && alpha > 0 && frame.width >= 120 && frame.height >= 60
  }

  var system: (app: String, kind: String, fallback: String)? {
    func matches(_ name: String) -> Bool { owner == name || bundle == "com.apple." + name }
    if matches("SecurityAgent") {
      return ("macOS Security", "system_security", "macOS Security / Admin Authorization Prompt")
    }
    if matches("UserNotificationCenter") {
      return ("macOS", "system_permission", "macOS Permission Prompt")
    }
    if matches("CoreServicesUIAgent") {
      return ("macOS", "system_gatekeeper", "macOS Gatekeeper Prompt")
    }
    if matches("SoftwareUpdateNotificationManager") || bundle.hasPrefix("org.sparkle-project")
      || title.range(
        of:
          #"(?i)\b(software update|update (available|ready)|install update|update now|check for updates)\b|软件更新|发现新版本|立即更新"#,
        options: .regularExpression) != nil
    {
      return (owner, "software_update", "Software Update Prompt")
    }
    return nil
  }
}

// Flattened observations, never live AX references or actionable controls.
struct PromptNode {
  var role: String
  var parent: Int? = nil
  var subrole = ""
  var modal = false
  var enabled = false
  var label = ""
  var identity = ""
  var dialog: Bool {
    modal || ["AXSheet", "AXDialog"].contains(role)
      || ["AXDialog", "AXSystemDialog"].contains(subrole)
  }
}
struct PromptTree {
  var window: PromptWindow
  var nodes: [PromptNode]
}

struct BlockingPromptDetector {
  static let stallThresholdSeconds = 4.0
  private static let positive: Set<String> = [
    "allow", "approve", "run", "accept", "continue", "confirm", "trust", "允许", "批准", "同意", "运行",
    "继续", "确认",
  ]
  private static let negative: Set<String> = [
    "deny", "reject", "cancel", "skip", "block", "dismiss", "拒绝", "取消", "跳过", "阻止",
  ]
  private let baseline: Set<UInt32>
  private let ownPID: Int32
  private var firstSeen = [String: TimeInterval]()
  private var baselineModals = Set<String>()

  init(baseline: Set<UInt32>, ownPID: Int32 = getpid()) {
    self.baseline = baseline
    self.ownPID = ownPID
  }

  mutating func detect(
    windows: [PromptWindow], trees: [PromptTree], now: TimeInterval,
    initial: Bool = false, mode: PromptHUDMode
  ) -> [BlockingPrompt] {
    var next = [String: TimeInterval]()
    var results = [BlockingPrompt]()
    var systemIDs = Set<UInt32>()
    var seenModals = Set<String>()
    func add(
      _ window: PromptWindow, _ key: String, _ kind: String, _ app: String, _ text: String,
      delayed: Bool
    ) {
      let id = "\(window.pid):\(window.id):\(kind):\(key)"
      guard next[id] == nil else { return }
      let start = firstSeen[id] ?? now
      next[id] = start
      let elapsed = max(0, now - start)
      guard !delayed || elapsed >= Self.stallThresholdSeconds else { return }
      results.append(
        BlockingPrompt(
          app: mode == .detailed ? PromptText.sanitize(app) : nil, kind: kind,
          waiting_seconds: Int(elapsed),
          summary: mode == .detailed ? PromptText.sanitize(text) : nil))
    }
    for w in windows where w.eligible(excluding: ownPID) {
      guard let system = w.system else { continue }
      systemIDs.insert(w.id)
      guard !baseline.contains(w.id) || w.layer > 0 else { continue }
      add(
        w, "", system.kind, system.app, w.title.isEmpty ? system.fallback : w.title, delayed: false)
    }
    for tree in trees {
      let w = tree.window
      guard w.eligible(excluding: ownPID), !systemIDs.contains(w.id) else { continue }
      let nodes = tree.nodes
      if let i = nodes.firstIndex(where: \.dialog) {
        let dialog = nodes[i]
        let key = "\(w.id):\(dialog.role):\(dialog.identity):\(i)"
        seenModals.insert(key)
        if initial && baseline.contains(w.id) { baselineModals.insert(key) }
        let label = dialog.label.isEmpty ? "Modal dialog" : dialog.label
        add(w, key, "app_modal", w.owner, label, delayed: baselineModals.contains(key))
        continue
      }
      // Require a common container. Do not pair unrelated controls across a window.
      var controls = [Int: [String]]()
      var descriptions = [Int: String]()
      for node in nodes {
        let label = node.label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let action =
          node.role == "AXButton" && node.enabled
          && (Self.positive.contains(label) || Self.negative.contains(label))
        guard action || (node.role == "AXStaticText" && !label.isEmpty) else { continue }
        // Web views often wrap each button separately. Walk up to the nearest
        // shared action group, never pooling controls across the entire web area.
        var ancestor = node.parent
        for _ in 0..<3 {
          guard let parent = ancestor, nodes.indices.contains(parent),
            [
              "AXGroup", "AXToolbar", "AXSplitGroup", "AXLayoutArea", "AXGenericElement",
              "AXSection",
            ].contains(nodes[parent].role)
          else { break }
          if action {
            controls[parent, default: []].append(label)
          } else {
            descriptions[parent, default: ""] += String(node.label.prefix(512)) + " "
          }
          ancestor = nodes[parent].parent
        }
      }
      var covered = Set<Int>()
      for index in controls.keys.sorted(by: >) {
        guard !covered.contains(index), let labels = controls[index],
          !Self.positive.isDisjoint(with: labels), !Self.negative.isDisjoint(with: labels)
        else { continue }
        var ancestor = nodes[index].parent
        while let parent = ancestor, nodes.indices.contains(parent), covered.insert(parent).inserted
        {
          ancestor = nodes[parent].parent
        }
        let group = nodes[index]
        let label = group.label + " " + (descriptions[index] ?? "")
        let key = "\(index):\(group.identity):\(label.hashValue):\(labels)"
        add(
          w, key, "approval_card", w.owner,
          label.trimmingCharacters(in: .whitespaces).isEmpty ? "Approval requested" : label,
          delayed: true)
      }
    }
    baselineModals.formIntersection(seenModals)
    firstSeen = next
    return results.sorted { $0.waiting_seconds > $1.waiting_seconds }
  }
}
