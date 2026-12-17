import Foundation

public enum LaunchAtLoginStatus: Equatable, Sendable {
    case enabled
    case disabled
    case requiresApproval
    case unavailable(reason: String)

    public var isEnabled: Bool {
        if case .enabled = self { return true }
        return false
    }
}

public protocol PowerMonitoring: AnyObject {
    var currentStatus: PowerStatus { get }
    var onPowerStatusChange: (@Sendable (PowerStatus) -> Void)? { get set }
    func startMonitoring()
    func stopMonitoring()
}

public protocol LockStateObserving: AnyObject {
    var isScreenLocked: Bool { get }
    var onScreenLocked: (@Sendable () -> Void)? { get set }
    var onScreenUnlocked: (@Sendable () -> Void)? { get set }
    func startObserving()
    func stopObserving()
}

public protocol SleepPreventing: AnyObject {
    var isActive: Bool { get }
    func acquire(reason: String)
    func release()
}

public protocol AlarmAudioControlling: AnyObject {
    var isAlarmPlaying: Bool { get }
    var isTestPlaying: Bool { get }
    func startAlarm(
        profile: AlarmSoundProfile,
        forceBuiltInSpeakers: Bool,
        lockMaxVolume: Bool
    )
    func stopAlarm()
    func playTestAlarm(
        profile: AlarmSoundProfile,
        duration: TimeInterval,
        onComplete: @escaping @Sendable () -> Void
    )
    func stopTestAlarm()
    func playConfirmationChime()
}

public protocol LaunchAtLoginManaging: AnyObject {
    var status: LaunchAtLoginStatus { get }
    func setEnabled(_ enabled: Bool) throws
}

public protocol IncidentStoring: AnyObject {
    func load() -> [IncidentEvent]
    func save(_ events: [IncidentEvent])
}

public protocol SettingsStoring: AnyObject {
    func load() -> GuardSettings
    func save(_ settings: GuardSettings)
}
