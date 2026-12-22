import Foundation

public enum KeyResponse { case dismiss, consume, forward }
public enum PointerResponse { case absorb, exitButton }
public enum SessionEvent: String {
  case screenLocked = "com.apple.screenIsLocked"
  case screenUnlocked = "com.apple.screenIsUnlocked"
  case inactive, active, sleep, powerOff
}

/// Local window decisions only. Extra modifiers always leave system shortcuts alone.
public enum CurtainInteraction {
  public static func key(escape: Bool, commandOnly: Bool, character: String?) -> KeyResponse {
    if escape { return .dismiss }
    guard commandOnly, let character, ["q", "w", "h", "m"].contains(character.lowercased()) else {
      return .forward
    }
    return .consume
  }

  public static func shouldTerminate(visible: Bool, explicit: Bool, powerOff: Bool) -> Bool {
    !visible || explicit || powerOff
  }
}

public struct CoverLayout: Equatable {
  public let frame: CGRect
  public let corner: CGRect
  public let button: CGRect
  public init(frame: CGRect) {
    self.frame = frame
    let width = min(236, frame.width)
    corner = CGRect(x: frame.width - width, y: 0, width: width, height: min(108, frame.height))
    button = CGRect(
      x: frame.width - min(204, frame.width), y: min(24, frame.height / 4),
      width: min(176, frame.width), height: min(42, frame.height / 2))
  }
  public static func screens(_ frames: [CGRect]) throws -> [Self] {
    guard !frames.isEmpty, frames.allSatisfy({ !$0.isEmpty && !$0.isInfinite }) else {
      throw CurtainError("no_display", "No usable display layout is available.")
    }
    return frames.map { Self(frame: $0) }
  }
  public func pointer(at point: CGPoint, revealed: Bool) -> PointerResponse {
    revealed && button.contains(point) ? .exitButton : .absorb
  }
}
