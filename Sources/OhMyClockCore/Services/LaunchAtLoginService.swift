import Foundation
import Observation
import ServiceManagement

/// Thin adapter around macOS native `SMAppService.mainApp` for Launch at Login.
/// Zero custom LaunchAgents plists; respects macOS System Settings -> Login Items natively.
@MainActor
@Observable
public final class LaunchAtLoginService {
    public private(set) var isEnabled: Bool = false
    public private(set) var lastErrorMessage: String?

    public init() {
        refresh()
    }

    public func refresh() {
        isEnabled = SMAppService.mainApp.status == .enabled
    }

    public func setEnabled(_ enabled: Bool) {
        lastErrorMessage = nil
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            refresh()
        } catch {
            lastErrorMessage = error.localizedDescription
            refresh()
        }
    }
}
