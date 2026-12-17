import XCTest
@testable import VoltGuardCore

@MainActor
final class GuardCoordinatorTests: XCTestCase {
    private func makeSUT(
        initialPower: PowerStatus = PowerStatus(source: .acPower, batteryLevel: 85, isCharging: true, adapterWatts: 67),
        settings: GuardSettings = GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 2, confirmationChimeEnabled: true)
    ) -> (
        coordinator: GuardCoordinator,
        power: MockPowerMonitor,
        lock: MockLockObserver,
        sleep: MockSleepPreventer,
        audio: MockAudioEngine,
        scheduler: ControlledDelayScheduler,
        incidents: InMemoryIncidentStore
    ) {
        let power = MockPowerMonitor(initialStatus: initialPower)
        let lock = MockLockObserver(isScreenLocked: false)
        let sleep = MockSleepPreventer()
        let audio = MockAudioEngine()
        let launch = MockLaunchAtLoginManager()
        let incidents = InMemoryIncidentStore()
        let settingsStore = InMemorySettingsStore(settings: settings)
        let scheduler = ControlledDelayScheduler()

        let coordinator = GuardCoordinator(
            powerMonitor: power,
            lockObserver: lock,
            sleepPreventer: sleep,
            audioEngine: audio,
            launchAtLoginManager: launch,
            incidentStore: incidents,
            settingsStore: settingsStore,
            delayScheduler: scheduler
        )
        coordinator.start()
        return (coordinator, power, lock, sleep, audio, scheduler, incidents)
    }

    func testAutoArmsOnLockWhenOnACPowerAndDisarmsOnUnlock() {
        let (sut, _, _, sleep, audio, _, _) = makeSUT()

        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(sleep.isActive)

        sut.handleScreenLocked()

        XCTAssertTrue(sut.state.isArmed)
        XCTAssertTrue(sleep.isActive)
        XCTAssertEqual(audio.chimePlayCount, 1)

        sut.handleScreenUnlocked()

        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(sleep.isActive)
        XCTAssertEqual(audio.alarmStartCount, 0)
    }

    func testDoesNotArmOnLockWhenOnBattery() {
        let batteryStatus = PowerStatus(source: .battery, batteryLevel: 72, isCharging: false)
        let (sut, _, _, sleep, audio, _, _) = makeSUT(initialPower: batteryStatus)

        sut.handleScreenLocked()

        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(sleep.isActive)
        XCTAssertEqual(audio.chimePlayCount, 0)
    }

    func testInstantTriggerStartsAlarmImmediatelyWhenDelayIsZero() {
        let (sut, _, _, sleep, audio, _, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 0)
        )

        sut.handleScreenLocked()
        XCTAssertTrue(sut.state.isArmed)

        sut.handlePowerStatusChange(PowerStatus(source: .battery, batteryLevel: 84))

        XCTAssertTrue(sut.state.isAlarming)
        XCTAssertTrue(audio.isAlarmPlaying)
        XCTAssertEqual(audio.alarmStartCount, 1)
        XCTAssertEqual(audio.lastForceBuiltIn, true)
        XCTAssertEqual(audio.lastLockMaxVolume, true)
        XCTAssertTrue(sleep.isActive)
    }

    func testGracePeriodCancelsAlarmWhenChargerReconnectsInTime() {
        let (sut, _, _, sleep, audio, scheduler, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 2)
        )

        sut.handleScreenLocked()
        sut.handlePowerStatusChange(PowerStatus(source: .battery, batteryLevel: 84))

        XCTAssertTrue(sut.state.isInGracePeriod)
        XCTAssertFalse(audio.isAlarmPlaying)
        XCTAssertEqual(scheduler.scheduledTimers.count, 1)

        // Charger plugged back in before grace period elapses
        sut.handlePowerStatusChange(PowerStatus(source: .acPower, batteryLevel: 84, isCharging: true))

        XCTAssertTrue(sut.state.isArmed)
        XCTAssertTrue(scheduler.scheduledTimers[0].isCancelled)

        // Firing the cancelled timer must not trigger the alarm
        scheduler.fireLatest()
        XCTAssertFalse(audio.isAlarmPlaying)
        XCTAssertTrue(sleep.isActive)
    }

    func testGracePeriodTriggersAlarmAfterDelayExpires() {
        let (sut, _, _, _, audio, scheduler, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 2)
        )

        sut.handleScreenLocked()
        sut.handlePowerStatusChange(PowerStatus(source: .battery, batteryLevel: 84))
        XCTAssertTrue(sut.state.isInGracePeriod)

        scheduler.fireLatest()

        XCTAssertTrue(sut.state.isAlarming)
        XCTAssertTrue(audio.isAlarmPlaying)
    }

    func testRepluggingChargerDoesNotSilenceActiveAlarmOnlyUnlockDoes() {
        let (sut, _, _, sleep, audio, _, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 0)
        )

        sut.handleScreenLocked()
        sut.handlePowerStatusChange(PowerStatus(source: .battery, batteryLevel: 80))
        XCTAssertTrue(sut.state.isAlarming)
        XCTAssertTrue(audio.isAlarmPlaying)

        // Thief tries plugging charger back in
        sut.handlePowerStatusChange(PowerStatus(source: .acPower, batteryLevel: 80, isCharging: true))
        XCTAssertTrue(sut.state.isAlarming)
        XCTAssertTrue(audio.isAlarmPlaying)

        // Owner unlocks Mac with Touch ID / password
        sut.handleScreenUnlocked()
        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(audio.isAlarmPlaying)
        XCTAssertEqual(audio.alarmStopCount, 1)
        XCTAssertFalse(sleep.isActive)
    }

    func testArmOnceArmsExactlyOneLockSessionWhenAutoArmIsOff() {
        let (sut, _, _, _, _, _, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: false, triggerDelaySeconds: 0)
        )

        // Locking with Auto-Arm OFF and Arm Once OFF stays idle
        sut.handleScreenLocked()
        XCTAssertEqual(sut.state, .idle)
        sut.handleScreenUnlocked()

        // Enable Arm Once
        sut.toggleArmOnce()
        XCTAssertTrue(sut.armOnceQueued)

        // Next lock arms and consumes Arm Once
        sut.handleScreenLocked()
        XCTAssertTrue(sut.state.isArmed)
        XCTAssertFalse(sut.armOnceQueued)

        sut.handleScreenUnlocked()
        XCTAssertEqual(sut.state, .idle)

        // Subsequent lock remains idle
        sut.handleScreenLocked()
        XCTAssertEqual(sut.state, .idle)
    }

    func testShutdownReleasesSleepAssertionAndStopsAudio() {
        let (sut, _, _, sleep, audio, _, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 0)
        )

        sut.handleScreenLocked()
        sut.handlePowerStatusChange(PowerStatus(source: .battery, batteryLevel: 80))
        XCTAssertTrue(audio.isAlarmPlaying)
        XCTAssertTrue(sleep.isActive)

        sut.shutdown()

        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(audio.isAlarmPlaying)
        XCTAssertFalse(sleep.isActive)
    }

    func testPluggingChargerWhileAlreadyLockedArmsProtection() {
        let battery = PowerStatus(source: .battery, batteryLevel: 65, isCharging: false)
        let (sut, _, _, sleep, _, _, _) = makeSUT(initialPower: battery)

        sut.handleScreenLocked()
        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(sleep.isActive)

        sut.handlePowerStatusChange(PowerStatus(source: .acPower, batteryLevel: 65, isCharging: true, adapterWatts: 67))
        XCTAssertTrue(sut.state.isArmed)
        XCTAssertTrue(sleep.isActive)
    }

    func testUnlockDuringGracePeriodCancelsAlarmAndReleasesSleepAssertion() {
        let (sut, _, _, sleep, audio, scheduler, _) = makeSUT(
            settings: GuardSettings(autoArmOnLock: true, triggerDelaySeconds: 3)
        )

        sut.handleScreenLocked()
        sut.handlePowerStatusChange(PowerStatus(source: .battery, batteryLevel: 80))
        XCTAssertTrue(sut.state.isInGracePeriod)

        sut.handleScreenUnlocked()
        XCTAssertEqual(sut.state, .idle)
        XCTAssertFalse(sleep.isActive)
        XCTAssertTrue(scheduler.scheduledTimers[0].isCancelled)

        scheduler.fireLatest()
        XCTAssertFalse(audio.isAlarmPlaying)
    }

    func testLiveHardwareReadOnlyProbesSucceedWithoutSideEffects() {
        let power = IOKitPowerMonitor.readPowerStatus()
        XCTAssertNotEqual(power.source, .unknown, "Expected IOKit to report AC or Battery power on macOS")

        let audioController = CoreAudioDeviceController()
        let snapshot = audioController.captureSnapshot()
        XCTAssertNotNil(snapshot, "Expected CoreAudio to read default output device snapshot")
    }
}
