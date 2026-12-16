import CoreGraphics
import Foundation
import Testing
@testable import OhMyClockCore

@Suite("ohmyclock Core Logic")
struct ClockTests {

    private func makeTempStorage() -> AppStoragePaths {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ohmyclock-tests-\(UUID().uuidString)", isDirectory: true)
        return AppStoragePaths(baseDirectory: dir)
    }

    @Test("ScreenCorner computes exact frames for all four corners respecting visibleFrame and margin")
    func cornerFrames() {
        let visibleFrame = CGRect(x: 0, y: 70, width: 1440, height: 805)
        let size = CGSize(width: 216, height: 96)
        let margin: CGFloat = 20

        let topLeft = ScreenCorner.topLeft.frame(for: size, in: visibleFrame, margin: margin)
        #expect(topLeft == CGRect(x: 20, y: 805 + 70 - 20 - 96, width: 216, height: 96))

        let topRight = ScreenCorner.topRight.frame(for: size, in: visibleFrame, margin: margin)
        #expect(topRight == CGRect(x: 1440 - 20 - 216, y: 875 - 20 - 96, width: 216, height: 96))

        let bottomLeft = ScreenCorner.bottomLeft.frame(for: size, in: visibleFrame, margin: margin)
        #expect(bottomLeft == CGRect(x: 20, y: 90, width: 216, height: 96))

        let bottomRight = ScreenCorner.bottomRight.frame(for: size, in: visibleFrame, margin: margin)
        #expect(bottomRight == CGRect(x: 1440 - 20 - 216, y: 90, width: 216, height: 96))
    }

    @Test("Magnetic corner snap detects nearby corner and ignores center placements")
    func magneticSnapDetection() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(width: 174, height: 174)

        let nearBottomRight = CGRect(origin: CGPoint(x: 1440 - 20 - 174 - 25, y: 38), size: size)
        let snapped = ScreenCorner.nearestSnapCorner(for: nearBottomRight, in: visibleFrame, margin: 20, snapThreshold: 64)
        #expect(snapped == .bottomRight)

