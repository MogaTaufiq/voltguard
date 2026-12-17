import Foundation

public enum IncidentKind: String, Codable, Sendable, Equatable {
    case armed
    case disarmed
    case unplugDetected
    case reconnectedInGrace
    case alarmTriggered
    case alarmDismissed
    case testAlarm

    public var title: String {
        switch self {
        case .armed:
            return "Protection Armed"
        case .disarmed:
            return "Protection Disarmed"
        case .unplugDetected:
            return "Charger Unplugged"
        case .reconnectedInGrace:
            return "Charger Reconnected"
        case .alarmTriggered:
            return "Alarm Triggered"
        case .alarmDismissed:
            return "Alarm Dismissed"
        case .testAlarm:
            return "Alarm Tested"
        }
    }

    public var isHighSeverity: Bool {
        switch self {
        case .alarmTriggered, .unplugDetected:
            return true
        default:
            return false
        }
    }
}

public struct IncidentEvent: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let kind: IncidentKind
    public let detail: String

    public init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        kind: IncidentKind,
        detail: String
    ) {
        self.id = id
        self.timestamp = timestamp
        self.kind = kind
        self.detail = detail
    }
}
