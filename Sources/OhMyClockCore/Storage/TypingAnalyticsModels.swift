import Foundation

/// Rich, privacy-safe typing analytics models structured for future charts, heatmaps, and dashboards.
/// Never stores raw typed text sequences — only aggregated counts, histograms, per-app totals, and minute speed samples.

public struct AppTypingRecord: Codable, Equatable, Sendable {
    public var bundleIdentifier: String
    public var appName: String
    public var keystrokes: Int
    public var shortcuts: Int
    public var activeSeconds: Int

    public init(
        bundleIdentifier: String,
        appName: String,
        keystrokes: Int = 0,
        shortcuts: Int = 0,
        activeSeconds: Int = 0
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.keystrokes = keystrokes
        self.shortcuts = shortcuts
        self.activeSeconds = activeSeconds
    }
}

/// Minute-level active speed sample (`minuteOfDay` in `0...1439`) for intraday KPM/WPM timeline graphs.
public struct KPMSample: Codable, Equatable, Sendable {
    public var minuteOfDay: Int
    public var keystrokes: Int
    public var peakKPM: Int
    public var peakWPM: Int
    public var primaryApp: String?

    public init(
        minuteOfDay: Int,
        keystrokes: Int = 0,
        peakKPM: Int = 0,
        peakWPM: Int = 0,
        primaryApp: String? = nil
    ) {
        self.minuteOfDay = minuteOfDay
        self.keystrokes = keystrokes
        self.peakKPM = peakKPM
        self.peakWPM = peakWPM
        self.primaryApp = primaryApp
    }
}

/// Per-key inter-key latency & error proxy tracked using keybr.com's Exponential Moving Average (`makeFilter`).
public struct KeyLatencyStats: Codable, Equatable, Sendable {
    public var sampleCount: Int
    public var missProxyCount: Int
    public var filteredTimeToTypeMs: Double
    public var bestTimeToTypeMs: Double

    public init(
        sampleCount: Int = 0,
        missProxyCount: Int = 0,
        filteredTimeToTypeMs: Double = 0,
        bestTimeToTypeMs: Double = 0
    ) {
        self.sampleCount = sampleCount
        self.missProxyCount = missProxyCount
        self.filteredTimeToTypeMs = filteredTimeToTypeMs
        self.bestTimeToTypeMs = bestTimeToTypeMs
    }

    /// Updates exponentially smoothed latency (`alpha = 0.12`, inspired by keybr.com's `makeFilter(0.1)`).
    public mutating func recordSample(latencyMs: Double, alpha: Double = 0.12) {
        guard latencyMs >= 25.0 && latencyMs <= 1500.0 else { return }
        sampleCount += 1
        if sampleCount == 1 || filteredTimeToTypeMs <= 0 {
            filteredTimeToTypeMs = latencyMs
            bestTimeToTypeMs = latencyMs
        } else {
            filteredTimeToTypeMs = alpha * latencyMs + (1.0 - alpha) * filteredTimeToTypeMs
            bestTimeToTypeMs = min(bestTimeToTypeMs, filteredTimeToTypeMs)
        }
    }

    public mutating func merge(with other: KeyLatencyStats) {
        let totalN = sampleCount + other.sampleCount
        if totalN > 0 {
            let weighted = (filteredTimeToTypeMs * Double(sampleCount) + other.filteredTimeToTypeMs * Double(other.sampleCount)) / Double(totalN)
            filteredTimeToTypeMs = weighted
        }
        if bestTimeToTypeMs <= 0 {
            bestTimeToTypeMs = other.bestTimeToTypeMs
        } else if other.bestTimeToTypeMs > 0 {
            bestTimeToTypeMs = min(bestTimeToTypeMs, other.bestTimeToTypeMs)
        }
        sampleCount = totalN
        missProxyCount += other.missProxyCount
    }
}

/// Privacy-safe 2-letter alphabetic bigram count & EMA transition latency (e.g. "TH", "ER")
/// for Same-Finger Bigram (SFB) and multi-layout ergonomic simulation.
public struct BigramStats: Codable, Equatable, Sendable {
    public var count: Int
    public var filteredLatencyMs: Double

    public init(count: Int = 0, filteredLatencyMs: Double = 0) {
        self.count = count
        self.filteredLatencyMs = filteredLatencyMs
    }

