import SwiftUI
import VoltGuardCore

struct SettingsView: View {
    @ObservedObject var coordinator: GuardCoordinator
    @ObservedObject var tabState: SettingsTabState

    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 178, ideal: 186, max: 200)
        } detail: {
            detailContent
        }
        .navigationSplitViewStyle(.balanced)
        .frame(minWidth: 620, minHeight: 480)
    }

    // MARK: - Native Floating Liquid Glass Sidebar (macOS 26+)

    private var sidebarContent: some View {
        VStack(spacing: 0) {
            // Brand header tucked neatly below window traffic lights
            HStack(spacing: 8) {
                Image(systemName: "bolt.shield.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(VoltPalette.emerald)
                    .frame(width: 26, height: 26)
                    .liquidGlass(tint: VoltPalette.emerald.opacity(0.22), in: Circle())

                VStack(alignment: .leading, spacing: 0) {
                    Text("VoltGuard")
                        .font(.system(size: 13, weight: .semibold))
                    Text("v0.1.0")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            List(SettingsTab.allCases, selection: Binding<SettingsTab?>(
                get: { tabState.selectedTab },
                set: { if let newTab = $0 { tabState.selectedTab = newTab } }
            )) { tab in
                HStack(spacing: 8) {
                    Image(systemName: tab.systemImage)
                        .font(.system(size: 13, weight: .medium))
                        .frame(width: 18)
                    Text(tab.title)
                        .font(.system(size: 13, weight: .medium))

                    Spacer()

                    if tab == .activity && !coordinator.incidents.isEmpty {
                        Text("\(coordinator.incidents.count)")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(Color.primary.opacity(0.08)))
                    }
                }
                .padding(.vertical, 2)
                .tag(tab)
            }
            .listStyle(.sidebar)

            // Live hardware telemetry footer pinned inside sidebar
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(VoltPalette.accent(for: coordinator))
                        .frame(width: 7, height: 7)
                    Text(sidebarStatusText)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.primary)
                }

                Text("\(coordinator.powerStatus.formattedSourceDetail) · \(coordinator.powerStatus.formattedBatteryDetail)")
                    .font(.system(size: 10.5))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .contentPlate(cornerRadius: 12)
            .padding(.horizontal, 10)
            .padding(.bottom, 12)
        }
    }

    private var sidebarStatusText: String {
        switch coordinator.state {
        case .alarming: return "Alarm Active"
        case .gracePeriod: return "Unplug Grace"
        case .armed: return "Protection Armed"
        case .idle:
            if coordinator.armOnceQueued { return "Arm Once Queued" }
            return coordinator.isReadyToGuardOnNextLock ? "Ready to Guard" : "Standby"
        }
    }

    // MARK: - Detail Canvas

    private var detailContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if tabState.selectedTab != .about {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(tabState.selectedTab.title)
                            .font(.system(size: 20, weight: .bold))
                        Text(tabState.selectedTab.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.bottom, 2)
                }

                switch tabState.selectedTab {
                case .general:
                    generalTab
                case .audio:
                    audioTab
                case .activity:
                    ActivityLogView(coordinator: coordinator)
                case .about:
                    aboutTab
                }
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .adaptiveConcentricContainer(cornerRadius: 20)
    }

    // MARK: - General Tab

    private var generalTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsSection(title: "Protection Behavior") {
                settingToggleRow(
                    title: "Auto-Arm on Lock",
                    subtitle: "Automatically arm VoltGuard whenever you lock your Mac while connected to AC power.",
                    tint: VoltPalette.emerald,
                    isOn: $coordinator.settings.autoArmOnLock
                )

                Divider().opacity(0.45)

                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Trigger Delay (Grace Period)")
                            .font(.system(size: 13, weight: .medium))
                        Text("Short buffer for loose USB-C / MagSafe cables. Choose Instant for zero delay.")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Picker("", selection: $coordinator.settings.triggerDelaySeconds) {
                        Text("Instant (0s)").tag(0)
                        Text("1 second").tag(1)
                        Text("2 seconds").tag(2)
                        Text("3 seconds").tag(3)
                        Text("5 seconds").tag(5)
                    }
                    .labelsHidden()
                    .frame(width: 122)
                }

                Divider().opacity(0.45)

                settingToggleRow(
                    title: "Confirmation Chime",
                    subtitle: "Play a subtle harmonic chime when protection arms so you know your Mac is guarded.",
                    tint: VoltPalette.emerald,
                    isOn: $coordinator.settings.confirmationChimeEnabled
                )
            }

            settingsSection(title: "Startup") {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Launch at Login")
                            .font(.system(size: 13, weight: .medium))
                        Text(launchAtLoginSubtitle)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle(
                        "",
                        isOn: Binding(
                            get: { coordinator.launchAtLoginStatus.isEnabled },
                            set: { coordinator.setLaunchAtLogin($0) }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .tint(VoltPalette.emerald)
                    .disabled(isLaunchAtLoginUnavailable)
                }

                if let error = coordinator.launchAtLoginError {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(VoltPalette.crimson)
                }
            }
        }
    }

    // MARK: - Audio & Guard Tab

    private var audioTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            settingsSection(title: "Alarm Sound Profile") {
                AdaptiveGlassGroup(spacing: 8) {
                    VStack(spacing: 8) {
                        ForEach(AlarmSoundProfile.allCases) { profile in
                            let isSelected = coordinator.settings.soundProfile == profile
                            let isPreviewing = coordinator.isTestingAlarm && isSelected

                            HStack(spacing: 10) {
                                Button {
                                    withAnimation(.snappy(duration: 0.22)) {
                                        coordinator.settings.soundProfile = profile
                                    }
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(isSelected ? VoltPalette.emerald : .secondary)
                                            .adaptiveSymbolReplace()

                                        VStack(alignment: .leading, spacing: 1.5) {
                                            Text(profile.displayName)
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            Text(profile.subtitle)
                                                .font(.system(size: 11))
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                Button {
                                    withAnimation(.snappy(duration: 0.2)) {
                                        coordinator.settings.soundProfile = profile
                                        coordinator.toggleTestAlarm(duration: 2.5)
                                    }
                                } label: {
                                    Image(systemName: isPreviewing ? "stop.fill" : "play.fill")
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .adaptiveSymbolReplace()
                                        .frame(width: 22, height: 18)
                                }
                                .adaptiveGlassButton(
                                    prominent: isPreviewing,
                                    tint: isPreviewing ? VoltPalette.crimson : nil
                                )
                                .controlSize(.small)
                                .help("Preview \(profile.displayName) at safe volume")
                            }
                            .padding(.vertical, 3)

                            if profile != AlarmSoundProfile.allCases.last {
                                Divider().opacity(0.35)
                            }
                        }
                    }
                }
            }

            settingsSection(title: "Tamper Resistance") {
                settingToggleRow(
                    title: "Force Built-in Speakers",
                    subtitle: "Routes full alarms directly to MacBook speakers so headphones or earbuds cannot silence them.",
                    tint: VoltPalette.emerald,
                    isOn: $coordinator.settings.forceBuiltInSpeakers
                )

                Divider().opacity(0.45)

                settingToggleRow(
                    title: "Lock System Volume at 100%",
                    subtitle: "Overrides mute and volume-down keys every 200ms until unlock, then restores your previous level.",
                    tint: VoltPalette.emerald,
                    isOn: $coordinator.settings.lockMaxVolume
                )
            }

            HStack(alignment: .top, spacing: 9) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .padding(.top, 1)
                Text("macOS hardware note: VoltGuard prevents idle sleep while armed, but closing the MacBook lid on battery may still trigger hardware clamshell sleep depending on system power settings.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .contentPlate(cornerRadius: 12)
        }
    }

    // MARK: - About Tab

    private var aboutTab: some View {
        VStack(spacing: 16) {
            Spacer(minLength: 24)

            ZStack {
                Image(systemName: "bolt.shield.fill")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(VoltPalette.emerald)
            }
            .frame(width: 78, height: 78)
            .liquidGlass(
                tint: VoltPalette.emerald.opacity(0.24),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )

            VStack(spacing: 4) {
                Text("VoltGuard")
                    .font(.system(size: 22, weight: .bold))
                Text("Lock your Mac. Guard your gear.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                Text("Version 0.1.0 (MVP) · Designed for macOS Liquid Glass")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.tertiary)
                    .padding(.top, 2)
            }

            AdaptiveGlassGroup(spacing: 8) {
                HStack(spacing: 8) {
                    pillBadge(icon: "wifi.slash", label: "100% Offline")
                    pillBadge(icon: "eye.slash", label: "Zero Telemetry")
                    pillBadge(icon: "chevron.left.forwardslash.chevron.right", label: "MIT Open Source")
                }
            }
            .padding(.top, 4)

            HStack(spacing: 6) {
                Text("Quick lock shortcut:")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                Text("⌃⌘Q")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .liquidGlassCapsule()
            }
            .padding(.top, 6)

            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Shared Helpers

    private func settingsSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.leading, 4)

            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(13)
            .contentPlate(cornerRadius: 14)
        }
    }

    private func settingToggleRow(
        title: String,
        subtitle: String,
        tint: Color,
        isOn: Binding<Bool>
    ) -> some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .tint(tint)
        }
    }

    private func pillBadge(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
            Text(label)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.vertical, 5.5)
        .liquidGlassCapsule()
    }

    private var isLaunchAtLoginUnavailable: Bool {
        if case .unavailable = coordinator.launchAtLoginStatus {
            return true
        }
        return false
    }

    private var launchAtLoginSubtitle: String {
        switch coordinator.launchAtLoginStatus {
        case .enabled:
            return "VoltGuard starts automatically in your menu bar when you sign in."
        case .disabled:
            return "Start VoltGuard automatically whenever your Mac boots."
        case .requiresApproval:
            return "Approval required in System Settings → General → Login Items."
        case .unavailable(let reason):
            return reason
        }
    }
}
