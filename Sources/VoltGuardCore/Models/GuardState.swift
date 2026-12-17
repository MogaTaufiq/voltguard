import Foundation

public enum ArmMode: String, Codable, Sendable, Equatable {
    case autoOnLock
    case armOnce
}

public enum GuardState: Equatable, Sendable {
    case idle
    case armed(mode: ArmMode, armedAt: Date)
    case gracePeriod(mode: ArmMode, startedAt: Date, duration: TimeInterval)
    case alarming(triggeredAt: Date)

    public var isProtected: Bool {
        switch self {
        case .idle:
            return false
        case .armed, .gracePeriod, .alarming:
            return true
        }
    }

    public var isAlarming: Bool {
        if case .alarming = self { return true }
        return false
    }

    public var isArmed: Bool {
        if case .armed = self { return true }
        return false
    }

    public var isInGracePeriod: Bool {
        if case .gracePeriod = self { return true }
        return false
    }
}
