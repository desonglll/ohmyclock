import Foundation
import Observation

/// Structured metadata for a single non-sensitive keystroke analytics event.
public struct KeystrokeAnalyticsEvent: Sendable {
    public let timestamp: Date
    public let canonicalKey: String
    /// Raw ASCII printable letter/symbol character (used solely in memory for alphabetic word frequency, never persisted as sentences).
    public let typedCharacter: String?
    public let shortcutLabel: String?
    public let isPrintable: Bool
    public let isBackspace: Bool
    public let isEnter: Bool
    public let isSpace: Bool
    public let appBundleID: String?
    public let appName: String?

    public init(
        timestamp: Date = Date(),
        canonicalKey: String = "A",
        typedCharacter: String? = nil,
        shortcutLabel: String? = nil,
        isPrintable: Bool = true,
        isBackspace: Bool = false,
        isEnter: Bool = false,
        isSpace: Bool = false,
        appBundleID: String? = nil,
        appName: String? = nil
    ) {
        self.timestamp = timestamp
        self.canonicalKey = canonicalKey
        self.typedCharacter = typedCharacter
        self.shortcutLabel = shortcutLabel
        self.isPrintable = isPrintable
        self.isBackspace = isBackspace
        self.isEnter = isEnter
        self.isSpace = isSpace
        self.appBundleID = appBundleID
        self.appName = appName
    }

    public static func from(
        input: KeyEventInput,
        timestamp: Date = Date(),
        appBundleID: String? = nil,
        appName: String? = nil
    ) -> KeystrokeAnalyticsEvent {
        let canonical = KeystrokeFormatter.canonicalHeatmapKey(for: input)
        let formattedShortcut = KeystrokeFormatter.format(input, mode: .shortcutsOnly)?.label
        let isBackspace = input.keyCode == 51 || input.keyCode == 117
        let isEnter = input.keyCode == 36 || input.keyCode == 76
        let isSpace = input.keyCode == 49
        let allKey = KeystrokeFormatter.format(input, mode: .allKeys)
        let isPrintable = formattedShortcut == nil && !isBackspace && !isEnter && !isSpace && (allKey?.isPrintableText ?? false)
        let typedChar: String? = isPrintable ? allKey?.label : nil

        return KeystrokeAnalyticsEvent(
            timestamp: timestamp,
            canonicalKey: canonical,
            typedCharacter: typedChar,
            shortcutLabel: formattedShortcut,
            isPrintable: isPrintable,
            isBackspace: isBackspace,
            isEnter: isEnter,
            isSpace: isSpace,
            appBundleID: appBundleID,
            appName: appName
        )
    }
}

/// Quantified preview of how much data will be permanently removed by a clear action.
public struct ClearDataImpact: Equatable, Sendable {
    public let keystrokesCount: Int
    public let affectedDaysCount: Int
    public let focusSessionsCount: Int

    public init(keystrokesCount: Int, affectedDaysCount: Int, focusSessionsCount: Int) {
        self.keystrokesCount = keystrokesCount
        self.affectedDaysCount = affectedDaysCount
        self.focusSessionsCount = focusSessionsCount
    }
}

/// Time range filter for the Typing Insights visualization dashboard.
public enum TypingInsightsScope: String, CaseIterable, Identifiable, Sendable {
    case today
    case last7Days
    case allTime

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .today: return L10n.t("insights.scope.today")
        case .last7Days: return L10n.t("insights.scope.last7Days")
        case .allTime: return L10n.t("insights.scope.allTime")
        }
    }
}

/// Persistent, privacy-safe typing analytics & live speed engine backed by `~/Library/Application Support/ohmyclock/typing-stats.json`.
/// Never records raw typed text sequences — only aggregated counts, histograms, per-app stats, and minute KPM samples.
@MainActor
@Observable
public final class TypingMetricsEngine {
    public let storagePaths: AppStoragePaths
    public let windowSeconds: TimeInterval
    public let minimumActiveWindowSeconds: TimeInterval

    // Live rolling telemetry
    public private(set) var currentKPM: Int = 0
    public private(set) var currentWPM: Int = 0
    public private(set) var isActivelyTyping: Bool = false

