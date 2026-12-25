import Foundation
import LidCore
import Security
import SystemConfiguration

// Pin the running process to the app approved at install. A path suffix alone
// would allow another user-built executable with a matching name to impersonate it.
func authorizedClient(_ fd: Int32, pin: String) -> String? {
  var cred = xucred()
  var pid: pid_t = 0
  var token = audit_token_t()
  var size = socklen_t(MemoryLayout.size(ofValue: cred))
  guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERCRED, &cred, &size) == 0,
    size == MemoryLayout<xucred>.size, cred.cr_version == XUCRED_VERSION
  else { return nil }
  var console = uid_t.max
  let user = SCDynamicStoreCopyConsoleUser(nil, &console, nil)
  guard cred.cr_uid == 0 || (user != nil && cred.cr_uid == console) else { return nil }
  size = socklen_t(MemoryLayout.size(ofValue: pid))
  guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERPID, &pid, &size) == 0, pid > 0 else { return nil }
  size = socklen_t(MemoryLayout.size(ofValue: token))
  guard getsockopt(fd, SOL_LOCAL, LOCAL_PEERTOKEN, &token, &size) == 0,
    size == MemoryLayout<audit_token_t>.size
  else { return nil }
  var path = [CChar](repeating: 0, count: 4096)
  guard proc_pidpath(pid, &path, UInt32(path.count)) > 0 else { return nil }
  let client = String(cString: path)
  guard [Lid.executable, Lid.app + "/Contents/MacOS/agent-curtain"].contains(client) else {
    return nil
  }
  let pins = pin.split(separator: ":")
  guard pins.count == 2 else { return nil }
  let expected = String(pins[client == Lid.executable ? 0 : 1])
  let attributes = [kSecGuestAttributeAudit as String: Data(bytes: &token, count: Int(size))]
  var guest: SecCode?
  var code: SecStaticCode?
  guard
    SecCodeCopyGuestWithAttributes(nil, attributes as CFDictionary, [], &guest) == errSecSuccess,
    let guest, SecCodeCheckValidity(guest, [], nil) == errSecSuccess,
    SecCodeCopyStaticCode(guest, [], &code) == errSecSuccess, let code,
    (try? Transport.cdHash(code)) == expected
  else { return nil }
  return client
}
