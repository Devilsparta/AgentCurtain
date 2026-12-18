import AgentCurtainCore
import Carbon

final class CarbonShortcuts: ShortcutRegistering {
  private let signature: OSType = 0x4143_4D42
  private var refs = [EventHotKeyRef]()
  private var handler: EventHandlerRef?
  var toggle: (() -> Void)?

  init() {
    var type = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, event, context in
        guard let event, let context else { return OSStatus(eventNotHandledErr) }
        let receiver = Unmanaged<CarbonShortcuts>.fromOpaque(context).takeUnretainedValue()
        var id = EventHotKeyID()
        guard
          GetEventParameter(
            event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
            nil, MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
          id.signature == receiver.signature
        else { return OSStatus(eventNotHandledErr) }
        receiver.toggle?()
        return noErr
      }, 1, &type, Unmanaged.passUnretained(self).toOpaque(), &handler)
  }

  func register(letter: String) throws {
    let codes = [
      "A": kVK_ANSI_A, "B": kVK_ANSI_B, "C": kVK_ANSI_C, "D": kVK_ANSI_D, "E": kVK_ANSI_E,
      "F": kVK_ANSI_F, "G": kVK_ANSI_G, "H": kVK_ANSI_H, "I": kVK_ANSI_I, "J": kVK_ANSI_J,
      "K": kVK_ANSI_K, "L": kVK_ANSI_L, "M": kVK_ANSI_M, "N": kVK_ANSI_N, "O": kVK_ANSI_O,
      "P": kVK_ANSI_P, "R": kVK_ANSI_R, "S": kVK_ANSI_S, "T": kVK_ANSI_T, "U": kVK_ANSI_U,
      "V": kVK_ANSI_V, "W": kVK_ANSI_W, "X": kVK_ANSI_X, "Y": kVK_ANSI_Y, "Z": kVK_ANSI_Z,
    ]
    var ref: EventHotKeyRef?
    let id = EventHotKeyID(signature: signature, id: UInt32(refs.count + 1))
    guard handler != nil, let key = codes[letter],
      RegisterEventHotKey(
        UInt32(key), UInt32(controlKey | optionKey | cmdKey), id,
        GetApplicationEventTarget(), 0, &ref) == noErr, let ref
    else {
      throw CurtainError(
        "shortcut_unavailable", "Cannot register ⌃⌥⌘\(letter).",
        "Check for conflicts with other apps.")
    }
    refs.append(ref)
  }

  func unregisterAll() {
    for ref in refs { UnregisterEventHotKey(ref) }
    refs.removeAll()
  }
  deinit {
    unregisterAll()
    if let handler { RemoveEventHandler(handler) }
  }
}
