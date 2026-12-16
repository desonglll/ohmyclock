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

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            coordinator.windowController.handleURL(url)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.windowController.tearDown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

/// Compact reactive Menu Bar label supporting optional live readouts (Focus / KPM / Secondary Timezone).
private struct MenuBarStatusLabel: View {
    let settings: ClockSettings
    let keyMonitor: KeyMonitorService
    let focusTimer: FocusTimerEngine

    var body: some View {
        let iconName = keyMonitor.isPrivacyPaused ? "eye.slash.fill" : "clock.fill"

        switch settings.menuBarDisplayMode {
        case .iconOnly:
            Image(systemName: iconName)

        case .focusCountdown:
            HStack(spacing: 4) {
                Image(systemName: focusTimer.isActive ? "timer" : iconName)
                if focusTimer.isActive {
                    Text(focusTimer.formattedRemaining)
                        .monospacedDigit()
                }
            }

        case .liveKPM:
            HStack(spacing: 4) {
                Image(systemName: iconName)
                if !keyMonitor.isPrivacyPaused && keyMonitor.metrics.currentKPM > 0 {
                    Text("\(keyMonitor.metrics.currentKPM) KPM")
                        .monospacedDigit()
                }
            }

        case .secondaryTimezone:
            TimelineView(.periodic(from: .now, by: 15.0)) { context in
                let preset = settings.secondaryTimezonePreset
                let snap = TimeSnapshot(date: context.date, calendar: preset.calendar)
                let prefix = preset.badgeLabel.map { "\($0) " } ?? ""
                HStack(spacing: 4) {
                    Image(systemName: iconName)
                    Text("\(prefix)\(snap.hourString(uses24HourFormat: settings.uses24HourFormat)):\(snap.minuteString)")
                        .monospacedDigit()
                }
            }
        }
    }
}

@main
struct OhMyClockApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        let wc = appDelegate.coordinator.windowController

        MenuBarExtra {
            MenuBarMenuView(
                settings: appDelegate.coordinator.settings,
                keyMonitor: wc.keyMonitor,
                focusTimer: wc.focusTimer,
                launchAtLogin: wc.launchAtLogin,
                updateChecker: wc.updateChecker,
                availableDisplays: { wc.connectedDisplays() },
                onToggleVisibility: {
                    wc.toggleVisibility()
                },
                actions: wc.actions
            )
            .id(appDelegate.coordinator.settings.appLanguage)
        } label: {
            MenuBarStatusLabel(
                settings: appDelegate.coordinator.settings,
                keyMonitor: wc.keyMonitor,
                focusTimer: wc.focusTimer
            )
        }
        .menuBarExtraStyle(.menu)
    }
}
