import Foundation

/// Activity-driven ergonomic break guard threshold.
/// Unlike rigid timers, it tracks genuine continuous typing bursts and auto-resets after a real rest gap.
public enum ErgonomicBreakInterval: Int, CaseIterable, Identifiable, Codable, Sendable {
    case off = 0
    case minutes45 = 45
    case minutes60 = 60

    public var id: Int { rawValue }

    public var displayName: String {
        switch self {
        case .off: return L10n.t("breakGuard.off")
        case .minutes45: return L10n.t("breakGuard.45m")
        case .minutes60: return L10n.t("breakGuard.60m")
        }
    }
}

/// Pure deterministic evaluator for continuous high-intensity typing bursts.
public struct ErgonomicBreakGuard: Equatable, Sendable {
    public private(set) var burstStartTime: Date?
    public private(set) var lastKeystrokeTime: Date?
    public private(set) var burstKeystrokes: Int = 0
    public private(set) var lastReminderTime: Date = .distantPast

    /// Resting for >= 3 minutes naturally resets the continuous burst counter.
    public let restResetGapSeconds: TimeInterval
    /// Minimum keystrokes in the burst so light browsing doesn't trigger a wrist-break nudge.
    public let minimumBurstKeystrokes: Int
    /// Minimum interval between repeated reminders if the user keeps typing.
    public let reminderCooldownSeconds: TimeInterval

    public init(
        restResetGapSeconds: TimeInterval = 180,
        minimumBurstKeystrokes: Int = 1_200,
        reminderCooldownSeconds: TimeInterval = 25 * 60
    ) {
        self.restResetGapSeconds = restResetGapSeconds
        self.minimumBurstKeystrokes = minimumBurstKeystrokes
        self.reminderCooldownSeconds = reminderCooldownSeconds
    }

    /// Records a keystroke and returns the continuous burst duration in minutes when a gentle break reminder should fire.
    public mutating func recordKeystroke(at now: Date, interval: ErgonomicBreakInterval) -> Int? {
        guard interval != .off else { return nil }

        if let last = lastKeystrokeTime, now.timeIntervalSince(last) >= restResetGapSeconds {
            burstStartTime = now
            burstKeystrokes = 0
        }

        if burstStartTime == nil {
            burstStartTime = now
        }

        lastKeystrokeTime = now
        burstKeystrokes += 1

        guard let start = burstStartTime else { return nil }
        let elapsedSeconds = now.timeIntervalSince(start)
        let thresholdSeconds = TimeInterval(interval.rawValue * 60)

        guard elapsedSeconds >= thresholdSeconds,
              burstKeystrokes >= minimumBurstKeystrokes,
              now.timeIntervalSince(lastReminderTime) >= reminderCooldownSeconds else {
            return nil
        }

        lastReminderTime = now
        return max(interval.rawValue, Int(round(elapsedSeconds / 60.0)))
    }

    public mutating func reset() {
        burstStartTime = nil
        lastKeystrokeTime = nil
        burstKeystrokes = 0
    }
}