        let centerFrame = CGRect(origin: CGPoint(x: 620, y: 360), size: size)
        let noSnap = ScreenCorner.nearestSnapCorner(for: centerFrame, in: visibleFrame, margin: 20, snapThreshold: 64)
        #expect(noSnap == nil)
    }

    @Test("Resizing without docked corner preserves center and clamps within visible bounds")
    func centerPreservingResizeAndClamp() {
        let visibleFrame = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let digitalFrame = CGRect(x: 600, y: 400, width: 216, height: 96)
        let analogSize = CGSize(width: 174, height: 174)

        let resized = ScreenCorner.resizedFrame(from: digitalFrame, to: analogSize, clampedTo: visibleFrame)
        #expect(abs(resized.midX - digitalFrame.midX) <= 1.0)
        #expect(abs(resized.midY - digitalFrame.midY) <= 1.0)
        #expect(resized.size == analogSize)
    }

    @Test("TimeSnapshot formats 12h/24h hours, date, and weekday accurately")
    func timeAndDateFormatting() {
        let tuesdayMidnight = TimeSnapshot(year: 2026, month: 12, day: 15, weekday: 3, hour24: 0, minute: 5, second: 9)
        #expect(tuesdayMidnight.hourString(uses24HourFormat: true) == "00")
        #expect(tuesdayMidnight.hourString(uses24HourFormat: false) == "12")
        #expect(tuesdayMidnight.meridiemText == "AM")
        #expect(tuesdayMidnight.minuteString == "05")
        #expect(tuesdayMidnight.secondString == "09")
        #expect(tuesdayMidnight.dateString == "12月15日")
        #expect(tuesdayMidnight.compactDateString == "12/15")
        #expect(tuesdayMidnight.weekdayString == "周二")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: true, compact: false) == "12月15日 · 周二")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: true, compact: true) == "12/15 周二")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: false) == "12月15日")
        #expect(tuesdayMidnight.metadataLine(showDate: false, showWeekday: true) == "周二")
        #expect(tuesdayMidnight.metadataLine(showDate: false, showWeekday: false) == nil)

        let afternoon = TimeSnapshot(hour24: 15, minute: 42, second: 0)
        #expect(afternoon.hourString(uses24HourFormat: true) == "15")
        #expect(afternoon.hourString(uses24HourFormat: false) == "3")
        #expect(afternoon.meridiemText == "PM")
    }

    @Test("TimeSnapshot calculates analog hand angles accurately")
    func analogAngles() {
        let threeThirty = TimeSnapshot(hour24: 15, minute: 30, second: 0)
        #expect(threeThirty.secondAngleDegrees(smooth: false) == 0.0)
        #expect(threeThirty.minuteAngleDegrees(smooth: false) == 180.0)
        #expect(threeThirty.hourAngleDegrees(smooth: false) == 105.0)

        let halfSecond = TimeSnapshot(hour24: 12, minute: 0, second: 15, nanosecond: 500_000_000)
        #expect(halfSecond.secondAngleDegrees(smooth: false) == 90.0)
        #expect(abs(halfSecond.secondAngleDegrees(smooth: true) - 93.0) < 0.001)
    }

    @Test("ClockStyle continuous scale adapts width for seconds and height for date/weekday metadata only")
    func continuousScaleDimensions() {
        let base = ClockStyle.digital.windowSize(scale: 1.0, showSeconds: false, hasMetadataLine: false)
        let withSeconds = ClockStyle.digital.windowSize(scale: 1.0, showSeconds: true, hasMetadataLine: false)
        let withMeta = ClockStyle.digital.windowSize(scale: 1.0, showSeconds: false, hasMetadataLine: true)
        let scaledUp = ClockStyle.digital.windowSize(scale: 1.5, showSeconds: false, hasMetadataLine: false)

        #expect(withSeconds.width > base.width)
        #expect(withSeconds.height == base.height)
        #expect(withMeta.height > base.height)
        #expect(scaledUp.width > base.width)
        #expect(scaledUp.height > base.height)

        let analog = ClockStyle.analog.windowSize(scale: 1.4)
        #expect(analog.width == analog.height)
        #expect(analog.width == 244.0)

        #expect(ClockSize.clampScale(0.1) == ClockSize.minScale)
        #expect(ClockSize.clampScale(5.0) == ClockSize.maxScale)
    }

    @Test("KeystrokeFormatter formats shortcuts in Apple glyph order and canonical heatmap labels")
    func keystrokeFormatting() {
        let cmdShiftP = KeyEventInput(
            keyCode: 35,
            charactersIgnoringModifiers: "p",
            characters: "P",
            hasCommand: true,
            hasShift: true
        )
        let formattedShortcut = KeystrokeFormatter.format(cmdShiftP, mode: .shortcutsOnly)
        #expect(formattedShortcut == FormattedKeystroke(label: "⇧⌘P", isShortcut: true, isPrintableText: false))
        #expect(KeystrokeFormatter.canonicalHeatmapKey(for: cmdShiftP) == "P")

        let ctrlOptSpace = KeyEventInput(
            keyCode: 49,
            charactersIgnoringModifiers: " ",
            hasControl: true,
            hasOption: true
        )
        #expect(KeystrokeFormatter.format(ctrlOptSpace, mode: .shortcutsOnly)?.label == "⌃⌥␣")
        #expect(KeystrokeFormatter.canonicalHeatmapKey(for: ctrlOptSpace) == "Space")

        let plainA = KeyEventInput(keyCode: 0, charactersIgnoringModifiers: "a", characters: "a")
        #expect(KeystrokeFormatter.format(plainA, mode: .shortcutsOnly) == nil)
        #expect(KeystrokeFormatter.format(plainA, mode: .allKeys) == FormattedKeystroke(label: "a", isShortcut: false, isPrintableText: true))
    }

    @MainActor
    @Test("KeystrokeDisplayState merges rapid plain typing and counts repeated shortcuts")
    func keystrokeDisplayStateMerging() {
        let state = KeystrokeDisplayState()
        let t0 = Date(timeIntervalSince1970: 1_000)

        state.push(FormattedKeystroke(label: "h", isShortcut: false, isPrintableText: true), at: t0)
        state.push(FormattedKeystroke(label: "i", isShortcut: false, isPrintableText: true), at: t0.addingTimeInterval(0.2))
        #expect(state.text == "hi")
        #expect(state.repeatCount == 1)
        #expect(state.isVisible == true)

        state.push(FormattedKeystroke(label: "⌘S", isShortcut: true, isPrintableText: false), at: t0.addingTimeInterval(0.5))
        state.push(FormattedKeystroke(label: "⌘S", isShortcut: true, isPrintableText: false), at: t0.addingTimeInterval(0.8))
        #expect(state.text == "⌘S")
        #expect(state.repeatCount == 2)

        state.hide()
        #expect(state.isVisible == false)
    }

    @MainActor
    @Test("TypingMetricsEngine records rich analytics (apps, shortcuts, key frequency, hourly, samples) and persists to fixed path")
    func richTypingAnalyticsAndPersistence() throws {
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectory) }

        let start = Date(timeIntervalSince1970: 1_797_386_400) // fixed timestamp
        let engine = TypingMetricsEngine(storagePaths: storage, windowSeconds: 60, minimumActiveWindowSeconds: 5, now: start, loadFromDisk: false)

        // 15 printable keys in Xcode + 3 shortcuts + 2 backspaces over 10 seconds
        for i in 0..<15 {
            engine.record(
                KeystrokeAnalyticsEvent(
                    timestamp: start.addingTimeInterval(Double(i) * 0.5),
                    canonicalKey: i % 2 == 0 ? "A" : "S",
                    isPrintable: true,
                    appBundleID: "com.apple.dt.Xcode",
                    appName: "Xcode"
                )
            )
        }
        for i in 0..<3 {
            engine.record(
                KeystrokeAnalyticsEvent(
                    timestamp: start.addingTimeInterval(7.5 + Double(i) * 0.5),
                    canonicalKey: "P",
                    shortcutLabel: "⇧⌘P",
                    isPrintable: false,
                    appBundleID: "com.apple.dt.Xcode",
                    appName: "Xcode"
                )
            )
        }
        for i in 0..<2 {
            engine.record(
                KeystrokeAnalyticsEvent(
                    timestamp: start.addingTimeInterval(9.0 + Double(i) * 0.5),
                    canonicalKey: "Backspace",
                    isPrintable: false,
                    isBackspace: true,
                    appBundleID: "com.google.Chrome",
                    appName: "Google Chrome"
                )
            )
        }

        engine.refresh(at: start.addingTimeInterval(10.0))
        engine.saveNow()

        #expect(engine.todayKeystrokes == 20)
        #expect(engine.currentKPM == 120)
        #expect(engine.currentWPM == 24)
        #expect(engine.todayTopApp == "Xcode")
        #expect(engine.todayTopShortcut == "⇧⌘P")
        #expect(engine.lifetimeKeystrokes == 20)
        #expect(engine.lifetimeActiveDays == 1)

        // Reload from fixed storage directory and verify all structured data survived intact
        let reloaded = TypingMetricsEngine(storagePaths: storage, now: start, loadFromDisk: true)
        let key = TypingStatsArchive.dateKey(for: start)
        let day = try #require(reloaded.archive.days[key])
        #expect(day.totalKeystrokes == 20)
        #expect(day.printableKeys == 15)
        #expect(day.shortcutKeys == 3)
        #expect(day.backspaceKeys == 2)
        #expect(day.keyFrequency["A"] == 8)
        #expect(day.keyFrequency["Backspace"] == 2)
        #expect(day.shortcutFrequency["⇧⌘P"] == 3)
        #expect(day.appBreakdown["com.apple.dt.Xcode"]?.keystrokes == 18)
        #expect(day.appBreakdown["com.google.Chrome"]?.keystrokes == 2)
        #expect(day.hourlyKeystrokes.reduce(0, +) == 20)
        #expect(!day.minuteSamples.isEmpty)

        // Idle decay keeps persisted daily & lifetime totals
        reloaded.refresh(at: start.addingTimeInterval(25.0))
        #expect(reloaded.currentKPM == 0)
        #expect(reloaded.todayKeystrokes == 20)
    }

    @MainActor
    @Test("TypingMetricsEngine exports JSON & CSV and supports merge and replace imports")
    func exportAndImportRoundTrip() throws {
        let storageA = makeTempStorage()
        let storageB = makeTempStorage()
        defer {
            try? FileManager.default.removeItem(at: storageA.baseDirectory)
            try? FileManager.default.removeItem(at: storageB.baseDirectory)
        }

        let day1 = Date(timeIntervalSince1970: 1_797_300_000)
        let day2 = day1.addingTimeInterval(86_400)

        let engineA = TypingMetricsEngine(storagePaths: storageA, now: day1, loadFromDisk: false)
        engineA.record(KeystrokeAnalyticsEvent(timestamp: day1, canonicalKey: "K", shortcutLabel: "⌘K", isPrintable: false, appBundleID: "com.apple.Terminal", appName: "Terminal"))
        engineA.record(KeystrokeAnalyticsEvent(timestamp: day2, canonicalKey: "E", isPrintable: true, appBundleID: "com.apple.Terminal", appName: "Terminal"))

        let settingsSnapshot = ClockSettingsSnapshot(style: .analog, clockScale: 1.35, theme: .nightRed, hudCorner: .bottomRight)
        let backupData = try engineA.exportBackupJSON(settings: settingsSnapshot, now: day2)
        let csvString = String(decoding: engineA.exportDailyCSVData(), as: UTF8.self)
        #expect(csvString.contains("date,total_keystrokes"))
        #expect(csvString.contains("Terminal"))
        #expect(csvString.contains("⌘K"))

        // Import into engineB that already has 1 keystroke on day1 -> merge should sum cleanly
        let engineB = TypingMetricsEngine(storagePaths: storageB, now: day2, loadFromDisk: false)
        engineB.record(KeystrokeAnalyticsEvent(timestamp: day1, canonicalKey: "A", isPrintable: true, appBundleID: "com.apple.dt.Xcode", appName: "Xcode"))

        let importedSettings = try engineB.importBackupJSON(backupData, mode: .merge, now: day2)
        #expect(importedSettings == settingsSnapshot)
        #expect(engineB.lifetimeKeystrokes == 3)
        #expect(engineB.lifetimeActiveDays == 2)
        #expect(engineB.longestStreakDays == 2)

        // Replace mode should overwrite with engineA's exact 2 keystrokes
        try engineB.importBackupJSON(backupData, mode: .replace, now: day2)
        #expect(engineB.lifetimeKeystrokes == 2)
        #expect(engineB.lifetimeActiveDays == 2)
    }

    @MainActor
    @Test("ClockSettings persists to unified settings.json and migrates legacy UserDefaults cleanly")
    func settingsUnifiedStorageAndMigration() {
        let storage = makeTempStorage()
        let suiteName = "ohmyclock.tests.\(UUID().uuidString)"
        let legacyDefaults = UserDefaults(suiteName: suiteName)!
        defer {
            try? FileManager.default.removeItem(at: storage.baseDirectory)
            legacyDefaults.removePersistentDomain(forName: suiteName)
        }

        // Seed legacy UserDefaults to verify one-time migration into settings.json
        legacyDefaults.set(ClockStyle.analog.rawValue, forKey: "ohmyclock.style")
        legacyDefaults.set(1.55, forKey: "ohmyclock.clockScale")
        legacyDefaults.set(true, forKey: "ohmyclock.showDate")

        let migrated = ClockSettings(storagePaths: storage, legacyDefaults: legacyDefaults)
        #expect(migrated.style == .analog)
        #expect(abs(migrated.clockScale - 1.55) < 0.001)
        #expect(migrated.showDate == true)
        #expect(FileManager.default.fileExists(atPath: storage.settingsFileURL.path))

        migrated.theme = .nightRed
        migrated.isAlwaysOnTop = false
        migrated.dock(to: .bottomLeft)
        migrated.dockHUD(to: .bottomRight)
        migrated.showSeconds = false
        migrated.showWeekday = true
        migrated.enableKeyCastr = false
        migrated.keyCastrMode = .allKeys
        migrated.showTypingMetrics = false
        migrated.hasCompletedPermissionOnboarding = true

        // Reload purely from settings.json (no UserDefaults)
        let reloaded = ClockSettings(storagePaths: storage, legacyDefaults: nil)
        #expect(reloaded.style == .analog)
        #expect(reloaded.theme == .nightRed)
        #expect(reloaded.isAlwaysOnTop == false)
        #expect(reloaded.dockedCorner == .bottomLeft)
        #expect(reloaded.hudCorner == .bottomRight)
        #expect(abs(reloaded.clockScale - 1.55) < 0.001)
        #expect(reloaded.showSeconds == false)
        #expect(reloaded.showDate == true)
        #expect(reloaded.showWeekday == true)
        #expect(reloaded.enableKeyCastr == false)
        #expect(reloaded.keyCastrMode == .allKeys)
        #expect(reloaded.showTypingMetrics == false)
        #expect(reloaded.hasCompletedPermissionOnboarding == true)
    }

    @MainActor
    @Test("EasterEggEngine triggers speed tiers, milestones, and iconic times with deduplication and cooldowns")
    func easterEggTriggersAndDeduplication() {
        let t0 = Date(timeIntervalSince1970: 1_797_386_400)
        let engine = EasterEggEngine(globalCooldownSeconds: 45, minimumKeystrokesForSpeedEgg: 25, now: t0)

        // Too few keystrokes -> no cold-start speed spike egg
        #expect(engine.evaluateTyping(currentKPM: 220, todayKeystrokes: 10, isActivelyTyping: true, enabled: true, now: t0) == nil)

        // Sustained 195 KPM -> Flow state egg triggers once
        let flowEgg = engine.evaluateTyping(currentKPM: 195, todayKeystrokes: 30, isActivelyTyping: true, enabled: true, now: t0)
        #expect(flowEgg?.id == "speed.flow")
        #expect(engine.isVisible == true)

        // Within cooldown -> suppressed
        #expect(engine.evaluateTyping(currentKPM: 280, todayKeystrokes: 80, isActivelyTyping: true, enabled: true, now: t0.addingTimeInterval(15)) == nil)

        // After cooldown -> Supersonic egg triggers
        let fastEgg = engine.evaluateTyping(currentKPM: 280, todayKeystrokes: 90, isActivelyTyping: true, enabled: true, now: t0.addingTimeInterval(60))
        #expect(fastEgg?.id == "speed.supersonic")

        // Same speed tier later same day -> deduplicated
        #expect(engine.evaluateTyping(currentKPM: 290, todayKeystrokes: 140, isActivelyTyping: true, enabled: true, now: t0.addingTimeInterval(130)) == nil)

        // 1,000 keystroke milestone -> triggers cleanly
        let milestoneEgg = engine.evaluateTyping(currentKPM: 140, todayKeystrokes: 1_000, isActivelyTyping: true, enabled: true, now: t0.addingTimeInterval(200))
        #expect(milestoneEgg?.id == "milestone.1000")

        // Iconic 09:41 Cupertino time
        let cupertinoEgg = engine.evaluateTime(
            snapshot: TimeSnapshot(hour24: 9, minute: 41, second: 0),
            isActivelyTyping: false,
            enabled: true,
            now: t0.addingTimeInterval(260)
        )
        #expect(cupertinoEgg?.id == "time.0941")

        // 10:24 Programmer moment
        let devEgg = engine.evaluateTime(
            snapshot: TimeSnapshot(hour24: 10, minute: 24, second: 0),
            isActivelyTyping: false,
            enabled: true,
            now: t0.addingTimeInterval(320)
        )
        #expect(devEgg?.id == "time.1024")

        // Disabled -> never triggers
        #expect(engine.evaluateTime(
            snapshot: TimeSnapshot(hour24: 11, minute: 11, second: 0),
            isActivelyTyping: false,
            enabled: false,
            now: t0.addingTimeInterval(400)
        ) == nil)
    }

    @MainActor
    @Test("KeybrInsightsAnalyzer computes EMA latency, keybr confidence, top words, finger load, and weak-key coaching")
    func keybrInsightsAndWordAnalytics() {
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectory) }

        let t0 = Date(timeIntervalSince1970: 1_797_386_400)
        let engine = TypingMetricsEngine(storagePaths: storage, now: t0, loadFromDisk: false)

        // Simulate typing the word "swift" twice quickly (150ms per key -> high confidence ~2.0)
        var cursor = t0
        for _ in 0..<2 {
            for ch in ["s", "w", "i", "f", "t"] {
                cursor = cursor.addingTimeInterval(0.15)
                engine.record(
                    KeystrokeAnalyticsEvent(
                        timestamp: cursor,
                        canonicalKey: ch.uppercased(),
                        typedCharacter: ch,
                        isPrintable: true,
                        appBundleID: "com.apple.dt.Xcode",
                        appName: "Xcode"
                    )
                )
            }
            cursor = cursor.addingTimeInterval(0.15)
            engine.record(KeystrokeAnalyticsEvent(timestamp: cursor, canonicalKey: "Space", isPrintable: false, isSpace: true))
        }

        // Simulate a tainted token containing digits ("pass123") -> MUST NOT be recorded in wordFrequency
        for ch in ["p", "a", "s", "s", "1", "2", "3"] {
            cursor = cursor.addingTimeInterval(0.20)
            engine.record(
                KeystrokeAnalyticsEvent(
                    timestamp: cursor,
                    canonicalKey: ch.uppercased(),
                    typedCharacter: ch,
                    isPrintable: true
                )
            )
        }
        cursor = cursor.addingTimeInterval(0.20)
        engine.record(KeystrokeAnalyticsEvent(timestamp: cursor, canonicalKey: "Space", isPrintable: false, isSpace: true))

        // Simulate slow & error-prone key "Z" (620ms latency + followed by Backspace -> low keybr confidence ~0.48)
        for _ in 0..<4 {
            cursor = cursor.addingTimeInterval(0.62)
            engine.record(KeystrokeAnalyticsEvent(timestamp: cursor, canonicalKey: "Z", typedCharacter: "z", isPrintable: true))
            cursor = cursor.addingTimeInterval(0.25)
            engine.record(KeystrokeAnalyticsEvent(timestamp: cursor, canonicalKey: "Backspace", isPrintable: false, isBackspace: true))
        }

        let summary = engine.makeInsights(scope: .today, now: cursor)

        // Top word must include "swift" (count 2) and strictly exclude "pass123"
        #expect(summary.topWords.first?.word == "swift")
        #expect(summary.topWords.first?.count == 2)
        #expect(!summary.topWords.contains(where: { $0.word.contains("pass") || $0.word.contains("123") }))

        // Weakest key must identify "Z" with low keybr confidence (< 0.65)
        let zReport = summary.allKeyReports["Z"]
        #expect(zReport != nil)
        #expect((zReport?.confidence ?? 99) < 0.65)
        #expect((zReport?.missProxyCount ?? 0) >= 3)
        #expect(summary.weakestKeys.first?.id == "Z")

        // Active letter coverage & finger loads populated
        #expect(summary.activeLetterCount >= 6)
        #expect(summary.leftHandShare + summary.rightHandShare > 0.99)
        #expect(!summary.focusRecommendations.isEmpty)
    }
}
