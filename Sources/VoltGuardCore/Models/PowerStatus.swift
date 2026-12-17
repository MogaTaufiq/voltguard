import Foundation

public enum PowerSource: String, Codable, Sendable, Equatable {
    case acPower
    case battery
    case unknown

    public var displayName: String {
        switch self {
        case .acPower:
            return "AC Power"
        case .battery:
            return "Battery"
        case .unknown:
            return "Unknown"
        }
    }
}

public struct PowerStatus: Equatable, Sendable {
    public let source: PowerSource
    public let batteryLevel: Int?
    public let isCharging: Bool
    public let adapterWatts: Int?
    public let hasBattery: Bool

    public init(
        source: PowerSource,
        batteryLevel: Int? = nil,
        isCharging: Bool = false,
        adapterWatts: Int? = nil,
        hasBattery: Bool = true
    ) {
        self.source = source
        self.batteryLevel = batteryLevel
        self.isCharging = isCharging
        self.adapterWatts = adapterWatts
        self.hasBattery = hasBattery
    }

    public var isOnACPower: Bool {
        source == .acPower
    }

    public var formattedSourceDetail: String {
        switch source {
        case .acPower:
            if let watts = adapterWatts, watts > 0 {
                return "AC · \(watts)W"
            }
            return "AC Power"
        case .battery:
            return "On Battery"
        case .unknown:
            return "Checking…"
        }
    }

    public var formattedBatteryDetail: String {
        guard let level = batteryLevel else {
            return hasBattery ? "—" : "Desktop"
        }
        if isCharging {
            return "\(level)% · Charging"
        }
        if source == .acPower && level >= 99 {
            return "\(level)% · Full"
        }
        return "\(level)%"
    }
}
