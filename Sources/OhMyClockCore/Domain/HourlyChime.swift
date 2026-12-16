import Foundation

/// Subtle top-of-hour reminder mode.
public enum HourlyChimeMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case off
    case visualPulse
    case subtleSound

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .off: return L10n.t("chime.off")
        case .visualPulse: return L10n.t("chime.visualPulse")
        case .subtleSound: return L10n.t("chime.subtleSound")
        }
    }
}

/// Pure, deterministic top-of-hour detector with per-hour deduplication.
public struct HourlyChimeDetector: Equatable, Sendable {
    public private(set) var lastTriggeredHourKey: String?

    public init(lastTriggeredHourKey: String? = nil) {
        self.lastTriggeredHourKey = lastTriggeredHourKey
    }

    /// Returns `true` exactly once per top-of-hour window (`minute == 0 && second <= 5`).
    public mutating func shouldTrigger(snapshot: TimeSnapshot, mode: HourlyChimeMode) -> Bool {
        guard mode != .off else { return false }
        guard snapshot.minute == 0 && snapshot.second <= 5 else { return false }

        let hourKey = "\(snapshot.year)-\(snapshot.month)-\(snapshot.day)-\(snapshot.hour24)"
        guard lastTriggeredHourKey != hourKey else { return false }
        lastTriggeredHourKey = hourKey
        return true
    }

    public mutating func reset() {
        lastTriggeredHourKey = nil
    }
}
