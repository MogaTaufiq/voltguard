import AppKit
import SwiftUI
import VoltGuardCore

struct MenuBarPopoverView: View {
    @ObservedObject var coordinator: GuardCoordinator
    let onOpenSettings: (SettingsTab) -> Void

    @Namespace private var delayNamespace
    private let delayOptions = [0, 1, 2, 3]

    var body: some View {
        VStack(spacing: 10) {
            headerBar
            StatusHeroCard(coordinator: coordinator)
            TelemetryRowView(powerStatus: coordinator.powerStatus)
            controlsCard

            if let latest = coordinator.incidents.first {
                recentActivityRow(latest)
            }

            footerBar
        }
        .padding(14)
        .frame(width: 336)
        .adaptiveConcentricContainer(cornerRadius: 22)
        .modifier(PopoverBackdropModifier())
    }

    // MARK: - Header (Floating Liquid Glass Chrome)

    private var headerBar: some View {
        AdaptiveGlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "bolt.shield.fill")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(VoltPalette.emerald)
                        .frame(width: 24, height: 24)
                        .liquidGlass(tint: VoltPalette.emerald.opacity(0.20), in: Circle())

                    Text("VoltGuard")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                statusBadge

                Spacer()

                Button {
                    onOpenSettings(.general)
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .liquidGlass(interactive: true, in: Circle())
                .help("Open Settings (⌘,)")
                .accessibilityLabel("Open VoltGuard Settings")
            }
        }
    }

    private var statusBadge: some View {
        let (label, color): (String, Color) = {
            switch coordinator.state {
            case .alarming:
                return ("ALARM", VoltPalette.crimson)
            case .gracePeriod:
                return ("GRACE", VoltPalette.amber)
            case .armed:
                return ("ARMED", VoltPalette.emerald)
            case .idle:
                if coordinator.armOnceQueued {
                    return ("ONCE", VoltPalette.amber)
                }
                if coordinator.isReadyToGuardOnNextLock {
                    return ("READY", VoltPalette.emerald)
                }
                return ("STANDBY", .secondary)
            }
        }()

        return HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 5.5, height: 5.5)
            Text(label)
                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                .tracking(0.5)
                .foregroundStyle(color == .secondary ? .secondary : color)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .liquidGlassCapsule(tint: color == .secondary ? nil : color.opacity(0.20))
        .animation(.snappy(duration: 0.24), value: label)
    }

    // MARK: - Controls Card

    private var controlsCard: some View {
        VStack(spacing: 0) {
            // Auto-Arm Toggle
            HStack(spacing: 10) {
                Image(systemName: "lock.rotation")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(coordinator.settings.autoArmOnLock ? VoltPalette.emerald : .secondary)
                    .frame(width: 18)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Auto-Arm on Lock")
                        .font(.system(size: 12.5, weight: .medium))
                    Text("Guard automatically on AC power")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle("", isOn: $coordinator.settings.autoArmOnLock)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .tint(VoltPalette.emerald)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9.5)

            Divider()
                .opacity(0.45)
                .padding(.leading, 39)

            // Arm Once Toggle
            HStack(spacing: 10) {
                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(coordinator.armOnceQueued ? VoltPalette.amber : .secondary)
                    .frame(width: 18)

                VStack(alignment: .leading, spacing: 1) {
                    Text("Arm Next Lock Once")
                        .font(.system(size: 12.5, weight: .medium))
                    Text(
                        coordinator.settings.autoArmOnLock
                            ? "Already covered by Auto-Arm"
                            : "One-shot guard for next lock"
                    )
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                }

                Spacer()

                Toggle(
                    "",
                    isOn: Binding(
                        get: { coordinator.armOnceQueued },
                        set: { _ in
                            withAnimation(.snappy(duration: 0.22)) {
                                coordinator.toggleArmOnce()
                            }
                        }
                    )
                )
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(VoltPalette.amber)
                .disabled(coordinator.settings.autoArmOnLock)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 9.5)
            .opacity(coordinator.settings.autoArmOnLock ? 0.52 : 1.0)

            Divider()
                .opacity(0.45)
                .padding(.leading, 39)

            // Trigger Delay (Morphing Liquid Glass Pill Selector)
            HStack(spacing: 10) {
                Image(systemName: "timer")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 18)

                Text("Trigger Delay")
                    .font(.system(size: 12.5, weight: .medium))

                Spacer()

                AdaptiveGlassGroup(spacing: 2) {
                    HStack(spacing: 2) {
                        ForEach(delayOptions, id: \.self) { seconds in
                            let isSelected = coordinator.settings.triggerDelaySeconds == seconds
                            Button {
                                withAnimation(.snappy(duration: 0.25)) {
                                    coordinator.settings.triggerDelaySeconds = seconds
                                }
                            } label: {
                                Text("\(seconds)s")
                                    .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(isSelected ? .primary : .secondary)
                                    .frame(width: 30, height: 22)
                                    .background {
                                        if isSelected {
                                            Capsule()
                                                .fill(Color.clear)
                                                .liquidGlassCapsule(interactive: true)
                                                .matchedGeometryEffect(id: "delay-pill", in: delayNamespace)
                                                .adaptiveGlassID("delay-pill", in: delayNamespace)
                                        }
                                    }
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(seconds == 0 ? "Instant trigger" : "\(seconds) second delay")
                        }
                    }
                    .padding(2.5)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(0.06))
                    )
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8.5)
        }
        .contentPlate(cornerRadius: 14)
    }

    // MARK: - Recent Activity Row

    private func recentActivityRow(_ event: IncidentEvent) -> some View {
        Button {
            onOpenSettings(.activity)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(VoltPalette.color(for: event.kind))
                    .frame(width: 6.5, height: 6.5)

                Text(event.kind.title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer()

                Text(event.timestamp, style: .relative)
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)

                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .contentPlate(cornerRadius: 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Last event: \(event.kind.title). Open activity log.")
    }

    // MARK: - Footer (Native Liquid Glass Action Buttons)

    private var footerBar: some View {
        AdaptiveGlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                Button {
                    withAnimation(.snappy(duration: 0.22)) {
                        coordinator.toggleTestAlarm(duration: 3.0)
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: coordinator.isTestingAlarm ? "stop.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .adaptiveSymbolReplace()
                        Text(coordinator.isTestingAlarm ? "Stop Test" : "Test Alarm")
                            .font(.system(size: 12.5, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 2)
                }
                .adaptiveGlassButton(
                    prominent: coordinator.isTestingAlarm,
                    tint: coordinator.isTestingAlarm ? VoltPalette.crimson : nil
                )
                .controlSize(.regular)
                .disabled(coordinator.state.isAlarming)
                .help("Preview alarm for 3 seconds at safe volume")

                Button {
                    coordinator.shutdown()
                    NSApplication.shared.terminate(nil)
                } label: {
                    Text("Quit")
                        .font(.system(size: 12.5, weight: .medium))
                        .padding(.horizontal, 4)
                        .padding(.vertical, 2)
                }
                .adaptiveGlassButton(prominent: false)
                .controlSize(.regular)
                .keyboardShortcut("q", modifiers: .command)
            }
        }
    }
}

private struct PopoverBackdropModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            // macOS 26+ MenuBarExtra(.window) provides native Liquid Glass backing.
            // Keep root clear so optical lensing works without double-blurring.
            content
        } else {
            content.background(.ultraThinMaterial)
        }
    }
}
