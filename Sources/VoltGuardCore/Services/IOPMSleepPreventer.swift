import Foundation
import IOKit.pwr_mgt

public final class IOPMSleepPreventer: SleepPreventing {
    private var assertionID: IOPMAssertionID = 0
    public private(set) var isActive: Bool = false

    public init() {}

    deinit {
        release()
    }

    public func acquire(reason: String) {
        guard !isActive else { return }

        var newAssertionID: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertPreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &newAssertionID
        )

        if status == kIOReturnSuccess {
            assertionID = newAssertionID
            isActive = true
        }
    }

    public func release() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isActive = false
    }
}