    public mutating func recordSample(latencyMs: Double, alpha: Double = 0.15) {
        guard latencyMs >= 25.0 && latencyMs <= 1500.0 else { return }
        count += 1
        if count == 1 || filteredLatencyMs <= 0 {
            filteredLatencyMs = latencyMs
        } else {
            filteredLatencyMs = alpha * latencyMs + (1.0 - alpha) * filteredLatencyMs
        }
    }

    public mutating func merge(with other: BigramStats) {
        let total = count + other.count
        if total > 0 {
            filteredLatencyMs = (filteredLatencyMs * Double(count) + other.filteredLatencyMs * Double(other.count)) / Double(total)
        }
        count = total
    }
}

/// Complete single-day typing record (`dateKey` format: `"yyyy-MM-dd"`).
public struct DailyTypingRecord: Codable, Equatable, Sendable {
    public var date: String
    public var totalKeystrokes: Int
    public var printableKeys: Int
    public var shortcutKeys: Int
    public var backspaceKeys: Int
    public var enterKeys: Int
    public var spaceKeys: Int
    public var activeSeconds: Int
    public var peakKPM: Int
    public var peakWPM: Int
    /// 24-element array indexed `0...23` for circadian / hourly activity charts.
    public var hourlyKeystrokes: [Int]
    /// Canonical key frequency map (e.g. `"A"`, `"Space"`, `"Backspace"`, `"Return"`) for keyboard heatmaps.
    public var keyFrequency: [String: Int]
    /// keybr-style per-key EMA latency & backspace miss-proxy stats for proficiency analysis.
    public var keyLatencyStats: [String: KeyLatencyStats]
    /// Privacy-safe adjacent 2-letter alphabetic bigram transition stats (for SFB & layout simulation).
    public var bigramStats: [String: BigramStats]
    /// Privacy-filtered alphabetic word frequency map (strictly excludes passwords, digits, and symbols).
    public var wordFrequency: [String: Int]
    /// Modifier shortcut frequency map (e.g. `"⌘C"`, `"⇧⌘P"`) for shortcut mastery analytics.
    public var shortcutFrequency: [String: Int]
    /// Per-application typing breakdown keyed by bundle identifier.
    public var appBreakdown: [String: AppTypingRecord]
    /// Active minute buckets (`0...1439`) for intraday KPM/WPM trend charts.
    public var minuteSamples: [KPMSample]
    /// Completed Focus Timer sessions & total focused minutes recorded on this day.
    public var focusSessionsCount: Int
    public var focusMinutes: Int

    public init(date: String) {
        self.date = date
        self.totalKeystrokes = 0
        self.printableKeys = 0
        self.shortcutKeys = 0
        self.backspaceKeys = 0
        self.enterKeys = 0
        self.spaceKeys = 0
        self.activeSeconds = 0
        self.peakKPM = 0
        self.peakWPM = 0
        self.hourlyKeystrokes = Array(repeating: 0, count: 24)
        self.keyFrequency = [:]
        self.keyLatencyStats = [:]
        self.bigramStats = [:]
        self.wordFrequency = [:]
        self.shortcutFrequency = [:]
        self.appBreakdown = [:]
        self.minuteSamples = []
        self.focusSessionsCount = 0
        self.focusMinutes = 0
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.date = try c.decode(String.self, forKey: .date)
        self.totalKeystrokes = try c.decodeIfPresent(Int.self, forKey: .totalKeystrokes) ?? 0
        self.printableKeys = try c.decodeIfPresent(Int.self, forKey: .printableKeys) ?? 0
        self.shortcutKeys = try c.decodeIfPresent(Int.self, forKey: .shortcutKeys) ?? 0
        self.backspaceKeys = try c.decodeIfPresent(Int.self, forKey: .backspaceKeys) ?? 0
        self.enterKeys = try c.decodeIfPresent(Int.self, forKey: .enterKeys) ?? 0
        self.spaceKeys = try c.decodeIfPresent(Int.self, forKey: .spaceKeys) ?? 0
        self.activeSeconds = try c.decodeIfPresent(Int.self, forKey: .activeSeconds) ?? 0
        self.peakKPM = try c.decodeIfPresent(Int.self, forKey: .peakKPM) ?? 0
        self.peakWPM = try c.decodeIfPresent(Int.self, forKey: .peakWPM) ?? 0
        self.hourlyKeystrokes = try c.decodeIfPresent([Int].self, forKey: .hourlyKeystrokes) ?? Array(repeating: 0, count: 24)
        self.keyFrequency = try c.decodeIfPresent([String: Int].self, forKey: .keyFrequency) ?? [:]
        self.keyLatencyStats = try c.decodeIfPresent([String: KeyLatencyStats].self, forKey: .keyLatencyStats) ?? [:]
        self.bigramStats = try c.decodeIfPresent([String: BigramStats].self, forKey: .bigramStats) ?? [:]
        self.wordFrequency = try c.decodeIfPresent([String: Int].self, forKey: .wordFrequency) ?? [:]
        self.shortcutFrequency = try c.decodeIfPresent([String: Int].self, forKey: .shortcutFrequency) ?? [:]
        self.appBreakdown = try c.decodeIfPresent([String: AppTypingRecord].self, forKey: .appBreakdown) ?? [:]
        self.minuteSamples = try c.decodeIfPresent([KPMSample].self, forKey: .minuteSamples) ?? []
        self.focusSessionsCount = try c.decodeIfPresent(Int.self, forKey: .focusSessionsCount) ?? 0
        self.focusMinutes = try c.decodeIfPresent(Int.self, forKey: .focusMinutes) ?? 0
    }

