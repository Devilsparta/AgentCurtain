import CryptoKit
import Foundation

extension PowerSnapshot {
  public static let path = "/Library/Preferences/com.apple.PowerManagement.plist"

  // Normalize dictionaries at every profile level. A plist key takes precedence over
  // the live fallback, which may still reflect the previous setting during a rename.
  public static func parse(_ plist: [String: Any], live: Bool?, stamp: String) throws -> Self {
    var flags = [Bool]()
    func strip(_ value: Any) -> Any {
      if let dictionary = value as? [String: Any] {
        var result = [String: Any]()
        for (key, child) in dictionary {
          if key == "SleepDisabled" {
            if let flag = child as? NSNumber {
              flags.append(flag.boolValue)
            } else {
              flags.append(true)
            }  // Never claim an unrecognized managed value.
          } else {
            result[key] = strip(child)
          }
        }
        return result
      }
      if let items = value as? [Any] { return items.map(strip) }
      return value
    }
    let data = try PropertyListSerialization.data(
      fromPropertyList: strip(plist), format: .xml, options: 0)
    return Self(
      disabled: flags.isEmpty ? live : flags.contains(true),
      fingerprint: Data(SHA256.hash(data: data)).base64EncodedString(), stamp: stamp,
      explicit: !flags.isEmpty)
  }

  public static func current() throws -> Self {
    let fd = open(path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
    if fd < 0 && errno == ENOENT {
      return try parse([:], live: Lid.property("SleepDisabled"), stamp: "absent")
    }
    guard fd >= 0 else { throw CocoaError(.fileReadUnknown) }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    defer { try? handle.close() }
    var info = stat()
    guard fstat(fd, &info) == 0, info.st_uid == 0, info.st_mode & S_IFMT == S_IFREG,
      let data = try handle.readToEnd(),
      let plist = try PropertyListSerialization.propertyList(from: data, format: nil)
        as? [String: Any]
    else { throw CocoaError(.fileReadCorruptFile) }
    let stamp = "\(info.st_ino):\(info.st_mtimespec.tv_sec):\(info.st_mtimespec.tv_nsec)"
    return try parse(plist, live: Lid.property("SleepDisabled"), stamp: stamp)
  }
}
