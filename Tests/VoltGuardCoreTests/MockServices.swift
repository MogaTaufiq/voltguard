import Foundation
@testable import VoltGuardCore

final class MockPowerMonitor: PowerMonitoring {
    var currentStatus: PowerStatus
    var onPowerStatusChange: (@Sendable (PowerStatus) -> Void)?
    var startCount = 0
    var stopCount = 0

    init(initialStatus: PowerStatus = PowerStatus(source: .acPower, batteryLevel: 85, isCharging: true, adapterWatts: 67)) {
        self.currentStatus = initialStatus
    }

    func startMonitoring() {
        startCount += 1
    }

    func stopMonitoring() {
        stopCount += 1
    }

    func emit(_ status: PowerStatus) {
        currentStatus = status
        onPowerStatusChange?(status)
    }
}

final class MockLockObserver: LockStateObserving {
    var isScreenLocked: Bool
    var onScreenLocked: (@Sendable () -> Void)?
    var onScreenUnlocked: (@Sendable () -> Void)?
    var startCount = 0
    var stopCount = 0

    init(isScreenLocked: Bool = false) {
        self.isScreenLocked = isScreenLocked
    }

    func startObserving() {
        startCount += 1
    }

    func stopObserving() {
        stopCount += 1
    }
}

final class MockSleepPreventer: SleepPreventing {
    private(set) var isActive: Bool = false
    private(set) var acquireCount = 0
    private(set) var releaseCount = 0

    func acquire(reason: String) {
        isActive = true
        acquireCount += 1
    }

    func release() {
        if isActive {
            releaseCount += 1
        }
        isActive = false
    }
}

final class MockAudioEngine: AlarmAudioControlling {
    private(set) var isAlarmPlaying: Bool = false
    private(set) var isTestPlaying: Bool = false
    private(set) var alarmStartCount = 0
    private(set) var alarmStopCount = 0
    private(set) var chimePlayCount = 0
    private(set) var testPlayCount = 0
    private(set) var lastForceBuiltIn: Bool?
    private(set) var lastLockMaxVolume: Bool?
    private(set) var lastProfile: AlarmSoundProfile?
    private var pendingTestCompletion: (@Sendable () -> Void)?

    func startAlarm(profile: AlarmSoundProfile, forceBuiltInSpeakers: Bool, lockMaxVolume: Bool) {
        isAlarmPlaying = true
        alarmStartCount += 1
        lastProfile = profile
        lastForceBuiltIn = forceBuiltInSpeakers
        lastLockMaxVolume = lockMaxVolume
    }

    func stopAlarm() {
        if isAlarmPlaying {
            alarmStopCount += 1
        }
        isAlarmPlaying = false
    }

    func playTestAlarm(profile: AlarmSoundProfile, duration: TimeInterval, onComplete: @escaping @Sendable () -> Void) {
        isTestPlaying = true
        testPlayCount += 1
        lastProfile = profile
        pendingTestCompletion = onComplete
    }

    func finishTestAlarm() {
        isTestPlaying = false
        let completion = pendingTestCompletion
        pendingTestCompletion = nil
        completion?()
    }

    func stopTestAlarm() {
        isTestPlaying = false
        pendingTestCompletion = nil
    }

    func playConfirmationChime() {
        chimePlayCount += 1
    }
}

final class MockLaunchAtLoginManager: LaunchAtLoginManaging {
    var status: LaunchAtLoginStatus = .disabled

    func setEnabled(_ enabled: Bool) throws {
        status = enabled ? .enabled : .disabled
    }
}

final class InMemoryIncidentStore: IncidentStoring {
    var saved: [IncidentEvent] = []

    func load() -> [IncidentEvent] {
        saved
    }

    func save(_ events: [IncidentEvent]) {
        saved = events
    }
}

final class InMemorySettingsStore: SettingsStoring {
    var current: GuardSettings

    init(settings: GuardSettings = .defaultSettings) {
        self.current = settings
    }

    func load() -> GuardSettings {
        current
    }

    func save(_ settings: GuardSettings) {
        current = settings
    }
}

final class ControlledTimer: CancellableTimer {
    var isCancelled = false
    let delay: TimeInterval
    let action: @MainActor () -> Void

    init(delay: TimeInterval, action: @escaping @MainActor () -> Void) {
        self.delay = delay
        self.action = action
    }

    func cancel() {
        isCancelled = true
    }

    @MainActor
    func fire() {
        guard !isCancelled else { return }
        action()
    }
}

final class ControlledDelayScheduler: DelayScheduling {
    private(set) var scheduledTimers: [ControlledTimer] = []

    func schedule(after delay: TimeInterval, action: @escaping @MainActor () -> Void) -> CancellableTimer {
        let timer = ControlledTimer(delay: delay, action: action)
        scheduledTimers.append(timer)
        return timer
    }

    @MainActor
    func fireLatest() {
        scheduledTimers.last?.fire()
    }
}
