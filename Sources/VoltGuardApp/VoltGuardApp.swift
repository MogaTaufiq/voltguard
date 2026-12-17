import AppKit
import SwiftUI
import VoltGuardCore

@MainActor
final class VoltGuardAppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = GuardCoordinator()
    let settingsController = SettingsWindowController()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        ProcessInfo.processInfo.disableAutomaticTermination("VoltGuard continuously monitors power and lock state")
        ProcessInfo.processInfo.disableSuddenTermination()
        coordinator.start()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        settingsController.show(coordinator: coordinator, tab: .general)
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.shutdown()
    }
}

@main
struct VoltGuardApp: App {
    @NSApplicationDelegateAdaptor(VoltGuardAppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverView(
                coordinator: appDelegate.coordinator,
                onOpenSettings: { tab in
                    appDelegate.settingsController.show(
                        coordinator: appDelegate.coordinator,
                        tab: tab
                    )
                }
            )
        } label: {
            MenuBarIconView(coordinator: appDelegate.coordinator)
        }
        .menuBarExtraStyle(.window)
    }
}
