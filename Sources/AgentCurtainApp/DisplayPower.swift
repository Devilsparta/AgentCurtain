import AgentCurtainCore
import Foundation
import IOKit.pwr_mgt

final class DisplayPower: DisplaySleepPreventing {
  private var assertion: IOPMAssertionID?
  var active: Bool { assertion != nil }

  func acquire() {
    guard assertion == nil else { return }
    var id = IOPMAssertionID()
    let result = IOPMAssertionCreateWithName(
      kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
      IOPMAssertionLevel(kIOPMAssertionLevelOn),
      "AgentCurtain is displaying a privacy curtain" as CFString, &id)
    if result == kIOReturnSuccess { assertion = id }
  }

  func release() {
    guard let id = assertion else { return }
    if IOPMAssertionRelease(id) == kIOReturnSuccess { assertion = nil }
  }
  deinit { release() }
}
