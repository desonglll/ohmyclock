import Foundation

/// Optional live mini-readout displayed next to the macOS Menu Bar icon.
public enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case iconOnly
    case focusCountdown
    case liveKPM
    case secondaryTimezone

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .iconOnly: return L10n.t("menubar.mode.iconOnly")
        case .focusCountdown: return L10n.t("menubar.mode.focus")
        case .liveKPM: return L10n.t("menubar.mode.liveKPM")
        case .secondaryTimezone: return L10n.t("menubar.mode.secondaryTimezone")
        }
    }
}

/// Idle threshold before automatically entering Fullscreen StandBy mode.
public enum AutoStandByIdleMinutes: Int, CaseIterable, Identifiable, Codable, Sendable {
    case off = 0
    case minutes3 = 3
    case minutes5 = 5
    case minutes10 = 10
    case minutes15 = 15

    public var id: Int { rawValue }

    public var displayName: String {
        switch self {
        case .off: return L10n.t("autoStandBy.off")
        case .minutes3: return L10n.tf("autoStandBy.minutes", 3)
        case .minutes5: return L10n.tf("autoStandBy.minutes", 5)
        case .minutes10: return L10n.tf("autoStandBy.minutes", 10)
        case .minutes15: return L10n.tf("autoStandBy.minutes", 15)
        }
    }

    public var idleThresholdSeconds: TimeInterval {
        TimeInterval(rawValue * 60)
    }
}

/// Optional side-by-side companion widget in Fullscreen StandBy mode (inspired by iPhone StandBy horizontal 2-widget layout).
public enum StandByWidgetMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case clockOnly
    case typingAndFocus
    case secondaryClock

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .clockOnly: return L10n.t("standBy.widget.clockOnly")
        case .typingAndFocus: return L10n.t("standBy.widget.typingAndFocus")
        case .secondaryClock: return L10n.t("standBy.widget.secondaryClock")
        }
    }
}

/// Destructive typing data clear scope protected by two-step user confirmation.
public enum ClearTypingDataScope: String, CaseIterable, Identifiable, Sendable {
    case last24Hours
    case allData

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .last24Hours: return L10n.t("clearData.scope.last24h")
        case .allData: return L10n.t("clearData.scope.all")
        }
    }
}

/// Micro-report produced when a Focus Timer session completes, pairing focus duration with typing telemetry.
public struct FocusSessionCompletionReport: Equatable, Identifiable, Sendable {
    public let id: String
    public let durationMinutes: Int
    public let keystrokesDuringSession: Int
    public let averageKPM: Int
    public let completedAt: Date

    public init(
        durationMinutes: Int,
        keystrokesDuringSession: Int,
        averageKPM: Int,
        completedAt: Date = Date()
    ) {
        self.id = "focus-report-\(Int(completedAt.timeIntervalSince1970))"
        self.durationMinutes = max(1, durationMinutes)
        self.keystrokesDuringSession = max(0, keystrokesDuringSession)
        self.averageKPM = max(0, averageKPM)
        self.completedAt = completedAt
    }
}
