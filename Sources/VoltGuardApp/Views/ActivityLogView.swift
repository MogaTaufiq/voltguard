import SwiftUI
import VoltGuardCore

struct ActivityLogView: View {
    @ObservedObject var coordinator: GuardCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if coordinator.incidents.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 28, weight: .semibold))
                        .foregroundStyle(VoltPalette.emerald)
                        .frame(width: 60, height: 60)
                        .liquidGlass(tint: VoltPalette.emerald.opacity(0.22), in: Circle())

                    VStack(spacing: 4) {
                        Text("No Activity Recorded")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Arming sessions, unplug alerts, and alarm tests will appear here.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: 280)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 280)
                .contentPlate(cornerRadius: 16)
            } else {
                HStack {
                    Text("\(coordinator.incidents.count) recorded \(coordinator.incidents.count == 1 ? "event" : "events")")
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)

                    Spacer()

                    Button("Clear History") {
                        withAnimation(.snappy(duration: 0.24)) {
                            coordinator.clearIncidentHistory()
                        }
                    }
                    .adaptiveGlassButton(prominent: false)
                    .controlSize(.small)
                }

                LazyVStack(spacing: 8) {
                    ForEach(coordinator.incidents) { event in
                        let eventColor = VoltPalette.color(for: event.kind)
                        HStack(alignment: .top, spacing: 11) {
                            Image(systemName: icon(for: event.kind))
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(eventColor)
                                .frame(width: 28, height: 28)
                                .background(
                                    Circle()
                                        .fill(eventColor.opacity(0.14))
                                )

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(alignment: .firstTextBaseline) {
                                    Text(event.kind.title)
                                        .font(.system(size: 12.5, weight: .semibold))
                                    Spacer()
                                    Text(event.timestamp.formatted(date: .abbreviated, time: .shortened))
                                        .font(.system(size: 11))
                                        .monospacedDigit()
                                        .foregroundStyle(.secondary)
                                }

                                Text(event.detail)
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(11)
                        .contentPlate(cornerRadius: 13)
                    }
                }
            }
        }
    }

    private func icon(for kind: IncidentKind) -> String {
        switch kind {
        case .armed: return "lock.shield.fill"
        case .disarmed: return "lock.open.fill"
        case .unplugDetected: return "bolt.slash.fill"
        case .reconnectedInGrace: return "bolt.fill"
        case .alarmTriggered: return "exclamationmark.triangle.fill"
        case .alarmDismissed: return "checkmark.shield.fill"
        case .testAlarm: return "speaker.wave.2.fill"
        }
    }
}
