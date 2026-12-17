import Foundation

public enum AlarmSoundProfile: String, CaseIterable, Codable, Sendable, Identifiable {
    case emergencySiren
    case tacticalPulse
    case piercingAlert

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .emergencySiren:
            return "Emergency Siren"
        case .tacticalPulse:
            return "Tactical Pulse"
        case .piercingAlert:
            return "Piercing Alert"
        }
    }

    public var subtitle: String {
        switch self {
        case .emergencySiren:
            return "Sweeping dual-tone siren tuned for MacBook speakers"
        case .tacticalPulse:
            return "Rapid high-contrast security klaxon bursts"
        case .piercingAlert:
            return "Sharp alternating high-frequency anti-theft alarm"
        }
    }
}

public struct GuardSettings: Codable, Equatable, Sendable {
    public var autoArmOnLock: Bool
    public var triggerDelaySeconds: Int
    public var confirmationChimeEnabled: Bool
    public var forceBuiltInSpeakers: Bool
    public var lockMaxVolume: Bool
    public var soundProfile: AlarmSoundProfile

    public init(
        autoArmOnLock: Bool = true,
        triggerDelaySeconds: Int = 1,
        confirmationChimeEnabled: Bool = true,
        forceBuiltInSpeakers: Bool = true,
        lockMaxVolume: Bool = true,
        soundProfile: AlarmSoundProfile = .emergencySiren
    ) {
        self.autoArmOnLock = autoArmOnLock
        self.triggerDelaySeconds = max(0, min(5, triggerDelaySeconds))
        self.confirmationChimeEnabled = confirmationChimeEnabled
        self.forceBuiltInSpeakers = forceBuiltInSpeakers
        self.lockMaxVolume = lockMaxVolume
        self.soundProfile = soundProfile
    }

    public static let defaultSettings = GuardSettings()
}