    public var averageKPM: Int {
        guard activeSeconds > 0 else { return 0 }
        return Int(round((Double(totalKeystrokes) / Double(activeSeconds)) * 60.0))
    }

    public var averageWPM: Int {
        guard activeSeconds > 0 else { return 0 }
        return Int(round((Double(totalKeystrokes) / Double(activeSeconds)) * 12.0))
    }

    /// Backspace ratio in `0.0...1.0` useful for tracking typing accuracy trends.
    public var backspaceRatio: Double {
        guard totalKeystrokes > 0 else { return 0 }
        return Double(backspaceKeys) / Double(totalKeystrokes)
    }

    public var topAppName: String? {
        appBreakdown.values.max(by: { $0.keystrokes < $1.keystrokes })?.appName
    }

    public var topShortcut: String? {
        shortcutFrequency.max(by: { $0.value < $1.value })?.key
    }
}

/// Lifetime rollup totals across all recorded days.
public struct LifetimeTypingSummary: Codable, Equatable, Sendable {
    public var totalKeystrokes: Int
    public var totalPrintableKeys: Int
    public var totalShortcuts: Int
    public var totalBackspaces: Int
    public var totalEnters: Int
    public var totalSpaces: Int
    public var totalActiveSeconds: Int
    public var peakKPM: Int
    public var peakWPM: Int
    public var activeDaysCount: Int
    public var longestStreakDays: Int
    public var totalFocusSessions: Int
    public var totalFocusMinutes: Int

    public init(
        totalKeystrokes: Int = 0,
        totalPrintableKeys: Int = 0,
        totalShortcuts: Int = 0,
        totalBackspaces: Int = 0,
        totalEnters: Int = 0,
        totalSpaces: Int = 0,
        totalActiveSeconds: Int = 0,
        peakKPM: Int = 0,
        peakWPM: Int = 0,
        activeDaysCount: Int = 0,
        longestStreakDays: Int = 0,
        totalFocusSessions: Int = 0,
        totalFocusMinutes: Int = 0
    ) {
        self.totalKeystrokes = totalKeystrokes
        self.totalPrintableKeys = totalPrintableKeys
        self.totalShortcuts = totalShortcuts
        self.totalBackspaces = totalBackspaces
        self.totalEnters = totalEnters
        self.totalSpaces = totalSpaces
        self.totalActiveSeconds = totalActiveSeconds
        self.peakKPM = peakKPM
        self.peakWPM = peakWPM
        self.activeDaysCount = activeDaysCount
        self.longestStreakDays = longestStreakDays
        self.totalFocusSessions = totalFocusSessions
        self.totalFocusMinutes = totalFocusMinutes
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.totalKeystrokes = try c.decodeIfPresent(Int.self, forKey: .totalKeystrokes) ?? 0
        self.totalPrintableKeys = try c.decodeIfPresent(Int.self, forKey: .totalPrintableKeys) ?? 0
        self.totalShortcuts = try c.decodeIfPresent(Int.self, forKey: .totalShortcuts) ?? 0
        self.totalBackspaces = try c.decodeIfPresent(Int.self, forKey: .totalBackspaces) ?? 0
        self.totalEnters = try c.decodeIfPresent(Int.self, forKey: .totalEnters) ?? 0
        self.totalSpaces = try c.decodeIfPresent(Int.self, forKey: .totalSpaces) ?? 0
        self.totalActiveSeconds = try c.decodeIfPresent(Int.self, forKey: .totalActiveSeconds) ?? 0
        self.peakKPM = try c.decodeIfPresent(Int.self, forKey: .peakKPM) ?? 0
        self.peakWPM = try c.decodeIfPresent(Int.self, forKey: .peakWPM) ?? 0
        self.activeDaysCount = try c.decodeIfPresent(Int.self, forKey: .activeDaysCount) ?? 0
        self.longestStreakDays = try c.decodeIfPresent(Int.self, forKey: .longestStreakDays) ?? 0
        self.totalFocusSessions = try c.decodeIfPresent(Int.self, forKey: .totalFocusSessions) ?? 0
        self.totalFocusMinutes = try c.decodeIfPresent(Int.self, forKey: .totalFocusMinutes) ?? 0
    }
}

