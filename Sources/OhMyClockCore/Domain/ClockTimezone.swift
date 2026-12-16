import Foundation

/// Quick World Clock / Timezone presets backed by standard IANA `TimeZone` identifiers.
public enum ClockTimezonePreset: String, CaseIterable, Identifiable, Codable, Sendable {
    case system
    case utc
    case cupertino
    case newYork
    case london
    case tokyo
    case singapore
    case sydney

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .system: return L10n.t("timezone.system")
        case .utc: return L10n.t("timezone.utc")
        case .cupertino: return L10n.t("timezone.cupertino")
        case .newYork: return L10n.t("timezone.newYork")
        case .london: return L10n.t("timezone.london")
        case .tokyo: return L10n.t("timezone.tokyo")
        case .singapore: return L10n.t("timezone.singapore")
        case .sydney: return L10n.t("timezone.sydney")
        }
    }

    /// Subtle badge displayed on the clock face only when a non-local timezone is active.
    public var badgeLabel: String? {
        switch self {
        case .system: return nil
        case .utc: return "UTC"
        case .cupertino: return "PT"
        case .newYork: return "ET"
        case .london: return "LDN"
        case .tokyo: return "JST"
        case .singapore: return "SGT"
        case .sydney: return "SYD"
        }
    }

    public var timeZone: TimeZone {
        switch self {
        case .system:
            return .current
        case .utc:
            return TimeZone(identifier: "UTC") ?? TimeZone(secondsFromGMT: 0)!
        case .cupertino:
            return TimeZone(identifier: "America/Los_Angeles") ?? .current
        case .newYork:
            return TimeZone(identifier: "America/New_York") ?? .current
        case .london:
            return TimeZone(identifier: "Europe/London") ?? .current
        case .tokyo:
            return TimeZone(identifier: "Asia/Tokyo") ?? .current
        case .singapore:
            return TimeZone(identifier: "Asia/Singapore") ?? .current
        case .sydney:
            return TimeZone(identifier: "Australia/Sydney") ?? .current
        }
    }

    public var calendar: Calendar {
        var cal = Calendar.current
        cal.timeZone = timeZone
        return cal
    }
}
