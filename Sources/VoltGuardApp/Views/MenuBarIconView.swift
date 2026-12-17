import SwiftUI
import VoltGuardCore

struct MenuBarIconView: View {
    @ObservedObject var coordinator: GuardCoordinator

    var body: some View {
        Image(systemName: symbolName)
            .symbolRenderingMode(.hierarchical)
            .adaptiveSymbolReplace()
            .accessibilityLabel(accessibilityLabel)
    }

    private var symbolName: String {
        switch coordinator.state {
        case .alarming:
            return "exclamationmark.shield.fill"
        case .gracePeriod:
            return "bolt.trianglebadge.exclamationmark.fill"
        case .armed:
            return "lock.shield.fill"
        case .idle:
            if coordinator.armOnceQueued {
                return "lock.shield"
            }
            if coordinator.isReadyToGuardOnNextLock {
                return "bolt.shield.fill"
            }
            return "bolt.shield"
        }
    }

    private var accessibilityLabel: String {
        switch coordinator.state {
        case .alarming:
            return "VoltGuard Alarm Active"
        case .gracePeriod:
            return "VoltGuard Unplug Detected"
        case .armed:
            return "VoltGuard Armed"
        case .idle:
            return coordinator.isReadyToGuardOnNextLock
                ? "VoltGuard Ready"
                : "VoltGuard Standby"
        }
    }
}
