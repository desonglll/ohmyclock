import AppKit
import Foundation

/// Policy controlling automatic transition to StandBy Night Red.
public enum NightModePolicy: String, CaseIterable, Identifiable, Codable, Sendable {
    case off
    case followSystemAppearance
    case scheduled

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .off: return L10n.t("nightMode.off")
        case .followSystemAppearance: return L10n.t("nightMode.system")
        case .scheduled: return L10n.t("nightMode.scheduled")
        }
    }
}

/// Pure, deterministic resolver for Auto Night Red mode.
public enum NightModeResolver {
    public static let defaultStartHour: Int = 22
    public static let defaultEndHour: Int = 7

    /// Evaluates whether night mode is active for the given hour (`0...23`), handling overnight ranges (e.g. 22 -> 7).
    public static func isNightHour(
        _ hour: Int,
        startHour: Int = defaultStartHour,
        endHour: Int = defaultEndHour
    ) -> Bool {
        if startHour == endHour {
            return false
        }
        if startHour > endHour {
            return hour >= startHour || hour < endHour
        } else {
            return hour >= startHour && hour < endHour
        }
    }

    /// Resolves the effective clock theme given user preferences, clock time, and macOS appearance.
    public static func effectiveTheme(
        baseTheme: ClockTheme,
        policy: NightModePolicy,
        date: Date = Date(),
        isSystemDark: Bool,
        calendar: Calendar = .current,
        startHour: Int = defaultStartHour,
        endHour: Int = defaultEndHour
    ) -> ClockTheme {
        switch policy {
        case .off:
            return baseTheme
        case .followSystemAppearance:
            return isSystemDark ? .nightRed : baseTheme
        case .scheduled:
            let hour = calendar.component(.hour, from: date)
            return isNightHour(hour, startHour: startHour, endHour: endHour) ? .nightRed : baseTheme
        }
    }

    /// Reads current macOS system appearance safely on the main actor.
    @MainActor
    public static func currentSystemIsDark() -> Bool {
        NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
}
