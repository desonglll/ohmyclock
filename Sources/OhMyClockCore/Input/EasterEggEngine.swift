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
                title: "深夜同行",
                subtitle: "夜深仍在赶路，记得早点休息"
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
                title: "09:41 · Cupertino Time",
                subtitle: "致敬经典发布时刻"
            ),
            EasterEggEvent(
                id: "preview.supersonic",
                kind: .speedTier,
                symbolName: "bolt.fill",
                title: "疾风骤雨 · 268 KPM",
                subtitle: "指尖起风，灵感全开"
            ),
            EasterEggEvent(
                id: "preview.milestone",
                kind: .milestone,
                symbolName: "crown.fill",
                title: "千键达成 · 1,000",
                subtitle: "专注的第一座小里程碑"
            ),
            EasterEggEvent(
                id: "preview.1024",
                kind: .iconicTime,
                symbolName: "command",
                title: "10:24 · 程序员时刻",
                subtitle: "致敬每一个 2¹⁰"
            )
        ]

        let egg = samples[previewIndex % samples.count]
        previewIndex += 1
        return present(egg, now: now, recordDaily: false)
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
                title: "超音速巡航 · \(currentKPM) KPM",
                subtitle: "键盘在发烫，状态拉满"
            )
        }
        if currentKPM >= 260 {
            let id = "speed.supersonic"
            guard !triggeredIDsToday.contains(id) else { return nil }
            return EasterEggEvent(
                id: id,
                kind: .speedTier,
                symbolName: "bolt.fill",
                title: "疾风骤雨 · \(currentKPM) KPM",
                subtitle: "指尖起风，灵感全开"
            )
        }
        if currentKPM >= 180 {
            let id = "speed.flow"
            guard !triggeredIDsToday.contains(id) else { return nil }
            return EasterEggEvent(
                id: id,
                kind: .speedTier,
                symbolName: "sparkle",
                title: "进入心流 · \(currentKPM) KPM",
                subtitle: "节奏稳如精密机械表"
            )
        }
        return nil
    }

    private func matchingMilestoneEgg(todayKeystrokes: Int) -> EasterEggEvent? {
        let milestones: [(Int, String, String, String, String)] = [
            (10_000, "milestone.10000", "crown.fill", "万键大师 · 10,000", "今日万次击键达成，记得活动手腕"),
            (5_000, "milestone.5000", "diamond.fill", "五千旅途 · 5,000", "今天已经写下不少精彩内容"),
            (1_000, "milestone.1000", "star.fill", "千键达成 · 1,000", "今日专注的第一座小里程碑")
        ]

        for (threshold, id, symbol, title, subtitle) in milestones {
            if todayKeystrokes >= threshold && !triggeredIDsToday.contains(id) {
                return EasterEggEvent(
                    id: id,
                    kind: .milestone,
                    symbolName: symbol,
                    title: title,
                    subtitle: subtitle
                )
            }
        }
        return nil
    }

    private func matchingIconicTimeEgg(hour: Int, minute: Int) -> EasterEggEvent? {
        switch (hour, minute) {
        case (9, 41):
            return uniqueTimeEgg(
                id: "time.0941",
                symbol: "sparkles",
                title: "09:41 · Cupertino Time",
                subtitle: "致敬经典发布时刻"
            )
        case (10, 24):
            return uniqueTimeEgg(
                id: "time.1024",
                symbol: "command",
                title: "10:24 · 程序员时刻",
                subtitle: "致敬每一个 2¹⁰"
            )
        case (11, 11):
            return uniqueTimeEgg(
                id: "time.1111",
                symbol: "sparkle",
                title: "11:11 · 对称时刻",
                subtitle: "此刻万物刚好对齐"
            )
        case (13, 37):
            return uniqueTimeEgg(
                id: "time.1337",
                symbol: "terminal.fill",
                title: "13:37 · Hacker Hour",
                subtitle: "专注敲代码的黄金一分钟"
            )
        case (22, 22):
            return uniqueTimeEgg(
                id: "time.2222",
                symbol: "moon.stars.fill",
                title: "22:22 · 晚安对称",
                subtitle: "今晚的节奏刚刚好"
            )
        case (0, 0):
            return uniqueTimeEgg(
                id: "time.0000",
                symbol: "moon.fill",
                title: "00:00 · 午夜零点",
                subtitle: "新的一天，万籁俱寂"
            )
        default:
            return nil
        }
    }

    private func uniqueTimeEgg(
        id: String,
        symbol: String,
        title: String,
        subtitle: String
    ) -> EasterEggEvent? {
        guard !triggeredIDsToday.contains(id) else { return nil }
        return EasterEggEvent(
            id: id,
            kind: .iconicTime,
            symbolName: symbol,
            title: title,
            subtitle: subtitle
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
