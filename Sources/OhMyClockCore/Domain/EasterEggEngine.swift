import Foundation
import Observation

/// Category of a subtle, tasteful Easter Egg moment.
public enum EasterEggKind: String, Codable, Equatable, Sendable {
    case speedTier
    case milestone
    case iconicTime
    case lateNight
}

/// Immutable payload displayed inside the minimal obsidian Easter Egg capsule.
public struct EasterEggEvent: Equatable, Identifiable, Sendable {
    public let id: String
    public let kind: EasterEggKind
    public let symbolName: String
    public let title: String
    public let subtitle: String

    public init(
        id: String,
        kind: EasterEggKind,
        symbolName: String,
        title: String,
        subtitle: String
    ) {
        self.id = id
        self.kind = kind
        self.symbolName = symbolName
        self.title = title
        self.subtitle = subtitle
    }
}

/// Evaluates typing speed tiers, keystroke milestones, and iconic clock moments with strict
/// per-day deduplication and anti-spam cooldowns so surprises always feel rare and refined.
@MainActor
@Observable
public final class EasterEggEngine {
    public private(set) var activeEgg: EasterEggEvent?
    public private(set) var isVisible: Bool = false

    public var onVisibilityChanged: (() -> Void)?

    private var triggeredIDsToday: Set<String> = []
    private var activeDateKey: String
    private var lastTriggerTime: Date = .distantPast
    private var dismissTask: Task<Void, Never>?
    private var previewIndex: Int = 0

    /// Minimum seconds between any two automatic Easter Eggs so they never feel noisy.
    public let globalCooldownSeconds: TimeInterval

    /// Minimum keystrokes recorded today before speed-tier eggs can trigger (avoids cold-start spikes).
    public let minimumKeystrokesForSpeedEgg: Int

    public init(
        globalCooldownSeconds: TimeInterval = 45.0,
        minimumKeystrokesForSpeedEgg: Int = 25,
        now: Date = Date()
    ) {
        self.globalCooldownSeconds = globalCooldownSeconds
        self.minimumKeystrokesForSpeedEgg = minimumKeystrokesForSpeedEgg
        self.activeDateKey = TypingStatsArchive.dateKey(for: now)
    }

    /// Evaluates typing speed and milestone Easter Eggs after a keystroke burst.
    @discardableResult
    public func evaluateTyping(
        currentKPM: Int,
        todayKeystrokes: Int,
        isActivelyTyping: Bool,
        enabled: Bool,
        now: Date = Date()
    ) -> EasterEggEvent? {
        guard enabled else { return nil }
        rolloverIfNewDay(now: now)
        guard isCooldownElapsed(now: now) else { return nil }

        // 1. Daily keystroke milestones (rare, celebratory)
        if let milestoneEgg = matchingMilestoneEgg(todayKeystrokes: todayKeystrokes) {
            return present(milestoneEgg, now: now, recordDaily: true)
        }

        // 2. Typing speed tiers (require enough keystrokes to confirm sustained rhythm)
        if isActivelyTyping && todayKeystrokes >= minimumKeystrokesForSpeedEgg,
           let speedEgg = matchingSpeedEgg(currentKPM: currentKPM) {
            return present(speedEgg, now: now, recordDaily: true)
        }

        return nil
    }

    /// Evaluates rare iconic times (09:41 Cupertino, 10:24, 11:11, 13:37, 22:22, 00:00) and gentle late-night care.
    @discardableResult
    public func evaluateTime(
        snapshot: TimeSnapshot,
        isActivelyTyping: Bool,
        enabled: Bool,
        now: Date = Date()
    ) -> EasterEggEvent? {
        guard enabled else { return nil }
        rolloverIfNewDay(now: now)
        guard isCooldownElapsed(now: now) else { return nil }

        if let iconicEgg = matchingIconicTimeEgg(hour: snapshot.hour24, minute: snapshot.minute) {
            return present(iconicEgg, now: now, recordDaily: true)
        }

        if isActivelyTyping && snapshot.hour24 >= 2 && snapshot.hour24 <= 4 {
            let lateNight = EasterEggEvent(
                id: "time.lateNight",
                kind: .lateNight,
                symbolName: "moon.stars.fill",
                title: L10n.t("egg.lateNight.title"),
                subtitle: L10n.t("egg.lateNight.subtitle")
            )
            if !triggeredIDsToday.contains(lateNight.id) {
                return present(lateNight, now: now, recordDaily: true)
            }
        }

        return nil
    }

    /// Triggers a curated sample Easter Egg on demand from Preferences so the user can preview the look.
    @discardableResult
    public func triggerPreview(now: Date = Date()) -> EasterEggEvent {
        let samples: [EasterEggEvent] = [
            EasterEggEvent(
                id: "preview.0941",
                kind: .iconicTime,
                symbolName: "sparkles",
                title: L10n.t("egg.time0941.title"),
                subtitle: L10n.t("egg.time0941.subtitle")
            ),
            EasterEggEvent(
                id: "preview.supersonic",
                kind: .speedTier,
                symbolName: "bolt.fill",
                title: L10n.tf("egg.speed.supersonic.title", 268),
                subtitle: L10n.t("egg.speed.supersonic.subtitle")
            ),
            EasterEggEvent(
                id: "preview.milestone",
                kind: .milestone,
                symbolName: "crown.fill",
                title: L10n.t("egg.milestone1000.title"),
                subtitle: L10n.t("egg.milestone1000.subtitle")
            ),
            EasterEggEvent(
                id: "preview.1024",
                kind: .iconicTime,
                symbolName: "command",
                title: L10n.t("egg.time1024.title"),
                subtitle: L10n.t("egg.time1024.subtitle")
            )
        ]

        let egg = samples[previewIndex % samples.count]
        previewIndex += 1
        return present(egg, now: now, recordDaily: false)
    }

