import Foundation
import IOKit.pwr_mgt

/// Prevents display sleep natively using macOS `IOKit.pwr_mgt` assertions while Fullscreen StandBy is active.
@MainActor
public final class DisplaySleepGuardService {
    private var assertionID: IOPMAssertionID = 0
    public private(set) var isActive: Bool = false

    public init() {}

    public func beginPreventingSleep(reason: String = "ohmyclock Fullscreen StandBy") {
        guard !isActive else { return }
        var id: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertionTypeNoDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &id
        )
        if status == kIOReturnSuccess {
            assertionID = id
            isActive = true
        }
    }

    public func endPreventingSleep() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isActive = false
    }
}
