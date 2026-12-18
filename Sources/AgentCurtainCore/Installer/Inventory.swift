import Foundation

public struct Component: Codable {
  public let path: String
  public let present: Bool
  public let installed_version: String?
  public let matches: Bool
  public init(path: String, present: Bool, installed: String?) {
    self.path = path
    self.present = present
    installed_version = installed
    matches = present && installed == version
  }
}
public protocol InventoryReading { func inspect() -> [Component] }

public struct Layout: InventoryReading {
  public let root: URL
  public init(executable: URL) {
    root = executable.resolvingSymlinksInPath().deletingLastPathComponent()
      .deletingLastPathComponent()
  }
  public var guardian: URL {
    root.appendingPathComponent("AgentCurtainGuardian.app/Contents/MacOS/AgentCurtainGuardian")
  }
  public func inspect() -> [Component] {
    let files = FileManager.default
    return [
      "AgentCurtainGuardian.app", "/Library/Application Support/AgentCurtain",
      "/Library/Security/SecurityAgentPlugins/AgentCurtainAuth.bundle",
    ].map { path in
      let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path)
      let plist = url.appendingPathComponent("Contents/Info.plist")
      let data = try? Data(contentsOf: plist)
      let info = data.flatMap {
        try? PropertyListSerialization.propertyList(from: $0, format: nil) as? [String: Any]
      }
      let present =
        path.hasPrefix("/")
        ? files.fileExists(atPath: url.path) : files.isExecutableFile(atPath: guardian.path)
      let installed = info?["CFBundleShortVersionString"] as? String
      return Component(path: path, present: present, installed: installed)
    }
  }
}

public struct InstallerPlan: Encodable {
  public let dry_run = true
  public let system_changes: [String] = []
  public let authentication_policy = "unchanged"
  public let supports_unlock = false
  public let user_components = ["bin/agent-curtain", "bin/curtain", "AgentCurtainGuardian.app"]
  public let guardian_ready: Bool
  public init(_ inventory: InventoryReading) {
    guardian_ready = inventory.inspect().first?.matches == true
  }
}

public struct StatusReport: Encodable {
  public let session: Session
  public let broker_connected: Bool
  public let components: [Component]
  public let permissions: Permissions
  public let active_lease: Lease?
  public let supports_unlock = false
  public init(
    session: SessionDetecting, inventory: InventoryReading, permissions: PermissionChecking,
    broker: Reply?
  ) {
    self.session = session.current()
    components = inventory.inspect()
    self.permissions = permissions.read()
    broker_connected = broker != nil
    active_lease = broker?.lease
  }
}

public struct Doctor: Encodable {
  public struct Check: Encodable {
    public let name: String
    public let ok: Bool
  }
  public let checks: [Check]
  public let next_steps: [String]
  public init(_ status: StatusReport) {
    let tests = [
      ("unlocked", status.session == .unlocked, "Sign in and unlock the local desktop manually."),
      (
        "guardian", status.components.first?.matches == true,
        "Keep the matching Guardian app next to bin/."
      ),
      (
        "input_monitoring", status.permissions.input_monitoring,
        "Check Input Monitoring for the launching app and Guardian before protected use."
      ),
      (
        "accessibility", status.permissions.accessibility,
        "Check Accessibility for the automation tool if it needs it."
      ),
    ]
    checks = tests.map { Check(name: $0.0, ok: $0.1) }
    next_steps = tests.compactMap { $0.1 ? nil : $0.2 }
  }
}
