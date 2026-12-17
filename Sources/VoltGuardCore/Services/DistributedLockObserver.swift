import CoreGraphics
import Foundation

public final class DistributedLockObserver: LockStateObserving, @unchecked Sendable {
    public private(set) var isScreenLocked: Bool
    public var onScreenLocked: (@Sendable () -> Void)?
    public var onScreenUnlocked: (@Sendable () -> Void)?

    private var lockObserver: NSObjectProtocol?
    private var unlockObserver: NSObjectProtocol?
    private var isObserving = false

    private static let screenLockedNotification = Notification.Name("com.apple.screenIsLocked")
    private static let screenUnlockedNotification = Notification.Name("com.apple.screenIsUnlocked")

    public init() {
        self.isScreenLocked = Self.queryCurrentSessionLocked()
    }

    deinit {
        stopObserving()
    }

    public func startObserving() {
        guard !isObserving else { return }
        isObserving = true
        isScreenLocked = Self.queryCurrentSessionLocked()

        let center = DistributedNotificationCenter.default()

        lockObserver = center.addObserver(
            forName: Self.screenLockedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.isScreenLocked = true
            self.onScreenLocked?()
        }

        unlockObserver = center.addObserver(
            forName: Self.screenUnlockedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.isScreenLocked = false
            self.onScreenUnlocked?()
        }
    }

    public func stopObserving() {
        guard isObserving else { return }
        isObserving = false

        let center = DistributedNotificationCenter.default()
        if let lockObserver {
            center.removeObserver(lockObserver)
            self.lockObserver = nil
        }
        if let unlockObserver {
            center.removeObserver(unlockObserver)
            self.unlockObserver = nil
        }
    }

    public static func queryCurrentSessionLocked() -> Bool {
        guard let dictionary = CGSessionCopyCurrentDictionary() as? [String: Any] else {
            return false
        }
        if let locked = dictionary["CGSSessionScreenIsLocked"] as? Bool {
            return locked
        }
        if let lockedNumber = dictionary["CGSSessionScreenIsLocked"] as? NSNumber {
            return lockedNumber.boolValue
        }
        return false
    }
}
