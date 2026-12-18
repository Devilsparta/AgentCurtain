import ApplicationServices

public protocol PermissionChecking { func trusted() -> Bool }
public struct LivePermissions: PermissionChecking {
  public init() {}
  public func trusted() -> Bool { AXIsProcessTrusted() }
}
public func requireDesktop(_ detector: SessionDetecting) throws {
  let session = detector.current()
  guard session == .unlocked else {
    throw CurtainError(
      session.rawValue, "An unlocked local desktop is required.",
      "Return to the console and unlock macOS before retrying.")
  }
}
