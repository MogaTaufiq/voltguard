import Combine
import Foundation

public protocol CancellableTimer: AnyObject {
    func cancel()
}

public protocol DelayScheduling: AnyObject {
    func schedule(after delay: TimeInterval, action: @escaping @MainActor () -> Void) -> CancellableTimer
}

private final class RunLoopCancellableTimer: CancellableTimer {
    private var timer: Timer?

    init(timer: Timer) {
        self.timer = timer
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
    }
}

public final class MainRunLoopDelayScheduler: DelayScheduling {
    public init() {}

    public func schedule(after delay: TimeInterval, action: @escaping @MainActor () -> Void) -> CancellableTimer {
        let timer = Timer(timeInterval: delay, repeats: false) { _ in
            Task { @MainActor in
                action()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        return RunLoopCancellableTimer(timer: timer)
    }
}

@MainActor
public final class GuardCoordinator: ObservableObject {
    @Published public private(set) var state: GuardState = .idle
    @Published public private(set) var powerStatus: PowerStatus
    @Published public private(set) var isScreenLocked: Bool
    @Published public private(set) var armOnceQueued: Bool = false
    @Published public private(set) var isTestingAlarm: Bool = false
    @Published public private(set) var incidents: [IncidentEvent] = []
    @Published public private(set) var launchAtLoginStatus: LaunchAtLoginStatus
    @Published public private(set) var launchAtLoginError: String?

    @Published public var settings: GuardSettings {
        didSet {
            guard settings != oldValue else { return }
            let clampedDelay = max(0, min(5, settings.triggerDelaySeconds))
            if settings.triggerDelaySeconds != clampedDelay {
                settings.triggerDelaySeconds = clampedDelay
                return
            }
            settingsStore.save(settings)
        }
    }

    private let powerMonitor: PowerMonitoring
    private let lockObserver: LockStateObserving
    private let sleepPreventer: SleepPreventing
    private let audioEngine: AlarmAudioControlling
    private let launchAtLoginManager: LaunchAtLoginManaging
    private let incidentStore: IncidentStoring
    private let settingsStore: SettingsStoring
    private let delayScheduler: DelayScheduling
    private let nowProvider: () -> Date

    private var graceTimer: CancellableTimer?
    private var isStarted = false

    public init(
        powerMonitor: PowerMonitoring = IOKitPowerMonitor(),
        lockObserver: LockStateObserving = DistributedLockObserver(),
        sleepPreventer: SleepPreventing = IOPMSleepPreventer(),
        audioEngine: AlarmAudioControlling = TamperResistantAudioEngine(),
        launchAtLoginManager: LaunchAtLoginManaging = SMAppServiceManager(),
        incidentStore: IncidentStoring = IncidentLogStore(),
        settingsStore: SettingsStoring = UserDefaultsSettingsStore(),
        delayScheduler: DelayScheduling = MainRunLoopDelayScheduler(),
        nowProvider: @escaping () -> Date = Date.init
    ) {
        self.powerMonitor = powerMonitor
        self.lockObserver = lockObserver
        self.sleepPreventer = sleepPreventer
        self.audioEngine = audioEngine
        self.launchAtLoginManager = launchAtLoginManager
        self.incidentStore = incidentStore
        self.settingsStore = settingsStore
        self.delayScheduler = delayScheduler
        self.nowProvider = nowProvider

        self.powerStatus = powerMonitor.currentStatus
        self.isScreenLocked = lockObserver.isScreenLocked
        self.settings = settingsStore.load()
        self.incidents = incidentStore.load()
        self.launchAtLoginStatus = launchAtLoginManager.status
    }

    public var isReadyToGuardOnNextLock: Bool {
        powerStatus.isOnACPower && (settings.autoArmOnLock || armOnceQueued)
    }

    public func start() {
        guard !isStarted else { return }
        isStarted = true

        powerMonitor.onPowerStatusChange = { [weak self] newStatus in
            Task { @MainActor in
                self?.handlePowerStatusChange(newStatus)
            }
        }

        lockObserver.onScreenLocked = { [weak self] in
            Task { @MainActor in
                self?.handleScreenLocked()
            }
        }

        lockObserver.onScreenUnlocked = { [weak self] in
            Task { @MainActor in
                self?.handleScreenUnlocked()
            }
        }

        powerMonitor.startMonitoring()
        lockObserver.startObserving()

        powerStatus = powerMonitor.currentStatus
        isScreenLocked = lockObserver.isScreenLocked
        refreshLaunchAtLoginStatus()

        if isScreenLocked {
            evaluateArmingOnLockedScreen()
        }
    }

    public func shutdown() {
        cancelGraceTimer()
        audioEngine.stopTestAlarm()
        audioEngine.stopAlarm()
        sleepPreventer.release()
        powerMonitor.stopMonitoring()
        lockObserver.stopObserving()
        isTestingAlarm = false
        state = .idle
        isStarted = false
    }

    public func toggleArmOnce() {
        armOnceQueued.toggle()
        if armOnceQueued && settings.confirmationChimeEnabled {
            audioEngine.playConfirmationChime()
        }
    }

    public func toggleTestAlarm(duration: TimeInterval = 3.0) {
        if isTestingAlarm {
            stopTestAlarm()
            return
        }

        guard !state.isAlarming else { return }

        isTestingAlarm = true
        recordIncident(
            kind: .testAlarm,
            detail: "Previewed \(settings.soundProfile.displayName) at safe volume."
        )
        audioEngine.playTestAlarm(
            profile: settings.soundProfile,
            duration: duration
        ) { [weak self] in
            Task { @MainActor in
                self?.isTestingAlarm = false
            }
        }
    }

    public func stopTestAlarm() {
        audioEngine.stopTestAlarm()
        isTestingAlarm = false
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginError = nil
        do {
            try launchAtLoginManager.setEnabled(enabled)
            refreshLaunchAtLoginStatus()
        } catch {
            launchAtLoginError = error.localizedDescription
            refreshLaunchAtLoginStatus()
        }
    }

    public func refreshLaunchAtLoginStatus() {
        launchAtLoginStatus = launchAtLoginManager.status
    }

    public func clearIncidentHistory() {
        incidents.removeAll()
        incidentStore.save([])
    }

    // MARK: - State Machine Event Handlers

    public func handleScreenLocked() {
        isScreenLocked = true
        stopTestAlarm()
        evaluateArmingOnLockedScreen()
    }

    public func handleScreenUnlocked() {
        isScreenLocked = false
        cancelGraceTimer()

        switch state {
        case .idle:
            break

        case .armed:
            sleepPreventer.release()
            state = .idle
            recordIncident(kind: .disarmed, detail: "Unlocked Mac normally.")

        case .gracePeriod:
            sleepPreventer.release()
            state = .idle
            recordIncident(kind: .disarmed, detail: "Unlocked during grace period before alarm sounded.")

        case .alarming(let triggeredAt):
            let elapsed = max(1, Int(nowProvider().timeIntervalSince(triggeredAt).rounded()))
            audioEngine.stopAlarm()
            sleepPreventer.release()
            state = .idle
            recordIncident(
                kind: .alarmDismissed,
                detail: "Authenticated and silenced alarm after \(elapsed)s."
            )
        }
    }

    public func handlePowerStatusChange(_ newStatus: PowerStatus) {
        let previous = powerStatus
        powerStatus = newStatus

        switch state {
        case .idle:
            if isScreenLocked && newStatus.isOnACPower {
                evaluateArmingOnLockedScreen()
            }

        case .armed(let mode, _):
            if newStatus.source == .battery {
                handleChargerUnpluggedWhileArmed(mode: mode)
            }

        case .gracePeriod(let mode, _, _):
            if newStatus.isOnACPower {
                cancelGraceTimer()
                state = .armed(mode: mode, armedAt: nowProvider())
                recordIncident(
                    kind: .reconnectedInGrace,
                    detail: "Power restored within grace period; alarm cancelled."
                )
            }

        case .alarming:
            // Intentional anti-tamper invariant:
            // Re-plugging the charger must NEVER silence an active alarm.
            // Only macOS authentication (screen unlock) can disarm it.
            if previous.source != newStatus.source, newStatus.isOnACPower {
                // Keep alarming and keep sleep assertion active.
            }
        }
    }

    // MARK: - Private Helpers

    private func evaluateArmingOnLockedScreen() {
        guard state == .idle, isScreenLocked, powerStatus.isOnACPower else {
            return
        }

        let mode: ArmMode
        if armOnceQueued {
            mode = .armOnce
            armOnceQueued = false
        } else if settings.autoArmOnLock {
            mode = .autoOnLock
        } else {
            return
        }

        state = .armed(mode: mode, armedAt: nowProvider())
        sleepPreventer.acquire(reason: "VoltGuard anti-theft charger protection active")

        if settings.confirmationChimeEnabled {
            audioEngine.playConfirmationChime()
        }

        let modeLabel = mode == .armOnce ? "Arm Once" : "Auto-Arm"
        recordIncident(
            kind: .armed,
            detail: "Armed via \(modeLabel) on \(powerStatus.formattedSourceDetail)."
        )
    }

    private func handleChargerUnpluggedWhileArmed(mode: ArmMode) {
        let delay = settings.triggerDelaySeconds
        recordIncident(
            kind: .unplugDetected,
            detail: delay > 0
                ? "AC power disconnected while locked (\(delay)s grace period)."
                : "AC power disconnected while locked (instant trigger)."
        )

        if delay <= 0 {
            triggerFullAlarm()
            return
        }

        let duration = TimeInterval(delay)
        state = .gracePeriod(mode: mode, startedAt: nowProvider(), duration: duration)

        cancelGraceTimer()
        graceTimer = delayScheduler.schedule(after: duration) { [weak self] in
            guard let self else { return }
            guard case .gracePeriod = self.state else { return }
            self.triggerFullAlarm()
        }
    }

    private func triggerFullAlarm() {
        cancelGraceTimer()
        state = .alarming(triggeredAt: nowProvider())
        sleepPreventer.acquire(reason: "VoltGuard alarm active")

        audioEngine.startAlarm(
            profile: settings.soundProfile,
            forceBuiltInSpeakers: settings.forceBuiltInSpeakers,
            lockMaxVolume: settings.lockMaxVolume
        )

        recordIncident(
            kind: .alarmTriggered,
            detail: "Triggered \(settings.soundProfile.displayName) at maximum volume."
        )
    }

    private func cancelGraceTimer() {
        graceTimer?.cancel()
        graceTimer = nil
    }

    private func recordIncident(kind: IncidentKind, detail: String) {
        let event = IncidentEvent(timestamp: nowProvider(), kind: kind, detail: detail)
        incidents.insert(event, at: 0)
        if incidents.count > 50 {
            incidents = Array(incidents.prefix(50))
        }
        incidentStore.save(incidents)
    }
}
