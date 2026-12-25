import CryptoKit
import Foundation
import LidCore

public enum LidAction: String, CaseIterable {
  case install = "install-helper"
  case uninstall = "uninstall-helper"
  case manual = "manual-commands"
  public static let commands = "sudo pmset -a disablesleep 1\nsudo pmset -a disablesleep 0"
}

public enum LidInstallation {
  private static func bundlePins() throws -> String {
    let app = try Transport.bundlePin(Lid.app)
    let cli = try Transport.bundlePin(Lid.app + "/Contents/MacOS/agent-curtain")
    return app + ":" + cli
  }
  private static let pin = try? bundlePins()
  public static var installed: Bool {
    func marker(_ name: String) -> String? {
      (try? String(contentsOfFile: Lid.directory + "/" + name, encoding: .utf8))?
        .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    var info = stat()
    return marker("version") == Lid.version && pin != nil && marker("client-pin") == pin
      && FileManager.default.isExecutableFile(atPath: Lid.directory + "/" + Lid.binary)
      && FileManager.default.fileExists(atPath: Lid.plist)
      && lstat(Lid.socketPath, &info) == 0 && info.st_uid == 0 && info.st_mode & S_IFMT == S_IFSOCK
  }

  // Deliberately outside the daemon request protocol. Only an explicit local menu
  // or CLI action can reach SecurityAgent, never a hotkey or a curtain transition.
  public static func authorize(_ action: LidAction) throws {
    guard action != .manual, let pin, try bundlePins() == pin,
      Bundle(path: Lid.app)?.infoDictionary?["CFBundleShortVersionString"] as? String == version
    else { throw CurtainError("installation", "Install this build in /Applications first.") }
    let contents = Lid.app + "/Contents/"
    let script = try String(contentsOfFile: contents + "Resources/lid-helper.sh", encoding: .utf8)
    let binary = try Data(contentsOf: URL(fileURLWithPath: contents + "Helpers/" + Lid.binary))
    let hash = SHA256.hash(data: binary).map { String(format: "%02x", $0) }.joined()
    let auth = Process()
    auth.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    auth.arguments = [
      "-e",
      """
      on run argv
        set cmd to "/bin/sh -c " & quoted form of (item 1 of argv) & " installer"
        repeat with i from 2 to 5
          set cmd to cmd & " " & quoted form of (item i of argv)
        end repeat
        do shell script cmd with administrator privileges
      end run
      """, script, action.rawValue, hash, pin, version,
    ]
    auth.standardOutput = FileHandle.nullDevice
    try auth.run()
    auth.waitUntilExit()
    guard auth.terminationStatus == 0 else {
      throw CurtainError("authorization", "Helper installation or removal failed or was cancelled.")
    }
    if action == .install {
      for _ in 0..<50 {
        if installed { return }
        Thread.sleep(forTimeInterval: 0.1)
      }
      throw CurtainError("helper_unavailable", "The closed-lid service did not start.")
    }
  }
}