    // Today's persisted summary
    public private(set) var peakKPM: Int = 0
    public private(set) var todayKeystrokes: Int = 0
    public private(set) var todayActiveSeconds: Int = 0
    public private(set) var todayShortcuts: Int = 0
    public private(set) var todayTopApp: String?
    public private(set) var todayTopShortcut: String?
    public private(set) var todayFocusSessions: Int = 0
    public private(set) var todayFocusMinutes: Int = 0

    // Lifetime persisted summary
    public private(set) var lifetimeKeystrokes: Int = 0
    public private(set) var lifetimeActiveDays: Int = 0
    public private(set) var longestStreakDays: Int = 0
    public private(set) var lifetimeFocusSessions: Int = 0
    public private(set) var lifetimeFocusMinutes: Int = 0

    /// Complete visualization-ready archive kept in memory and persisted atomically to disk.
    public private(set) var archive: TypingStatsArchive

    private var timestamps: [Date] = []
    private var lastKeystrokeTimestamp: Date?
    private var lastNonBackspaceKey: String?
    private var lastNonBackspaceTimestamp: Date?
    private var lastAlphaKey: String?
    private var lastAlphaTimestamp: Date?
    private var currentWordBuffer: String = ""
    private var currentWordTainted: Bool = false
    private var activeSecondFraction: Double = 0.0
    private var activeDateKey: String
    private var hasUnsavedChanges: Bool = false
    private var saveTask: Task<Void, Never>?

    public init(
        storagePaths: AppStoragePaths = .standard,
        windowSeconds: TimeInterval = 60.0,
        minimumActiveWindowSeconds: TimeInterval = 5.0,
        now: Date = Date(),
        loadFromDisk: Bool = true
    ) {
        self.storagePaths = storagePaths
        self.windowSeconds = windowSeconds
        self.minimumActiveWindowSeconds = minimumActiveWindowSeconds
        self.activeDateKey = TypingStatsArchive.dateKey(for: now)

        if loadFromDisk, let loaded = Self.loadArchive(from: storagePaths.typingStatsFileURL) {
            self.archive = loaded
        } else {
            self.archive = TypingStatsArchive(now: now)
        }

        syncPublishedSummary(for: now)
    }

    /// Convenience method for simple timestamp-only keystroke recording.
    public func recordKeystroke(at now: Date = Date()) {
        record(KeystrokeAnalyticsEvent(timestamp: now))
    }

