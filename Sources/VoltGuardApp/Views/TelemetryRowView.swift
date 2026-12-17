import SwiftUI
import VoltGuardCore

struct TelemetryRowView: View {
    let powerStatus: PowerStatus

    var body: some View {
        HStack(spacing: 8) {
            powerTile
            batteryTile
        }
    }

    private var powerTile: some View {
        let tint = powerStatus.isOnACPower ? VoltPalette.emerald : VoltPalette.amber

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: powerStatus.isOnACPower ? "bolt.fill" : "battery.75percent")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(tint)
                    .adaptiveSymbolReplace()
                Text("Power")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            Text(powerStatus.formattedSourceDetail)
                .font(.system(size: 12.5, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .contentPlate(cornerRadius: 12)
    }

    private var batteryTile: some View {
        let level = powerStatus.batteryLevel
        let progress = Double(level ?? 0) / 100.0
        let barTint: Color = {
            guard let level else { return .secondary }
            if powerStatus.isCharging || powerStatus.isOnACPower {
                return VoltPalette.emerald
            }
            return level <= 20 ? VoltPalette.crimson : .primary.opacity(0.70)
        }()

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: powerStatus.isCharging ? "battery.100percent.bolt" : "battery.100percent")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(barTint)
                    .adaptiveSymbolReplace()
                Text("Battery")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 7) {
                Text(powerStatus.formattedBatteryDetail)
                    .font(.system(size: 12.5, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                Spacer(minLength: 0)

                if level != nil {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.primary.opacity(0.11))
                            Capsule()
                                .fill(barTint)
                                .frame(width: max(5, geo.size.width * progress))
                        }
                    }
                    .frame(width: 28, height: 5)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 9)
        .contentPlate(cornerRadius: 12)
    }
}
