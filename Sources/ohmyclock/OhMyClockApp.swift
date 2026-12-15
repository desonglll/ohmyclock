import AppKit
import OhMyClockCore
import SwiftUI

@MainActor
final class AppCoordinator {
    let settings: ClockSettings
    let windowController: ClockWindowController

    init() {
        let settings = ClockSettings()
        self.settings = settings
        self.windowController = ClockWindowController(settings: settings)
    }

    func launch() {
        NSApp.setActivationPolicy(.accessory)
        windowController.start()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = AppCoordinator()

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.launch()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.windowController.tearDown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct OhMyClockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("ohmyclock", systemImage: "clock.fill") {
            MenuBarMenuView(
                settings: appDelegate.coordinator.settings,
                keyMonitor: appDelegate.coordinator.windowController.keyMonitor,
                onToggleVisibility: {
                    appDelegate.coordinator.windowController.toggleVisibility()
                },
                actions: appDelegate.coordinator.windowController.actions
            )
        }
        .menuBarExtraStyle(.menu)
    }
}
