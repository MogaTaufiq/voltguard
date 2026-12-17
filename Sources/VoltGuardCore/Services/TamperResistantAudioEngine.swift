import AVFoundation
import Foundation

public final class TamperResistantAudioEngine: AlarmAudioControlling, @unchecked Sendable {
    public private(set) var isAlarmPlaying: Bool = false
    public private(set) var isTestPlaying: Bool = false

    private let audioController: CoreAudioDeviceController
    private var alarmPlayer: AVAudioPlayer?
    private var testPlayer: AVAudioPlayer?
    private var chimePlayer: AVAudioPlayer?

    private var watchdogTimer: Timer?
    private var testStopTimer: Timer?
    private var savedSnapshot: AudioOutputSnapshot?

    private var activeForceBuiltIn: Bool = true
    private var activeLockMaxVolume: Bool = true
    private var cachedWAVs: [AlarmSoundProfile: Data] = [:]
    private lazy var cachedChimeWAV: Data = SirenSynthesizer.makeConfirmationChimeWAV()

    public init(audioController: CoreAudioDeviceController = CoreAudioDeviceController()) {
        self.audioController = audioController
    }

    deinit {
        stopAlarm()
        stopTestAlarm()
    }

    public func startAlarm(
        profile: AlarmSoundProfile,
        forceBuiltInSpeakers: Bool,
        lockMaxVolume: Bool
    ) {
        stopTestAlarm()
        if isAlarmPlaying {
            return
        }

        activeForceBuiltIn = forceBuiltInSpeakers
        activeLockMaxVolume = lockMaxVolume
        savedSnapshot = audioController.captureSnapshot()

        audioController.enforceMaximumOutput(
            forceBuiltInSpeakers: forceBuiltInSpeakers,
            lockMaxVolume: lockMaxVolume
        )

        let wavData = wavData(for: profile)
        if let player = try? AVAudioPlayer(data: wavData) {
            player.numberOfLoops = -1
            player.volume = 1.0
            player.prepareToPlay()
            player.play()
            alarmPlayer = player
            isAlarmPlaying = true
        }

        startWatchdog()
    }

    public func stopAlarm() {
        watchdogTimer?.invalidate()
        watchdogTimer = nil

        alarmPlayer?.stop()
        alarmPlayer = nil

        let wasPlaying = isAlarmPlaying
        isAlarmPlaying = false

        if wasPlaying, let snapshot = savedSnapshot {
            audioController.restore(snapshot)
        }
        savedSnapshot = nil
    }

    public func playTestAlarm(
        profile: AlarmSoundProfile,
        duration: TimeInterval,
        onComplete: @escaping @Sendable () -> Void
    ) {
        guard !isAlarmPlaying else {
            onComplete()
            return
        }

        stopTestAlarm()

        let wavData = wavData(for: profile)
        guard let player = try? AVAudioPlayer(data: wavData) else {
            onComplete()
            return
        }

        // Gentle preview volume: never hijacks system volume or blasts headphones.
        player.numberOfLoops = -1
        player.volume = 0.28
        player.prepareToPlay()
        player.play()

        testPlayer = player
        isTestPlaying = true

        let timer = Timer(timeInterval: max(0.5, duration), repeats: false) { [weak self] _ in
            self?.stopTestAlarm()
            onComplete()
        }
        RunLoop.main.add(timer, forMode: .common)
        testStopTimer = timer
    }

    public func stopTestAlarm() {
        testStopTimer?.invalidate()
        testStopTimer = nil

        testPlayer?.stop()
        testPlayer = nil
        isTestPlaying = false
    }

    public func playConfirmationChime() {
        guard !isAlarmPlaying else { return }
        if let player = try? AVAudioPlayer(data: cachedChimeWAV) {
            player.volume = 0.45
            player.prepareToPlay()
            player.play()
            chimePlayer = player
        }
    }

    private func wavData(for profile: AlarmSoundProfile) -> Data {
        if let existing = cachedWAVs[profile] {
            return existing
        }
        let generated = SirenSynthesizer.makeAlarmWAV(profile: profile)
        cachedWAVs[profile] = generated
        return generated
    }

    private func startWatchdog() {
        watchdogTimer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self, self.isAlarmPlaying else { return }
            self.audioController.enforceMaximumOutput(
                forceBuiltInSpeakers: self.activeForceBuiltIn,
                lockMaxVolume: self.activeLockMaxVolume
            )
            if let player = self.alarmPlayer, !player.isPlaying {
                player.play()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        watchdogTimer = timer
    }
}
