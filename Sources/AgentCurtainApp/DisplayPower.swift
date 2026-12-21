import AgentCurtainCore
import Foundation
import IOKit.pwr_mgt

struct DisplayPower: AssertionDriver {
  func create(_ target: IdleTarget) -> UInt32? {
    let type =
      target == .display
      ? kIOPMAssertionTypePreventUserIdleDisplaySleep : kIOPMAssertionTypePreventUserIdleSystemSleep
    var id = IOPMAssertionID()
    let result = IOPMAssertionCreateWithName(
      type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn),
      "AgentCurtain is displaying a privacy curtain" as CFString, &id)
    return result == kIOReturnSuccess ? id : nil
  }

  func release(_ id: UInt32) -> Bool { IOPMAssertionRelease(id) == kIOReturnSuccess }
}