    /// Records a rich analytics event into both the rolling live window and the persistent daily/lifetime archive.
    public func record(_ event: KeystrokeAnalyticsEvent) {
        let now = event.timestamp
        rolloverDayIfNeeded(now: now)

        // 1. Update rolling KPM/WPM window & compute inter-key latency for keybr EMA filter
        timestamps.append(now)
        let interKeyLatencyMs: Double? = lastKeystrokeTimestamp.map { now.timeIntervalSince($0) * 1000.0 }
        let activeDeltaSeconds = computeActiveDeltaSeconds(now: now)
        lastKeystrokeTimestamp = now

        // 2. Recompute live rolling KPM/WPM first so minute/day peaks reflect this event
        recomputeRollingRate(at: now)

        // 3. Update daily structured record
        let dateKey = TypingStatsArchive.dateKey(for: now)
        var day = archive.days[dateKey] ?? DailyTypingRecord(date: dateKey)
        if day.hourlyKeystrokes.count < 24 {
            day.hourlyKeystrokes = Array(repeating: 0, count: 24)
        }

        day.totalKeystrokes += 1
        if event.isPrintable { day.printableKeys += 1 }
        if event.shortcutLabel != nil { day.shortcutKeys += 1 }
        if event.isBackspace { day.backspaceKeys += 1 }
        if event.isEnter { day.enterKeys += 1 }
        if event.isSpace { day.spaceKeys += 1 }
        day.activeSeconds += activeDeltaSeconds
        day.peakKPM = max(day.peakKPM, currentKPM)
        day.peakWPM = max(day.peakWPM, currentWPM)

        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let hour = min(max(comps.hour ?? 0, 0), 23)
        let minute = min(max(comps.minute ?? 0, 0), 59)
        day.hourlyKeystrokes[hour] += 1

        day.keyFrequency[event.canonicalKey, default: 0] += 1

        // keybr-inspired per-key EMA latency & backspace miss-proxy tracking
        if let latencyMs = interKeyLatencyMs, latencyMs >= 25.0 && latencyMs <= 1500.0 {
            var lat = day.keyLatencyStats[event.canonicalKey] ?? KeyLatencyStats()
            lat.recordSample(latencyMs: latencyMs)
            day.keyLatencyStats[event.canonicalKey] = lat
        }

        if event.isBackspace {
            if let prevKey = lastNonBackspaceKey,
               let prevTime = lastNonBackspaceTimestamp,
               now.timeIntervalSince(prevTime) <= 0.9 {
                var lat = day.keyLatencyStats[prevKey] ?? KeyLatencyStats()
                lat.missProxyCount += 1
                day.keyLatencyStats[prevKey] = lat
                lastNonBackspaceKey = nil
            }
        } else if event.shortcutLabel == nil {
            lastNonBackspaceKey = event.canonicalKey
            lastNonBackspaceTimestamp = now
        }

        // Privacy-safe adjacent 2-letter alphabetic bigram transition tracking (for SFB & layout simulation)
        if event.isPrintable,
           event.shortcutLabel == nil,
           event.canonicalKey.count == 1,
           let scalar = event.canonicalKey.unicodeScalars.first,
           scalar.value >= 65 && scalar.value <= 90 {
            if let prevAlpha = lastAlphaKey,
               let prevTime = lastAlphaTimestamp {
                let deltaMs = now.timeIntervalSince(prevTime) * 1000.0
                if deltaMs >= 25.0 && deltaMs <= 1500.0 {
                    let pair = prevAlpha + event.canonicalKey
                    var bStat = day.bigramStats[pair] ?? BigramStats()
                    bStat.recordSample(latencyMs: deltaMs)
                    day.bigramStats[pair] = bStat
                    if day.bigramStats.count > 180 {
                        let kept = day.bigramStats
                            .sorted { $0.value.count > $1.value.count }
                            .prefix(150)
                        day.bigramStats = Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) })
                    }
                }
            }
            lastAlphaKey = event.canonicalKey
            lastAlphaTimestamp = now
        } else {
            lastAlphaKey = nil
            lastAlphaTimestamp = nil
        }

        // Privacy-safe alphabetic word frequency buffer (excludes digits/symbols/shortcuts)
        updateWordBuffer(with: event, interKeyLatencyMs: interKeyLatencyMs, day: &day)

        if let shortcut = event.shortcutLabel {
            day.shortcutFrequency[shortcut, default: 0] += 1
        }

        if let bundleID = event.appBundleID, !bundleID.isEmpty {
            let resolvedName = (event.appName?.isEmpty == false ? event.appName! : bundleID)
            var appRecord = day.appBreakdown[bundleID] ?? AppTypingRecord(bundleIdentifier: bundleID, appName: resolvedName)
            appRecord.appName = resolvedName
            appRecord.keystrokes += 1
            if event.shortcutLabel != nil {
                appRecord.shortcuts += 1
            }
            appRecord.activeSeconds += activeDeltaSeconds
            day.appBreakdown[bundleID] = appRecord
        }

        let minuteOfDay = hour * 60 + minute
        if let lastIdx = day.minuteSamples.indices.last, day.minuteSamples[lastIdx].minuteOfDay == minuteOfDay {
            day.minuteSamples[lastIdx].keystrokes += 1
            day.minuteSamples[lastIdx].peakKPM = max(day.minuteSamples[lastIdx].peakKPM, currentKPM)
            day.minuteSamples[lastIdx].peakWPM = max(day.minuteSamples[lastIdx].peakWPM, currentWPM)
            if day.minuteSamples[lastIdx].primaryApp == nil {
                day.minuteSamples[lastIdx].primaryApp = event.appName
            }
        } else if let idx = day.minuteSamples.firstIndex(where: { $0.minuteOfDay == minuteOfDay }) {
            day.minuteSamples[idx].keystrokes += 1
            day.minuteSamples[idx].peakKPM = max(day.minuteSamples[idx].peakKPM, currentKPM)
            day.minuteSamples[idx].peakWPM = max(day.minuteSamples[idx].peakWPM, currentWPM)
        } else {
            day.minuteSamples.append(
                KPMSample(
                    minuteOfDay: minuteOfDay,
                    keystrokes: 1,
                    peakKPM: currentKPM,
                    peakWPM: currentWPM,
                    primaryApp: event.appName
                )
            )
            day.minuteSamples.sort { $0.minuteOfDay < $1.minuteOfDay }
        }

        archive.days[dateKey] = day
        archive.updatedAt = now
        archive.recomputeLifetime()

        syncPublishedSummary(for: now)
        scheduleDebouncedSave()
    }

    /// Prunes expired timestamps so live KPM/WPM smoothly decays to 0 during pauses.
    public func refresh(at now: Date = Date()) {
        rolloverDayIfNeeded(now: now)
        recomputeRollingRate(at: now)
        syncPublishedSummary(for: now)
    }

    /// Resets today's counters while preserving historical days, then persists immediately.
    public func resetToday(now: Date = Date()) {
        let key = TypingStatsArchive.dateKey(for: now)
        timestamps.removeAll(keepingCapacity: false)
        lastKeystrokeTimestamp = nil
        activeSecondFraction = 0
        currentKPM = 0
        currentWPM = 0
        isActivelyTyping = false
        archive.days.removeValue(forKey: key)
        archive.updatedAt = now
        archive.recomputeLifetime()
        syncPublishedSummary(for: now)
        saveNow()
    }

    /// Backward-compatible alias for `resetToday`.
    public func reset(now: Date = Date()) {
        resetToday(now: now)
    }

    /// Records a completed Focus Timer session into today's persistent archive.
    public func recordFocusSession(minutes: Int, at now: Date = Date()) {
        let clampedMinutes = max(1, minutes)
        rolloverDayIfNeeded(now: now)
        let dateKey = TypingStatsArchive.dateKey(for: now)
        var day = archive.days[dateKey] ?? DailyTypingRecord(date: dateKey)
        day.focusSessionsCount += 1
        day.focusMinutes += clampedMinutes
        archive.days[dateKey] = day
        archive.updatedAt = now
        archive.recomputeLifetime()
        syncPublishedSummary(for: now)
        saveNow()
    }

    /// Estimates exact data impact before presenting a two-step destructive confirmation dialog.
    public func estimateClearImpact(
        scope: ClearTypingDataScope,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> ClearDataImpact {
        switch scope {
        case .allData:
            let nonEmptyDays = archive.days.values.filter { $0.totalKeystrokes > 0 || $0.focusSessionsCount > 0 }.count
            return ClearDataImpact(
                keystrokesCount: archive.lifetime.totalKeystrokes,
                affectedDaysCount: nonEmptyDays,
                focusSessionsCount: archive.lifetime.totalFocusSessions
            )

        case .last24Hours:
            let todayKey = TypingStatsArchive.dateKey(for: now, calendar: calendar)
            let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now.addingTimeInterval(-86_400)
            let yesterdayKey = TypingStatsArchive.dateKey(for: yesterday, calendar: calendar)
            let currentHour = min(max(calendar.component(.hour, from: now), 0), 23)

            var totalKeys = 0
            var daysTouched = 0
            var focusSessions = 0

            if let today = archive.days[todayKey], today.totalKeystrokes > 0 || today.focusSessionsCount > 0 {
                totalKeys += today.totalKeystrokes
                focusSessions += today.focusSessionsCount
                daysTouched += 1
            }

            if let yday = archive.days[yesterdayKey] {
                let recentYdayKeys = yday.hourlyKeystrokes
                    .enumerated()
                    .filter { $0.offset >= currentHour }
                    .reduce(0) { $0 + $1.element }
                if recentYdayKeys > 0 {
                    totalKeys += recentYdayKeys
                    daysTouched += 1
                }
            }

            return ClearDataImpact(
                keystrokesCount: totalKeys,
                affectedDaysCount: daysTouched,
                focusSessionsCount: focusSessions
            )
        }
    }

    /// Permanently clears all typing records within the rolling past 24 hours (today + overlapping hours of yesterday).
    public func clearLast24Hours(now: Date = Date(), calendar: Calendar = .current) {
        let todayKey = TypingStatsArchive.dateKey(for: now, calendar: calendar)
        let yesterday = calendar.date(byAdding: .day, value: -1, to: now) ?? now.addingTimeInterval(-86_400)
        let yesterdayKey = TypingStatsArchive.dateKey(for: yesterday, calendar: calendar)
        let comps = calendar.dateComponents([.hour, .minute], from: now)
        let currentHour = min(max(comps.hour ?? 0, 0), 23)
        let cutoffMinuteOfDay = currentHour * 60 + min(max(comps.minute ?? 0, 0), 59)

        // 1. Remove today completely
        archive.days.removeValue(forKey: todayKey)

        // 2. Prune yesterday's tail hours that fall within the rolling 24h window
        if var yday = archive.days[yesterdayKey] {
            let oldHourlySum = yday.hourlyKeystrokes.reduce(0, +)
            for h in currentHour..<min(24, yday.hourlyKeystrokes.count) {
                yday.hourlyKeystrokes[h] = 0
            }
            let newHourlySum = yday.hourlyKeystrokes.reduce(0, +)
            yday.minuteSamples.removeAll { $0.minuteOfDay >= cutoffMinuteOfDay }

            if newHourlySum <= 0 && yday.focusSessionsCount == 0 {
                archive.days.removeValue(forKey: yesterdayKey)
            } else if oldHourlySum > 0 && newHourlySum < oldHourlySum {
                let keepRatio = Double(newHourlySum) / Double(oldHourlySum)
                yday.totalKeystrokes = newHourlySum
                yday.printableKeys = Int(round(Double(yday.printableKeys) * keepRatio))
                yday.shortcutKeys = Int(round(Double(yday.shortcutKeys) * keepRatio))
                yday.backspaceKeys = Int(round(Double(yday.backspaceKeys) * keepRatio))
                yday.enterKeys = Int(round(Double(yday.enterKeys) * keepRatio))
                yday.spaceKeys = Int(round(Double(yday.spaceKeys) * keepRatio))
                yday.activeSeconds = Int(round(Double(yday.activeSeconds) * keepRatio))
                for (k, v) in yday.keyFrequency {
                    let scaled = Int(round(Double(v) * keepRatio))
                    if scaled > 0 { yday.keyFrequency[k] = scaled } else { yday.keyFrequency.removeValue(forKey: k) }
                }
                for (k, v) in yday.wordFrequency {
                    let scaled = Int(round(Double(v) * keepRatio))
                    if scaled > 0 { yday.wordFrequency[k] = scaled } else { yday.wordFrequency.removeValue(forKey: k) }
                }
                for (k, v) in yday.shortcutFrequency {
                    let scaled = Int(round(Double(v) * keepRatio))
                    if scaled > 0 { yday.shortcutFrequency[k] = scaled } else { yday.shortcutFrequency.removeValue(forKey: k) }
                }
                for (k, var b) in yday.bigramStats {
                    let scaled = Int(round(Double(b.count) * keepRatio))
                    if scaled > 0 {
                        b.count = scaled
                        yday.bigramStats[k] = b
                    } else {
                        yday.bigramStats.removeValue(forKey: k)
                    }
                }
                archive.days[yesterdayKey] = yday
            }
        }

        clearLiveBuffers()
        archive.updatedAt = now
        archive.recomputeLifetime()
        syncPublishedSummary(for: now)
        saveNow()
    }

    /// Permanently erases all typing analytics history while keeping user preferences untouched.
    public func clearAllData(now: Date = Date()) {
        clearLiveBuffers()
        archive = TypingStatsArchive(now: now)
        syncPublishedSummary(for: now)
        saveNow()
    }

    private func clearLiveBuffers() {
        timestamps.removeAll(keepingCapacity: false)
        lastKeystrokeTimestamp = nil
        lastNonBackspaceKey = nil
        lastNonBackspaceTimestamp = nil
        lastAlphaKey = nil
        lastAlphaTimestamp = nil
        currentWordBuffer.removeAll(keepingCapacity: false)
        currentWordTainted = false
        activeSecondFraction = 0
        currentKPM = 0
        currentWPM = 0
        isActivelyTyping = false
    }

    /// Computes a full keybr-inspired insights, SFB bigram, & multi-layout simulation summary.
    public func makeInsights(
        scope: TypingInsightsScope,
        layout: KeyboardLayoutPreset = .qwerty,
        customConfig: CustomKeymapConfig? = nil,
        now: Date = Date()
    ) -> TypingInsightsSummary {
        let records: [DailyTypingRecord]
        switch scope {
        case .today:
            let key = TypingStatsArchive.dateKey(for: now)
            records = archive.days[key].map { [$0] } ?? []
        case .last7Days:
            let cal = Calendar.current
            let validKeys = Set((0..<7).compactMap { offset -> String? in
                cal.date(byAdding: .day, value: -offset, to: now).map { TypingStatsArchive.dateKey(for: $0) }
            })
            records = archive.days.values.filter { validKeys.contains($0.date) }
        case .allTime:
            records = Array(archive.days.values)
        }
        return KeybrInsightsAnalyzer.analyze(records: records, layout: layout, customConfig: customConfig)
    }

    // MARK: - Persistence & Import / Export

    /// Immediately writes the complete typing analytics archive atomically to disk.
    public func saveNow() {
        saveTask?.cancel()
        saveTask = nil
        hasUnsavedChanges = false
        do {
            try storagePaths.ensureDirectoryExists()
            let data = try OhMyClockJSONCodec.makeEncoder().encode(archive)
            try data.write(to: storagePaths.typingStatsFileURL, options: .atomic)
        } catch {
            // Best-effort persistence; never crash the floating clock.
        }
    }

    /// Encodes a portable full JSON backup containing both typing analytics and optional settings.
    public func exportBackupJSON(settings: ClockSettingsSnapshot?, now: Date = Date()) throws -> Data {
        saveNow()
        let envelope = OhMyClockBackupEnvelope(
            exportedAt: now,
            settings: settings,
            typingStats: archive
        )
        return try OhMyClockJSONCodec.makeEncoder().encode(envelope)
    }

    /// Exports daily summary rows as UTF-8 CSV data.
    public func exportDailyCSVData() -> Data {
        Data(archive.exportDailyCSV().utf8)
    }

    /// Imports either a full `OhMyClockBackupEnvelope` or a raw `TypingStatsArchive` JSON payload.
    /// Returns any imported `ClockSettingsSnapshot` if the backup contained settings.
    @discardableResult
    public func importBackupJSON(
        _ data: Data,
        mode: DataImportMode,
        now: Date = Date()
    ) throws -> ClockSettingsSnapshot? {
        let decoder = OhMyClockJSONCodec.makeDecoder()

        let importedStats: TypingStatsArchive
        let importedSettings: ClockSettingsSnapshot?

        if let envelope = try? decoder.decode(OhMyClockBackupEnvelope.self, from: data) {
            importedStats = envelope.typingStats
            importedSettings = envelope.settings
        } else {
            importedStats = try decoder.decode(TypingStatsArchive.self, from: data)
            importedSettings = nil
        }

        switch mode {
        case .merge:
            archive.merge(with: importedStats)
        case .replace:
            archive = importedStats
            archive.recomputeLifetime()
        }

        archive.updatedAt = now
        syncPublishedSummary(for: now)
        saveNow()
        return importedSettings
    }

    // MARK: - Internal Calculations

    private func updateWordBuffer(
        with event: KeystrokeAnalyticsEvent,
        interKeyLatencyMs: Double?,
        day: inout DailyTypingRecord
    ) {
        if let gap = interKeyLatencyMs, gap > 3000.0 {
            flushWordBuffer(into: &day)
        }

        if event.shortcutLabel != nil {
            currentWordBuffer.removeAll(keepingCapacity: true)
            currentWordTainted = false
            return
        }

        if event.isBackspace {
            if !currentWordBuffer.isEmpty {
                currentWordBuffer.removeLast()
            }
            return
        }

        if event.isSpace || event.isEnter {
            flushWordBuffer(into: &day)
            return
        }

        guard let rawChar = event.typedCharacter, rawChar.count == 1, let scalar = rawChar.unicodeScalars.first else {
            flushWordBuffer(into: &day)
            return
        }

        let isASCIILetter = (scalar.value >= 65 && scalar.value <= 90) || (scalar.value >= 97 && scalar.value <= 122)
        let isWordPunct = scalar == "'" || scalar == "-"

        if isASCIILetter {
            if currentWordBuffer.count < 24 {
                currentWordBuffer.append(rawChar.lowercased())
            } else {
                currentWordTainted = true
            }
        } else if isWordPunct && !currentWordBuffer.isEmpty {
            if currentWordBuffer.count < 24 {
                currentWordBuffer.append(rawChar)
            }
        } else if CharacterSet.decimalDigits.contains(scalar) || scalar == "_" {
            // Digits or underscores taint the token so IDs, hashes, or API keys are never stored
            currentWordTainted = true
        } else {
            flushWordBuffer(into: &day)
        }
    }

    private func flushWordBuffer(into day: inout DailyTypingRecord) {
        defer {
            currentWordBuffer.removeAll(keepingCapacity: true)
            currentWordTainted = false
        }
        guard !currentWordTainted else { return }
        let trimmed = currentWordBuffer.trimmingCharacters(in: CharacterSet(charactersIn: "'-"))
        guard trimmed.count >= 2 && trimmed.count <= 20 else { return }
        day.wordFrequency[trimmed, default: 0] += 1

        // Keep daily word map compact (top 300 most frequent words)
        if day.wordFrequency.count > 360 {
            let kept = day.wordFrequency
                .sorted { $0.value > $1.value }
                .prefix(300)
            day.wordFrequency = Dictionary(uniqueKeysWithValues: kept.map { ($0.key, $0.value) })
        }
    }

    private func computeActiveDeltaSeconds(now: Date) -> Int {
        guard let last = lastKeystrokeTimestamp else {
            return 1
        }
        let gap = now.timeIntervalSince(last)
        if gap <= 0 {
            return 0
        }
        if gap > 5.0 {
            // New active typing burst
            activeSecondFraction = 0
            return 1
        }
        activeSecondFraction += gap
        let whole = Int(floor(activeSecondFraction))
        if whole > 0 {
            activeSecondFraction -= Double(whole)
        }
        return whole
    }

    private func recomputeRollingRate(at now: Date) {
        let cutoff = now.addingTimeInterval(-windowSeconds)
        if let firstValid = timestamps.firstIndex(where: { $0 >= cutoff }) {
            if firstValid > 0 {
                timestamps.removeFirst(firstValid)
            }
        } else {
            timestamps.removeAll(keepingCapacity: true)
        }

        guard let first = timestamps.first, let last = timestamps.last else {
            currentKPM = 0
            currentWPM = 0
            isActivelyTyping = false
            return
        }

        let idleSeconds = now.timeIntervalSince(last)
        isActivelyTyping = idleSeconds <= 4.0

        if idleSeconds > 12.0 {
            currentKPM = 0
            currentWPM = 0
            return
        }

        let elapsed = max(minimumActiveWindowSeconds, min(windowSeconds, now.timeIntervalSince(first)))
        let rawKPM = (Double(timestamps.count) / elapsed) * 60.0
        currentKPM = Int(round(rawKPM))
        currentWPM = Int(round(rawKPM / 5.0))
    }

    private func rolloverDayIfNeeded(now: Date) {
        let currentKey = TypingStatsArchive.dateKey(for: now)
        if currentKey != activeDateKey {
            if hasUnsavedChanges {
                saveNow()
            }
            activeDateKey = currentKey
            timestamps.removeAll(keepingCapacity: true)
            lastKeystrokeTimestamp = nil
            activeSecondFraction = 0
        }
    }

    private func syncPublishedSummary(for now: Date) {
        let key = TypingStatsArchive.dateKey(for: now)
        let today = archive.days[key]
        todayKeystrokes = today?.totalKeystrokes ?? 0
        todayActiveSeconds = today?.activeSeconds ?? 0
        todayShortcuts = today?.shortcutKeys ?? 0
        peakKPM = max(today?.peakKPM ?? 0, currentKPM)
        todayTopApp = today?.topAppName
        todayTopShortcut = today?.topShortcut
        todayFocusSessions = today?.focusSessionsCount ?? 0
        todayFocusMinutes = today?.focusMinutes ?? 0

        lifetimeKeystrokes = archive.lifetime.totalKeystrokes
        lifetimeActiveDays = archive.lifetime.activeDaysCount
        longestStreakDays = archive.lifetime.longestStreakDays
        lifetimeFocusSessions = archive.lifetime.totalFocusSessions
        lifetimeFocusMinutes = archive.lifetime.totalFocusMinutes
    }

    private func scheduleDebouncedSave() {
        hasUnsavedChanges = true
        saveTask?.cancel()
        saveTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    private static func loadArchive(from url: URL) -> TypingStatsArchive? {
        guard let data = try? Data(contentsOf: url),
              var decoded = try? OhMyClockJSONCodec.makeDecoder().decode(TypingStatsArchive.self, from: data) else {
            return nil
        }
        decoded.recomputeLifetime()
        return decoded
    }
}