/// Root persisted typing analytics database saved at `~/Library/Application Support/ohmyclock/typing-stats.json`.
public struct TypingStatsArchive: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var appName: String
    public var createdAt: Date
    public var updatedAt: Date
    public var lifetime: LifetimeTypingSummary
    public var days: [String: DailyTypingRecord]

    public init(now: Date = Date()) {
        self.schemaVersion = Self.currentSchemaVersion
        self.appName = "ohmyclock"
        self.createdAt = now
        self.updatedAt = now
        self.lifetime = LifetimeTypingSummary()
        self.days = [:]
    }

    /// Recomputes `lifetime` deterministically from `days`.
    public mutating func recomputeLifetime() {
        var summary = LifetimeTypingSummary()
        let activeDates = days.values
            .filter { $0.totalKeystrokes > 0 || $0.focusSessionsCount > 0 }
            .sorted { $0.date < $1.date }

        let typingDates = days.values
            .filter { $0.totalKeystrokes > 0 }
            .sorted { $0.date < $1.date }

        summary.activeDaysCount = activeDates.count

        for record in activeDates {
            summary.totalKeystrokes += record.totalKeystrokes
            summary.totalPrintableKeys += record.printableKeys
            summary.totalShortcuts += record.shortcutKeys
            summary.totalBackspaces += record.backspaceKeys
            summary.totalEnters += record.enterKeys
            summary.totalSpaces += record.spaceKeys
            summary.totalActiveSeconds += record.activeSeconds
            summary.peakKPM = max(summary.peakKPM, record.peakKPM)
            summary.peakWPM = max(summary.peakWPM, record.peakWPM)
            summary.totalFocusSessions += record.focusSessionsCount
            summary.totalFocusMinutes += record.focusMinutes
        }

        summary.longestStreakDays = Self.computeLongestStreak(sortedDateKeys: typingDates.map(\.date))
        self.lifetime = summary
    }

    /// Merges another archive into `self`, combining daily counts, hourly arrays, key/shortcut histograms, and app stats.
    public mutating func merge(with other: TypingStatsArchive) {
        self.createdAt = min(self.createdAt, other.createdAt)
        self.updatedAt = max(self.updatedAt, other.updatedAt)

        for (dateKey, incoming) in other.days {
            if var existing = self.days[dateKey] {
                existing.totalKeystrokes += incoming.totalKeystrokes
                existing.printableKeys += incoming.printableKeys
                existing.shortcutKeys += incoming.shortcutKeys
                existing.backspaceKeys += incoming.backspaceKeys
                existing.enterKeys += incoming.enterKeys
                existing.spaceKeys += incoming.spaceKeys
                existing.activeSeconds += incoming.activeSeconds
                existing.peakKPM = max(existing.peakKPM, incoming.peakKPM)
                existing.peakWPM = max(existing.peakWPM, incoming.peakWPM)
                existing.focusSessionsCount += incoming.focusSessionsCount
                existing.focusMinutes += incoming.focusMinutes

                if existing.hourlyKeystrokes.count < 24 {
                    existing.hourlyKeystrokes = Array(repeating: 0, count: 24)
                }
                for h in 0..<min(24, incoming.hourlyKeystrokes.count) {
                    existing.hourlyKeystrokes[h] += incoming.hourlyKeystrokes[h]
                }

                for (key, count) in incoming.keyFrequency {
                    existing.keyFrequency[key, default: 0] += count
                }
                for (key, lat) in incoming.keyLatencyStats {
                    if var cur = existing.keyLatencyStats[key] {
                        cur.merge(with: lat)
                        existing.keyLatencyStats[key] = cur
                    } else {
                        existing.keyLatencyStats[key] = lat
                    }
                }
                for (pair, bStat) in incoming.bigramStats {
                    if var cur = existing.bigramStats[pair] {
                        cur.merge(with: bStat)
                        existing.bigramStats[pair] = cur
                    } else {
                        existing.bigramStats[pair] = bStat
                    }
                }
                for (word, count) in incoming.wordFrequency {
                    existing.wordFrequency[word, default: 0] += count
                }
                for (shortcut, count) in incoming.shortcutFrequency {
                    existing.shortcutFrequency[shortcut, default: 0] += count
                }
                for (bundleID, appRec) in incoming.appBreakdown {
                    if var cur = existing.appBreakdown[bundleID] {
                        cur.keystrokes += appRec.keystrokes
                        cur.shortcuts += appRec.shortcuts
                        cur.activeSeconds += appRec.activeSeconds
                        existing.appBreakdown[bundleID] = cur
                    } else {
                        existing.appBreakdown[bundleID] = appRec
                    }
                }

                var sampleMap: [Int: KPMSample] = Dictionary(
                    uniqueKeysWithValues: existing.minuteSamples.map { ($0.minuteOfDay, $0) }
                )
                for sample in incoming.minuteSamples {
                    if var cur = sampleMap[sample.minuteOfDay] {
                        cur.keystrokes += sample.keystrokes
                        cur.peakKPM = max(cur.peakKPM, sample.peakKPM)
                        cur.peakWPM = max(cur.peakWPM, sample.peakWPM)
                        if cur.primaryApp == nil { cur.primaryApp = sample.primaryApp }
                        sampleMap[sample.minuteOfDay] = cur
                    } else {
                        sampleMap[sample.minuteOfDay] = sample
                    }
                }
                existing.minuteSamples = sampleMap.values.sorted { $0.minuteOfDay < $1.minuteOfDay }
                self.days[dateKey] = existing
            } else {
                self.days[dateKey] = incoming
            }
        }

        recomputeLifetime()
    }

    /// Exports daily analytics summary as a clean UTF-8 CSV ready for Excel, Numbers, pandas, or BI tools.
    public func exportDailyCSV() -> String {
        var lines: [String] = [
            "date,total_keystrokes,printable_keys,shortcut_keys,backspace_keys,enter_keys,space_keys,active_seconds,peak_kpm,peak_wpm,avg_kpm,avg_wpm,backspace_ratio,focus_sessions,focus_minutes,top_app,top_shortcut"
        ]

        let sortedDays = days.values.sorted { $0.date < $1.date }
        for day in sortedDays {
            let ratio = String(format: "%.4f", day.backspaceRatio)
            let topApp = csvEscape(day.topAppName ?? "")
            let topShortcut = csvEscape(day.topShortcut ?? "")
            lines.append(
                "\(day.date),\(day.totalKeystrokes),\(day.printableKeys),\(day.shortcutKeys),\(day.backspaceKeys),\(day.enterKeys),\(day.spaceKeys),\(day.activeSeconds),\(day.peakKPM),\(day.peakWPM),\(day.averageKPM),\(day.averageWPM),\(ratio),\(day.focusSessionsCount),\(day.focusMinutes),\(topApp),\(topShortcut)"
            )
        }

        return lines.joined(separator: "\n") + "\n"
    }

    private func csvEscape(_ value: String) -> String {
        if value.contains(",") || value.contains("\"") || value.contains("\n") {
            let escaped = value.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\""
        }
        return value
    }

    public static func dateKey(for date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    private static func computeLongestStreak(sortedDateKeys: [String]) -> Int {
        guard !sortedDateKeys.isEmpty else { return 0 }
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"

        let dates = sortedDateKeys.compactMap { formatter.date(from: $0) }
        guard !dates.isEmpty else { return 0 }

        var longest = 1
        var current = 1
        let cal = Calendar(identifier: .gregorian)

        for i in 1..<dates.count {
            if let nextDay = cal.date(byAdding: .day, value: 1, to: dates[i - 1]),
               cal.isDate(nextDay, inSameDayAs: dates[i]) {
                current += 1
                longest = max(longest, current)
            } else {
                current = 1
            }
        }
        return longest
    }
}

