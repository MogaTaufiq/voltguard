import AppKit
import SwiftUI
import VoltGuardCore

public enum SettingsTab: String, CaseIterable, Identifiable, Hashable {
    case general
    case audio
    case activity
    case about

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .general: return "General"
        case .audio: return "Audio & Guard"
        case .activity: return "Activity"
        case .about: return "About"
        }
    }

    public var subtitle: String {
        switch self {
        case .general: return "Arming behavior, trigger tolerance, and login startup."
        case .audio: return "Alarm sound profile and CoreAudio tamper resistance."
        case .activity: return "Local event timeline stored privately on this Mac."
        case .about: return "Native open-source charger security for macOS."
        }
    }

    public var systemImage: String {
        switch self {
        case .general: return "slider.horizontal.3"
        case .audio: return "speaker.wave.3.fill"
        case .activity: return "clock.arrow.trianglehead.counterclockwise.rotate.90"
        case .about: return "bolt.shield.fill"
        }
    }
}

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private weak var coordinator: GuardCoordinator?
    private let selectedTabState = SettingsTabState()

    func show(coordinator: GuardCoordinator, tab: SettingsTab = .general) {
        self.coordinator = coordinator
        selectedTabState.selectedTab = tab

        if let existing = window {
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let rootView = SettingsView(
            coordinator: coordinator,
            tabState: selectedTabState
        )
        let hostingController = NSHostingController(rootView: rootView)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 500),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "VoltGuard Settings"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.toolbarStyle = .unified
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 600, height: 460)
        window.contentViewController = hostingController
        window.delegate = self
        window.center()

        self.window = window
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        coordinator?.stopTestAlarm()
    }
}

@MainActor
final class SettingsTabState: ObservableObject {
    @Published var selectedTab: SettingsTab = .general
}
