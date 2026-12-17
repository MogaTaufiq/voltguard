import SwiftUI
import VoltGuardCore

struct StatusHeroCard: View {
    @ObservedObject var coordinator: GuardCoordinator

    var body: some View {
        HStack(spacing: 12) {
            // Single-layer Liquid Glass emblem floating over calm content plate
            ZStack {
                Image(systemName: iconName)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(accentColor)
                    .adaptiveSymbolReplace()
            }
            .frame(width: 42, height: 42)
            .liquidGlass(tint: accentColor.opacity(0.26), in: Circle())
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(headline)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if showLockShortcutHint {
                        Text("⌃⌘Q")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5.5)
                            .padding(.vertical, 1.5)
                            .background(
                                Capsule()
                                    .fill(Color.primary.opacity(0.07))
                            )
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .contentPlate(cornerRadius: 15, tint: tintForPlate)
        .animation(.snappy(duration: 0.28), value: coordinator.state)
        .animation(.snappy(duration: 0.24), value: coordinator.armOnceQueued)
        .accessibilityElement(children: .combine)
    }

    private var accentColor: Color {
        VoltPalette.accent(for: coordinator)
    }

    private var tintForPlate: Color? {
        switch coordinator.state {
        case .alarming:
            return VoltPalette.crimson
        case .gracePeriod:
            return VoltPalette.amber
        case .armed:
            return VoltPalette.emerald
        case .idle:
            if coordinator.isReadyToGuardOnNextLock {
                return VoltPalette.emerald
            }
            if coordinator.armOnceQueued {
                return VoltPalette.amber
            }
            return nil
        }
    }

    private var showLockShortcutHint: Bool {
        if case .idle = coordinator.state {
            return coordinator.isReadyToGuardOnNextLock
        }
        return false
    }

    private var iconName: String {
        switch coordinator.state {
        case .alarming:
            return "exclamationmark.shield.fill"
        case .gracePeriod:
            return "bolt.slash.fill"
        case .armed:
            return "lock.shield.fill"
        case .idle:
            if coordinator.isReadyToGuardOnNextLock {
                return "bolt.shield.fill"
            }
            if !coordinator.powerStatus.isOnACPower {
                return "powerplug"
            }
            return "shield.slash"
        }
    }

    private var headline: String {
        switch coordinator.state {
        case .alarming:
            return "Alarm Sounding"
        case .gracePeriod:
            return "Charger Disconnected"
        case .armed:
            return "Protection Armed"
        case .idle:
            if coordinator.armOnceQueued && coordinator.powerStatus.isOnACPower {
                return "Arm Once Queued"
            }
            if coordinator.isReadyToGuardOnNextLock {
                return "Protection Ready"
            }
            if !coordinator.powerStatus.isOnACPower {
                return "Plug In to Guard"
            }
            return "Protection Paused"
        }
    }

    private var subtitle: String {
        switch coordinator.state {
        case .alarming:
            return "Unlock with Touch ID or password to silence."
        case .gracePeriod:
            return "Reconnect charger now to cancel siren."
        case .armed:
            return "Watching AC power while Mac is locked."
        case .idle:
            if coordinator.armOnceQueued && coordinator.powerStatus.isOnACPower {
                return "Next lock will arm charger guard once."
            }
            if coordinator.isReadyToGuardOnNextLock {
                return "Lock your Mac to activate charger guard."
            }
            if !coordinator.powerStatus.isOnACPower {
                return "Connect MagSafe or USB-C power to arm."
            }
            return "Enable Auto-Arm or Arm Next Lock below."
        }
    }
}