/// Complete portable backup file combining both typing analytics and user settings.
public struct OhMyClockBackupEnvelope: Codable, Equatable, Sendable {
    public static let currentFormatVersion = 1

    public var formatVersion: Int
    public var exportedAt: Date
    public var appName: String
    public var settings: ClockSettingsSnapshot?
    public var typingStats: TypingStatsArchive

    public init(
        exportedAt: Date = Date(),
        settings: ClockSettingsSnapshot?,
        typingStats: TypingStatsArchive
    ) {
        self.formatVersion = Self.currentFormatVersion
        self.exportedAt = exportedAt
        self.appName = "ohmyclock"
        self.settings = settings
        self.typingStats = typingStats
    }
}

/// Serializable snapshot of all `ClockSettings` persisted in `~/Library/Application Support/ohmyclock/settings.json`.
public struct ClockSettingsSnapshot: Codable, Equatable, Sendable {
    public var style: ClockStyle
    public var clockScale: Double
    public var theme: ClockTheme
    public var isAlwaysOnTop: Bool
    public var dockedCorner: ScreenCorner?
    public var customOriginX: Double?
    public var customOriginY: Double?
    public var uses24HourFormat: Bool
    public var showSeconds: Bool
    public var showDate: Bool
    public var showWeekday: Bool
    public var smoothSecondHand: Bool
    public var windowOpacity: Double
    public var isClockVisible: Bool
    public var enableKeyCastr: Bool
    public var keyCastrMode: KeyCastrMode
    public var showTypingMetrics: Bool
    public var hudCorner: ScreenCorner?
    public var hudCustomOriginX: Double?
    public var hudCustomOriginY: Double?
    public var hasCompletedPermissionOnboarding: Bool
    public var enableEasterEggs: Bool
    public var appLanguage: AppLanguage
    public var nightModePolicy: NightModePolicy
    public var enableGhostMode: Bool
    public var keyboardLayout: KeyboardLayoutPreset
    public var customKeymap: CustomKeymapConfig
    public var timezonePreset: ClockTimezonePreset
    public var secondaryTimezonePreset: ClockTimezonePreset
    public var hourlyChimeMode: HourlyChimeMode
    public var preferredClockDisplayID: UInt32?
    public var preferredStandByDisplayID: UInt32?
    public var menuBarDisplayMode: MenuBarDisplayMode
    public var standByWidgetMode: StandByWidgetMode
    public var enableStandByBurnInShift: Bool
    public var autoStandByIdleMinutes: AutoStandByIdleMinutes
    public var autoStandByRequiresACPower: Bool
    public var ergonomicBreakInterval: ErgonomicBreakInterval
    public var customHotKeys: [String: HotKeyBinding]
    public var enableAudioGlow: Bool
    public var audioGlowIntensity: AudioGlowIntensity
    public var clockFontStyle: ClockFontStyle
    public var hudAttachedToClock: Bool
    public var hudClockAlignment: HUDClockAlignment