    public func presentCustom(_ egg: EasterEggEvent, now: Date = Date()) {
        _ = present(egg, now: now, recordDaily: false)
    }

    public func dismiss() {
        dismissTask?.cancel()
        dismissTask = nil
        isVisible = false
        onVisibilityChanged?()
    }

    // MARK: - Catalog Matching

    private func matchingSpeedEgg(currentKPM: Int) -> EasterEggEvent? {
        if currentKPM >= 340 {
            let id = "speed.mach"
            guard !triggeredIDsToday.contains(id) else { return nil }
            return EasterEggEvent(
                id: id,
                kind: .speedTier,
                symbolName: "flame.fill",
                title: L10n.tf("egg.speed.mach.title", currentKPM),
                subtitle: L10n.t("egg.speed.mach.subtitle")
            )
        }
        if currentKPM >= 260 {
            let id = "speed.supersonic"
            guard !triggeredIDsToday.contains(id) else { return nil }
            return EasterEggEvent(
                id: id,
                kind: .speedTier,
                symbolName: "bolt.fill",
                title: L10n.tf("egg.speed.supersonic.title", currentKPM),
                subtitle: L10n.t("egg.speed.supersonic.subtitle")
            )
        }
        if currentKPM >= 180 {
            let id = "speed.flow"
            guard !triggeredIDsToday.contains(id) else { return nil }
            return EasterEggEvent(
                id: id,
                kind: .speedTier,
                symbolName: "sparkle",
                title: L10n.tf("egg.speed.flow.title", currentKPM),
                subtitle: L10n.t("egg.speed.flow.subtitle")
            )
        }
        return nil
    }

    private func matchingMilestoneEgg(todayKeystrokes: Int) -> EasterEggEvent? {
        let milestones: [(Int, String, String, String, String)] = [
            (10_000, "milestone.10000", "crown.fill", "egg.milestone10000.title", "egg.milestone10000.subtitle"),
            (5_000, "milestone.5000", "diamond.fill", "egg.milestone5000.title", "egg.milestone5000.subtitle"),
            (1_000, "milestone.1000", "star.fill", "egg.milestone1000.title", "egg.milestone1000.subtitle")
        ]

        for (threshold, id, symbol, titleKey, subtitleKey) in milestones {
            if todayKeystrokes >= threshold && !triggeredIDsToday.contains(id) {
                return EasterEggEvent(
                    id: id,
                    kind: .milestone,
                    symbolName: symbol,
                    title: L10n.t(titleKey),
                    subtitle: L10n.t(subtitleKey)
                )
            }
        }
        return nil
    }

    private func matchingIconicTimeEgg(hour: Int, minute: Int) -> EasterEggEvent? {
        switch (hour, minute) {
        case (9, 41):
            return uniqueTimeEgg(id: "time.0941", symbol: "sparkles", titleKey: "egg.time0941.title", subtitleKey: "egg.time0941.subtitle")
        case (10, 24):
            return uniqueTimeEgg(id: "time.1024", symbol: "command", titleKey: "egg.time1024.title", subtitleKey: "egg.time1024.subtitle")
        case (11, 11):
            return uniqueTimeEgg(id: "time.1111", symbol: "sparkle", titleKey: "egg.time1111.title", subtitleKey: "egg.time1111.subtitle")
        case (13, 37):
            return uniqueTimeEgg(id: "time.1337", symbol: "terminal.fill", titleKey: "egg.time1337.title", subtitleKey: "egg.time1337.subtitle")
        case (22, 22):
            return uniqueTimeEgg(id: "time.2222", symbol: "moon.stars.fill", titleKey: "egg.time2222.title", subtitleKey: "egg.time2222.subtitle")
        case (0, 0):
            return uniqueTimeEgg(id: "time.0000", symbol: "moon.fill", titleKey: "egg.time0000.title", subtitleKey: "egg.time0000.subtitle")
        default:
            return nil
        }
    }

    private func uniqueTimeEgg(
        id: String,
        symbol: String,
        titleKey: String,
        subtitleKey: String
    ) -> EasterEggEvent? {
        guard !triggeredIDsToday.contains(id) else { return nil }
        return EasterEggEvent(
            id: id,
            kind: .iconicTime,
            symbolName: symbol,
            title: L10n.t(titleKey),
            subtitle: L10n.t(subtitleKey)
        )
    }

    // MARK: - Presentation & Cooldown

    private func present(_ egg: EasterEggEvent, now: Date, recordDaily: Bool) -> EasterEggEvent {
        if recordDaily {
            triggeredIDsToday.insert(egg.id)
            lastTriggerTime = now
        }
        activeEgg = egg
        isVisible = true
        onVisibilityChanged?()
        scheduleAutoDismiss()
        return egg
    }

    private func scheduleAutoDismiss() {
        dismissTask?.cancel()
        dismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 3_800_000_000)
            guard !Task.isCancelled, let self else { return }
            self.isVisible = false
            self.onVisibilityChanged?()
        }
    }

    private func isCooldownElapsed(now: Date) -> Bool {
        now.timeIntervalSince(lastTriggerTime) >= globalCooldownSeconds
    }

    private func rolloverIfNewDay(now: Date) {
        let key = TypingStatsArchive.dateKey(for: now)
        if key != activeDateKey {
            activeDateKey = key
            triggeredIDsToday.removeAll(keepingCapacity: true)
        }
    }
}