    public init(
        style: ClockStyle = .digital,
        clockScale: Double = 1.0,
        theme: ClockTheme = .standByClassic,
        isAlwaysOnTop: Bool = true,
        dockedCorner: ScreenCorner? = .topRight,
        customOriginX: Double? = nil,
        customOriginY: Double? = nil,
        uses24HourFormat: Bool = true,
        showSeconds: Bool = true,
        showDate: Bool = false,
        showWeekday: Bool = false,
        smoothSecondHand: Bool = false,
        windowOpacity: Double = 1.0,
        isClockVisible: Bool = true,
        enableKeyCastr: Bool = true,
        keyCastrMode: KeyCastrMode = .shortcutsOnly,
        showTypingMetrics: Bool = true,
        hudCorner: ScreenCorner? = .bottomLeft,
        hudCustomOriginX: Double? = nil,
        hudCustomOriginY: Double? = nil,
        hasCompletedPermissionOnboarding: Bool = false,
        enableEasterEggs: Bool = true,
        appLanguage: AppLanguage = .system,
        nightModePolicy: NightModePolicy = .off,
        enableGhostMode: Bool = false,
        keyboardLayout: KeyboardLayoutPreset = .qwerty,
        customKeymap: CustomKeymapConfig = CustomKeymapConfig(),
        timezonePreset: ClockTimezonePreset = .system,
        secondaryTimezonePreset: ClockTimezonePreset = .tokyo,
        hourlyChimeMode: HourlyChimeMode = .off,
        preferredClockDisplayID: UInt32? = nil,
        preferredStandByDisplayID: UInt32? = nil,
        menuBarDisplayMode: MenuBarDisplayMode = .iconOnly,
        standByWidgetMode: StandByWidgetMode = .clockOnly,
        enableStandByBurnInShift: Bool = true,
        autoStandByIdleMinutes: AutoStandByIdleMinutes = .off,
        autoStandByRequiresACPower: Bool = true,
        ergonomicBreakInterval: ErgonomicBreakInterval = .off,
        customHotKeys: [String: HotKeyBinding] = [:],
        enableAudioGlow: Bool = false,
        audioGlowIntensity: AudioGlowIntensity = .balanced,
        clockFontStyle: ClockFontStyle = .standByRounded,
        hudAttachedToClock: Bool = true,
        hudClockAlignment: HUDClockAlignment = .trailing
    ) {
        self.style = style
        self.clockScale = clockScale
        self.theme = theme
        self.isAlwaysOnTop = isAlwaysOnTop
        self.dockedCorner = dockedCorner
        self.customOriginX = customOriginX
        self.customOriginY = customOriginY
        self.uses24HourFormat = uses24HourFormat
        self.showSeconds = showSeconds
        self.showDate = showDate
        self.showWeekday = showWeekday
        self.smoothSecondHand = smoothSecondHand
        self.windowOpacity = windowOpacity
        self.isClockVisible = isClockVisible
        self.enableKeyCastr = enableKeyCastr
        self.keyCastrMode = keyCastrMode
        self.showTypingMetrics = showTypingMetrics
        self.hudCorner = hudCorner
        self.hudCustomOriginX = hudCustomOriginX
        self.hudCustomOriginY = hudCustomOriginY
        self.hasCompletedPermissionOnboarding = hasCompletedPermissionOnboarding
        self.enableEasterEggs = enableEasterEggs
        self.appLanguage = appLanguage
        self.nightModePolicy = nightModePolicy
        self.enableGhostMode = enableGhostMode
        self.keyboardLayout = keyboardLayout
        self.customKeymap = customKeymap
        self.timezonePreset = timezonePreset
        self.secondaryTimezonePreset = secondaryTimezonePreset
        self.hourlyChimeMode = hourlyChimeMode
        self.preferredClockDisplayID = preferredClockDisplayID
        self.preferredStandByDisplayID = preferredStandByDisplayID
        self.menuBarDisplayMode = menuBarDisplayMode
        self.standByWidgetMode = standByWidgetMode
        self.enableStandByBurnInShift = enableStandByBurnInShift
        self.autoStandByIdleMinutes = autoStandByIdleMinutes
        self.autoStandByRequiresACPower = autoStandByRequiresACPower
        self.ergonomicBreakInterval = ergonomicBreakInterval
        self.customHotKeys = customHotKeys
        self.enableAudioGlow = enableAudioGlow
        self.audioGlowIntensity = audioGlowIntensity
        self.clockFontStyle = clockFontStyle
        self.hudAttachedToClock = hudAttachedToClock
        self.hudClockAlignment = hudClockAlignment
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.style = try c.decodeIfPresent(ClockStyle.self, forKey: .style) ?? .digital
        self.clockScale = try c.decodeIfPresent(Double.self, forKey: .clockScale) ?? 1.0
        self.theme = try c.decodeIfPresent(ClockTheme.self, forKey: .theme) ?? .standByClassic
        self.isAlwaysOnTop = try c.decodeIfPresent(Bool.self, forKey: .isAlwaysOnTop) ?? true
        self.dockedCorner = try c.decodeIfPresent(ScreenCorner.self, forKey: .dockedCorner)
        self.customOriginX = try c.decodeIfPresent(Double.self, forKey: .customOriginX)
        self.customOriginY = try c.decodeIfPresent(Double.self, forKey: .customOriginY)
        self.uses24HourFormat = try c.decodeIfPresent(Bool.self, forKey: .uses24HourFormat) ?? true
        self.showSeconds = try c.decodeIfPresent(Bool.self, forKey: .showSeconds) ?? true
        self.showDate = try c.decodeIfPresent(Bool.self, forKey: .showDate) ?? false
        self.showWeekday = try c.decodeIfPresent(Bool.self, forKey: .showWeekday) ?? false
        self.smoothSecondHand = try c.decodeIfPresent(Bool.self, forKey: .smoothSecondHand) ?? false
        self.windowOpacity = try c.decodeIfPresent(Double.self, forKey: .windowOpacity) ?? 1.0
        self.isClockVisible = try c.decodeIfPresent(Bool.self, forKey: .isClockVisible) ?? true
        self.enableKeyCastr = try c.decodeIfPresent(Bool.self, forKey: .enableKeyCastr) ?? true
        self.keyCastrMode = try c.decodeIfPresent(KeyCastrMode.self, forKey: .keyCastrMode) ?? .shortcutsOnly
        self.showTypingMetrics = try c.decodeIfPresent(Bool.self, forKey: .showTypingMetrics) ?? true
        self.hudCorner = try c.decodeIfPresent(ScreenCorner.self, forKey: .hudCorner)
        self.hudCustomOriginX = try c.decodeIfPresent(Double.self, forKey: .hudCustomOriginX)
        self.hudCustomOriginY = try c.decodeIfPresent(Double.self, forKey: .hudCustomOriginY)
        self.hasCompletedPermissionOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedPermissionOnboarding) ?? false
        self.enableEasterEggs = try c.decodeIfPresent(Bool.self, forKey: .enableEasterEggs) ?? true
        self.appLanguage = try c.decodeIfPresent(AppLanguage.self, forKey: .appLanguage) ?? .system
        self.nightModePolicy = try c.decodeIfPresent(NightModePolicy.self, forKey: .nightModePolicy) ?? .off
        self.enableGhostMode = try c.decodeIfPresent(Bool.self, forKey: .enableGhostMode) ?? false
        self.keyboardLayout = try c.decodeIfPresent(KeyboardLayoutPreset.self, forKey: .keyboardLayout) ?? .qwerty
        self.customKeymap = try c.decodeIfPresent(CustomKeymapConfig.self, forKey: .customKeymap) ?? CustomKeymapConfig()
        self.timezonePreset = try c.decodeIfPresent(ClockTimezonePreset.self, forKey: .timezonePreset) ?? .system
        self.secondaryTimezonePreset = try c.decodeIfPresent(ClockTimezonePreset.self, forKey: .secondaryTimezonePreset) ?? .tokyo
        self.hourlyChimeMode = try c.decodeIfPresent(HourlyChimeMode.self, forKey: .hourlyChimeMode) ?? .off
        self.preferredClockDisplayID = try c.decodeIfPresent(UInt32.self, forKey: .preferredClockDisplayID)
        self.preferredStandByDisplayID = try c.decodeIfPresent(UInt32.self, forKey: .preferredStandByDisplayID)
        self.menuBarDisplayMode = try c.decodeIfPresent(MenuBarDisplayMode.self, forKey: .menuBarDisplayMode) ?? .iconOnly
        self.standByWidgetMode = try c.decodeIfPresent(StandByWidgetMode.self, forKey: .standByWidgetMode) ?? .clockOnly
        self.enableStandByBurnInShift = try c.decodeIfPresent(Bool.self, forKey: .enableStandByBurnInShift) ?? true
        self.autoStandByIdleMinutes = try c.decodeIfPresent(AutoStandByIdleMinutes.self, forKey: .autoStandByIdleMinutes) ?? .off
        self.autoStandByRequiresACPower = try c.decodeIfPresent(Bool.self, forKey: .autoStandByRequiresACPower) ?? true
        self.ergonomicBreakInterval = try c.decodeIfPresent(ErgonomicBreakInterval.self, forKey: .ergonomicBreakInterval) ?? .off
        self.customHotKeys = try c.decodeIfPresent([String: HotKeyBinding].self, forKey: .customHotKeys) ?? [:]
        self.enableAudioGlow = try c.decodeIfPresent(Bool.self, forKey: .enableAudioGlow) ?? false
        self.audioGlowIntensity = try c.decodeIfPresent(AudioGlowIntensity.self, forKey: .audioGlowIntensity) ?? .balanced
        self.clockFontStyle = try c.decodeIfPresent(ClockFontStyle.self, forKey: .clockFontStyle) ?? .standByRounded
        self.hudAttachedToClock = try c.decodeIfPresent(Bool.self, forKey: .hudAttachedToClock) ?? true
        self.hudClockAlignment = try c.decodeIfPresent(HUDClockAlignment.self, forKey: .hudClockAlignment) ?? .trailing
    }
}

/// Strategy when importing an existing backup JSON file.
public enum DataImportMode: Sendable {
    case merge
    case replace
}

/// Shared JSON encoder/decoder configured for clean, human-readable ISO-8601 output.
public enum OhMyClockJSONCodec {
    public static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    public static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
