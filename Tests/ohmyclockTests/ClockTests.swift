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
        #expect(tuesdayMidnight.dateString(language: .zhHans) == "12月15日")
        #expect(tuesdayMidnight.dateString(language: .english) == "Dec 15")
        #expect(tuesdayMidnight.compactDateString == "12/15")
        #expect(tuesdayMidnight.weekdayString(language: .zhHans) == "周二")
        #expect(tuesdayMidnight.weekdayString(language: .english) == "Tue")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: true, compact: false, language: .zhHans) == "12月15日 · 周二")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: true, compact: true, language: .zhHans) == "12/15 周二")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: true, compact: false, language: .english) == "Dec 15 · Tue")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: true, compact: true, language: .english) == "12/15 Tue")
        #expect(tuesdayMidnight.metadataLine(showDate: true, showWeekday: false, language: .zhHans) == "12月15日")
        #expect(tuesdayMidnight.metadataLine(showDate: false, showWeekday: true, language: .zhHans) == "周二")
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

    @Test("L10n resolves bilingual English and Simplified Chinese strings from Bundle.module")
    func bilingualLocalization() {
        #expect(L10n.t("style.digital", language: .english) == "Digital Rectangle")
        #expect(L10n.t("style.digital", language: .zhHans) == "长方形数码表")
        #expect(L10n.t("focus.start25", language: .english) == "Focus 25m")
        #expect(L10n.t("focus.start25", language: .zhHans) == "专注 25 分钟")
    }

    @Test("NightModeResolver handles off, system dark mode, and overnight schedule wrap-around")
    func autoNightModePolicy() {
        #expect(NightModeResolver.isNightHour(23, startHour: 22, endHour: 7) == true)
        #expect(NightModeResolver.isNightHour(3, startHour: 22, endHour: 7) == true)
        #expect(NightModeResolver.isNightHour(14, startHour: 22, endHour: 7) == false)

        let darkResolved = NightModeResolver.effectiveTheme(
            baseTheme: .standByClassic,
            policy: .followSystemAppearance,
            isSystemDark: true
        )
        #expect(darkResolved == .nightRed)

        let lightResolved = NightModeResolver.effectiveTheme(
            baseTheme: .warmAmber,
            policy: .followSystemAppearance,
            isSystemDark: false
        )
        #expect(lightResolved == .warmAmber)

        let offResolved = NightModeResolver.effectiveTheme(
            baseTheme: .warmAmber,
            policy: .off,
            isSystemDark: true
        )
        #expect(offResolved == .warmAmber)
    }

    @MainActor
    @Test("FocusTimerEngine runs drift-free countdown, pause/resume, and completion callback")
    func focusTimerStateMachine() {
        let timer = FocusTimerEngine()
        var completedMinutes: Int?
        timer.onCompleted = { minutes in completedMinutes = minutes }

        let t0 = Date(timeIntervalSince1970: 2_000_000)
        timer.start(durationSeconds: 120, now: t0)
        #expect(timer.phase == .running)
        #expect(timer.formattedRemaining == "02:00")

        timer.sync(at: t0.addingTimeInterval(30))
        #expect(timer.formattedRemaining == "01:30")
        #expect(abs(timer.progress - 0.25) < 0.01)

        timer.pause(now: t0.addingTimeInterval(45))
        #expect(timer.phase == .paused)
        #expect(timer.formattedRemaining == "01:15")

        timer.resume(now: t0.addingTimeInterval(100))
        #expect(timer.phase == .running)
        timer.sync(at: t0.addingTimeInterval(180))
        #expect(timer.phase == .completed)
        #expect(completedMinutes == 2)
    }

    @Test("GhostProximityMath activates inside halo and yields to Option key override")
    func ghostProximityGeometry() {
        let frame = CGRect(x: 1000, y: 700, width: 200, height: 100)
        #expect(GhostProximityMath.shouldGhost(cursorLocation: CGPoint(x: 1050, y: 750), windowFrame: frame, halo: 14, isOptionKeyPressed: false) == true)
        #expect(GhostProximityMath.shouldGhost(cursorLocation: CGPoint(x: 990, y: 750), windowFrame: frame, halo: 14, isOptionKeyPressed: false) == true)
        #expect(GhostProximityMath.shouldGhost(cursorLocation: CGPoint(x: 1050, y: 750), windowFrame: frame, halo: 14, isOptionKeyPressed: true) == false)
        #expect(GhostProximityMath.shouldGhost(cursorLocation: CGPoint(x: 1050, y: 750), windowFrame: frame, halo: 14, isOptionKeyPressed: false, isMouseButtonPressed: true) == false)
        #expect(GhostProximityMath.shouldGhost(cursorLocation: CGPoint(x: 500, y: 500), windowFrame: frame, halo: 14, isOptionKeyPressed: false) == false)
    }

    @Test("ContributionHeatmapBuilder produces 52-week 364-day grid with quartile intensity levels")
    func contributionHeatmapGrid() {
        let end = Date(timeIntervalSince1970: 1_797_386_400)
        let key = TypingStatsArchive.dateKey(for: end)
        var rec = DailyTypingRecord(date: key)
        rec.totalKeystrokes = 1_000

        let weeks = ContributionHeatmapBuilder.build(days: [key: rec], endingAt: end, totalDays: 364)
        #expect(weeks.count == 52)
        #expect(weeks.flatMap { $0 }.count == 364)
        #expect(weeks.last?.last?.level == 4)
        #expect(ContributionHeatmapBuilder.intensityLevel(count: 0, maxCount: 1000) == 0)
        #expect(ContributionHeatmapBuilder.intensityLevel(count: 250, maxCount: 1000) == 2)
    }

    @Test("MicroPracticeEvaluator computes character accuracy, WPM, and completion")
    func microPracticeEvaluation() {
        var drill = MicroPracticeEvaluator(words: ["swift", "clock"])
        #expect(drill.targetText == "swift clock")

        let t0 = Date(timeIntervalSince1970: 3_000_000)
        drill.updateInput("swift ", now: t0)
        #expect(drill.isCompleted == false)
        #expect(drill.accuracy == 1.0)

        drill.updateInput("swift clocx", now: t0.addingTimeInterval(3.0))
        #expect(drill.isCompleted == true)
        #expect(drill.correctCharacterCount == 10)
        #expect(drill.estimatedWPM(at: t0.addingTimeInterval(3.0)) > 0)
    }

    @Test("Multi-layout keyboard model maps Colemak-DH ANSI/Matrix, Colemak, Dvorak, and Workman fingers accurately")
    func multiLayoutKeyboardProjection() {
        // Every layout must expose all 26 ASCII letters
        for layout in KeyboardLayoutPreset.allCases {
            #expect(MacKeyboardLayout.letterKeys(for: layout).count == 26)
        }

        // QWERTY vs Colemak-DH (ANSI Angle-Mod) vs Colemak-DH (Matrix)
        #expect(MacKeyboardLayout.spec(for: "E", layout: .qwerty)?.finger == .leftMiddle)
        #expect(MacKeyboardLayout.spec(for: "E", layout: .qwerty)?.row == .top)

        #expect(MacKeyboardLayout.spec(for: "E", layout: .colemakDH)?.finger == .rightMiddle)
        #expect(MacKeyboardLayout.spec(for: "E", layout: .colemakDH)?.row == .home)
        #expect(MacKeyboardLayout.spec(for: "N", layout: .colemakDH)?.finger == .rightIndex)
        #expect(MacKeyboardLayout.spec(for: "N", layout: .colemakDH)?.row == .home)
        #expect(MacKeyboardLayout.spec(for: "D", layout: .colemakDH)?.finger == .leftIndex)
        #expect(MacKeyboardLayout.spec(for: "D", layout: .colemakDH)?.row == .bottom)
        #expect(MacKeyboardLayout.spec(for: "X", layout: .colemakDH)?.finger == .leftRing)
        #expect(MacKeyboardLayout.spec(for: "H", layout: .colemakDH)?.finger == .rightIndex)

        // Matrix keeps Z on left pinky and D on left index
        #expect(MacKeyboardLayout.spec(for: "Z", layout: .colemakDHMatrix)?.finger == .leftPinky)
        #expect(MacKeyboardLayout.spec(for: "D", layout: .colemakDHMatrix)?.finger == .leftIndex)

        // Dvorak & Workman spot checks
        #expect(MacKeyboardLayout.spec(for: "O", layout: .dvorak)?.finger == .leftRing)
        #expect(MacKeyboardLayout.spec(for: "T", layout: .workman)?.finger == .leftIndex)

        // Same raw logical keystrokes ("E" x 100) must flip hand share from 100% left (QWERTY) to 100% right (Colemak-DH)
        var rec = DailyTypingRecord(date: "2026-12-16")
        rec.totalKeystrokes = 100
        rec.keyFrequency["E"] = 100

        let qwertySummary = KeybrInsightsAnalyzer.analyze(records: [rec], layout: .qwerty)
        let colemakDHSummary = KeybrInsightsAnalyzer.analyze(records: [rec], layout: .colemakDH)
        #expect(qwertySummary.leftHandShare == 1.0)
        #expect(colemakDHSummary.rightHandShare == 1.0)
    }

    @Test("ClockTimezonePreset resolves IANA calendars and badge labels cleanly")
    func clockTimezoneResolution() {
        #expect(ClockTimezonePreset.system.badgeLabel == nil)
        #expect(ClockTimezonePreset.utc.badgeLabel == "UTC")
        #expect(ClockTimezonePreset.tokyo.badgeLabel == "JST")

        // 2026-12-16 00:00:00 UTC == 09:00 JST
        let utcMidnight = Date(timeIntervalSince1970: 1_797_379_200)
        let utcSnap = TimeSnapshot(date: utcMidnight, calendar: ClockTimezonePreset.utc.calendar)
        let tokyoSnap = TimeSnapshot(date: utcMidnight, calendar: ClockTimezonePreset.tokyo.calendar)
        #expect(utcSnap.hour24 == 0)
        #expect(tokyoSnap.hour24 == 9)
    }

    @Test("HourlyChimeDetector triggers once per top-of-hour and deduplicates within the window")
    func hourlyChimeDeduplication() {
        var detector = HourlyChimeDetector()
        let offHour = TimeSnapshot(year: 2026, month: 12, day: 16, hour24: 14, minute: 30, second: 0)
        let top14a = TimeSnapshot(year: 2026, month: 12, day: 16, hour24: 14, minute: 0, second: 1)
        let top14b = TimeSnapshot(year: 2026, month: 12, day: 16, hour24: 14, minute: 0, second: 4)
        let top15 = TimeSnapshot(year: 2026, month: 12, day: 16, hour24: 15, minute: 0, second: 0)

        #expect(detector.shouldTrigger(snapshot: top14a, mode: .off) == false)
        #expect(detector.shouldTrigger(snapshot: offHour, mode: .visualPulse) == false)
        #expect(detector.shouldTrigger(snapshot: top14a, mode: .visualPulse) == true)
        #expect(detector.shouldTrigger(snapshot: top14b, mode: .visualPulse) == false)
        #expect(detector.shouldTrigger(snapshot: top15, mode: .subtleSound) == true)
    }

    @MainActor
    @Test("Focus sessions persist across reloads, merge cleanly, and export in CSV")
    func focusSessionPersistenceAndExtend() throws {
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectory) }

        let now = Date(timeIntervalSince1970: 1_797_386_400)
        let timer = FocusTimerEngine()
        timer.start(minutes: 25, now: now)
        timer.extend(minutes: 5, now: now)
        #expect(timer.totalMinutes == 30)

        let engine = TypingMetricsEngine(storagePaths: storage, now: now, loadFromDisk: false)
        engine.recordFocusSession(minutes: 25, at: now)
        engine.recordFocusSession(minutes: 50, at: now)
        #expect(engine.todayFocusSessions == 2)
        #expect(engine.todayFocusMinutes == 75)
        #expect(engine.lifetimeFocusSessions == 2)
        #expect(engine.lifetimeFocusMinutes == 75)

        let reloaded = TypingMetricsEngine(storagePaths: storage, now: now, loadFromDisk: true)
        #expect(reloaded.todayFocusSessions == 2)
        #expect(reloaded.todayFocusMinutes == 75)

        let csv = String(decoding: reloaded.exportDailyCSVData(), as: UTF8.self)
        #expect(csv.contains("focus_sessions,focus_minutes"))
        #expect(csv.contains(",2,75,"))
    }

    @Test("SemanticVersion parses v-prefixed release tags and compares accurately")
    func semanticVersionComparison() throws {
        let v110 = try #require(SemanticVersion(parsing: "v1.1.0"))
        let v120 = try #require(SemanticVersion(parsing: "1.2.0"))
        let v121 = try #require(SemanticVersion(parsing: "v1.2.1-beta.1"))
        let v200 = try #require(SemanticVersion(parsing: "2.0"))

        #expect(v110 < v120)
        #expect(v120 < v121)
        #expect(v121 < v200)
        #expect(SemanticVersion(parsing: "invalid") == nil)
    }

    @MainActor
    @Test("ClockSettings persists keyboardLayout, timezonePreset, hourlyChimeMode, and display IDs")
    func settingsV13Persistence() {
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectory) }

        let settings = ClockSettings(storagePaths: storage, legacyDefaults: nil)
        settings.keyboardLayout = .colemakDH
        settings.timezonePreset = .tokyo
        settings.hourlyChimeMode = .subtleSound
        settings.preferredClockDisplayID = 42
        settings.preferredStandByDisplayID = 99

        let reloaded = ClockSettings(storagePaths: storage, legacyDefaults: nil)
        #expect(reloaded.keyboardLayout == .colemakDH)
        #expect(reloaded.timezonePreset == .tokyo)
        #expect(reloaded.hourlyChimeMode == .subtleSound)
        #expect(reloaded.preferredClockDisplayID == 42)
        #expect(reloaded.preferredStandByDisplayID == 99)
    }

    @MainActor
    @Test("TypingMetricsEngine clears rolling last 24 hours accurately while preserving older history, and clears all data")
    func clearLast24HoursAndClearAllData() {
        let storage = makeTempStorage()
        defer { try? FileManager.default.removeItem(at: storage.baseDirectory) }

        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        // Fixed "now": 2026-12-16 14:30:00 UTC
        let now = cal.date(from: DateComponents(year: 2026, month: 12, day: 16, hour: 14, minute: 30))!
        // 3 days ago: 2026-12-13 10:00:00 UTC (MUST survive 24h clear)
        let oldDate = cal.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 10, minute: 0))!
        // Yesterday morning: 2026-12-15 09:00:00 UTC (>24h ago, MUST survive 24h clear)
        let ydayEarly = cal.date(from: DateComponents(year: 2026, month: 12, day: 15, hour: 9, minute: 0))!

        let engine = TypingMetricsEngine(storagePaths: storage, now: oldDate, loadFromDisk: false)
        // Manually seed clean deterministic multi-day records
        var oldRec = DailyTypingRecord(date: TypingStatsArchive.dateKey(for: oldDate, calendar: cal))
        oldRec.totalKeystrokes = 500
        oldRec.hourlyKeystrokes[10] = 500

        var ydayRec = DailyTypingRecord(date: TypingStatsArchive.dateKey(for: ydayEarly, calendar: cal))
        ydayRec.totalKeystrokes = 300
        ydayRec.hourlyKeystrokes[9] = 100
        ydayRec.hourlyKeystrokes[20] = 200
        ydayRec.minuteSamples = [
            KPMSample(minuteOfDay: 9 * 60, keystrokes: 100, peakKPM: 120, peakWPM: 24),
            KPMSample(minuteOfDay: 20 * 60, keystrokes: 200, peakKPM: 150, peakWPM: 30)
        ]

        var todayRec = DailyTypingRecord(date: TypingStatsArchive.dateKey(for: now, calendar: cal))
        todayRec.totalKeystrokes = 400
        todayRec.hourlyKeystrokes[11] = 400
        todayRec.focusSessionsCount = 2
        todayRec.focusMinutes = 50

        var seeded = TypingStatsArchive(now: now)
        seeded.days[oldRec.date] = oldRec
        seeded.days[ydayRec.date] = ydayRec
        seeded.days[todayRec.date] = todayRec
        seeded.recomputeLifetime()
        let encoded = try! OhMyClockJSONCodec.makeEncoder().encode(seeded)
        _ = try! engine.importBackupJSON(encoded, mode: .replace, now: now)

        // Impact preview for Last 24 Hours: today (400) + yesterday hour >= 14 (200) = 600 keys, 2 days, 2 focus sessions
        let impact24 = engine.estimateClearImpact(scope: .last24Hours, now: now, calendar: cal)
        #expect(impact24.keystrokesCount == 600)
        #expect(impact24.affectedDaysCount == 2)
        #expect(impact24.focusSessionsCount == 2)

        // Execute Clear Last 24 Hours -> today removed, yesterday pruned to 100, 3-days-ago intact (500)
        engine.clearLast24Hours(now: now, calendar: cal)
        #expect(engine.archive.days[todayRec.date] == nil)
        #expect(engine.archive.days[ydayRec.date]?.totalKeystrokes == 100)
        #expect(engine.archive.days[ydayRec.date]?.minuteSamples.count == 1)
        #expect(engine.archive.days[oldRec.date]?.totalKeystrokes == 500)
        #expect(engine.lifetimeKeystrokes == 600)

        // Execute Clear All Data -> everything wiped cleanly
        let impactAll = engine.estimateClearImpact(scope: .allData, now: now, calendar: cal)
        #expect(impactAll.keystrokesCount == 600)
        engine.clearAllData(now: now)
        #expect(engine.lifetimeKeystrokes == 0)
        #expect(engine.archive.days.isEmpty)
    }

    @Test("LayoutComparisonSimulator computes Home Row %, SFB %, and Hand Alternation across QWERTY and Colemak-DH")
    func bigramSFBAndWhatIfSimulator() {
        var rec = DailyTypingRecord(date: "2026-12-16")
        rec.totalKeystrokes = 200
        // Common English home-row letters in Colemak-DH: A, R, S, T, N, E, I, O
        rec.keyFrequency = ["E": 50, "T": 40, "N": 40, "I": 35, "O": 35]
        // "ED" is a classic QWERTY Same-Finger Bigram (both left middle finger!), whereas in Colemak-DH E is right middle & D is left index (hand alternation!)
        rec.bigramStats = [
            "ED": BigramStats(count: 60, filteredLatencyMs: 240),
            "EN": BigramStats(count: 40, filteredLatencyMs: 130)
        ]

        let qwerty = LayoutComparisonSimulator.evaluate(keyFrequency: rec.keyFrequency, bigramStats: rec.bigramStats, layout: .qwerty)
        let colemakDH = LayoutComparisonSimulator.evaluate(keyFrequency: rec.keyFrequency, bigramStats: rec.bigramStats, layout: .colemakDH)

        // On Colemak-DH, E/T/N/I/O are ALL on home row (100%!), while on QWERTY none of them are (0%)
        #expect(colemakDH.homeRowShare == 1.0)
        #expect(qwerty.homeRowShare == 0.0)
        // "ED" is SFB on QWERTY (60%) and 0% SFB on Colemak-DH
        #expect(abs(qwerty.sfbShare - 0.60) < 0.01)
        #expect(colemakDH.sfbShare == 0.0)
        #expect(colemakDH.handAlternationShare >= 0.59)

        let summary = KeybrInsightsAnalyzer.analyze(records: [rec], layout: .qwerty)
        #expect(summary.slowestBigrams.first?.id == "ED")
        #expect(summary.slowestBigrams.first?.isSameFinger == true)
        #expect(summary.layoutComparisons.count == KeyboardLayoutPreset.standardPresets.count)
    }

    @Test("CustomKeymapConfig remaps individual physical slots and fingers on top of a base preset")
    func customKeymapSlotOverrides() {
        // Remap Row 2 Col 0 (Escape slot) to Backspace on left pinky, and Row 2 Col 10 (';' slot) to 'Z' on right ring
        let config = CustomKeymapConfig(
            basePreset: .colemakDH,
            overrides: [
                CustomKeymapConfig.slotKey(row: 2, col: 0): CustomKeySlotOverride(canonicalKey: "Backspace", displayLabel: "⌫", finger: .leftPinky),
                CustomKeymapConfig.slotKey(row: 2, col: 10): CustomKeySlotOverride(canonicalKey: "Z", displayLabel: "Z", finger: .rightRing)
            ]
        )

        let rows = MacKeyboardLayout.rows(for: .custom, customConfig: config)
        #expect(rows[2][0].id == "Backspace")
        #expect(rows[2][0].finger == .leftPinky)
        #expect(MacKeyboardLayout.spec(for: "Z", layout: .custom, customConfig: config)?.finger == .rightRing)
    }

    @Test("URLCommandRouter parses all ohmyclock:// automation commands")
    func urlSchemeParsing() {
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://focus?minutes=45")!) == .focusStart(minutes: 45))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://focus/pause")!) == .focusPause)
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://focus?action=stop")!) == .focusStop)
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://standby?state=on")!) == .standBy(state: .on))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://privacy/toggle")!) == .privacy(state: .toggle))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://clock?state=hide")!) == .clockVisibility(state: .off))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://style?name=flip")!) == .setStyle(.flip))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://theme?name=nightRed")!) == .setTheme(.nightRed))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://insights")!) == .openInsights)
        #expect(URLCommandRouter.parse(URL(string: "https://example.com/focus")!) == nil)
    }

    @Test("Flip clock style cycles cleanly and HotKeyBinding formats modifiers accurately")
    func flipClockAndCustomHotKeyBinding() {
        #expect(ClockStyle.digital.toggled == .analog)
        #expect(ClockStyle.analog.toggled == .flip)
        #expect(ClockStyle.flip.toggled == .digital)
        let flipWithSecs = ClockStyle.flip.windowSize(scale: 1.0, showSeconds: true, hasMetadataLine: true)
        let flipBase = ClockStyle.flip.windowSize(scale: 1.0, showSeconds: false, hasMetadataLine: false)
        #expect(flipWithSecs.width > flipBase.width)
        #expect(flipWithSecs.height > flipBase.height)

        let custom = HotKeyBinding(
            keyCode: GlobalHotKeyAction.toggleQuickFocus.keyCode,
            carbonModifiers: HotKeyBinding.carbonModifiers(command: true, option: false, control: false, shift: true)
        )
        #expect(custom.isValidGlobalShortcut == true)
        #expect(custom.displayString == "⇧⌘F")

        let invalid = HotKeyBinding(keyCode: 0, carbonModifiers: 0)
        #expect(invalid.isValidGlobalShortcut == false)
    }

    @Test("ErgonomicBreakGuard detects sustained typing bursts and resets cleanly after a 3-minute rest")
    func ergonomicBreakGuardBehavior() {
        var guardEngine = ErgonomicBreakGuard(restResetGapSeconds: 180, minimumBurstKeystrokes: 10, reminderCooldownSeconds: 600)
        let t0 = Date(timeIntervalSince1970: 5_000_000)

        // 9 keys within 1 minute -> no reminder
        for i in 0..<9 {
            #expect(guardEngine.recordKeystroke(at: t0.addingTimeInterval(Double(i) * 5), interval: .minutes45) == nil)
        }

        // Rest for 4 minutes -> burst resets
        #expect(guardEngine.recordKeystroke(at: t0.addingTimeInterval(300), interval: .minutes45) == nil)
        #expect(guardEngine.burstKeystrokes == 1)

        // Sustained activity past 45m with >= 10 keys -> triggers reminder once
        let start2 = t0.addingTimeInterval(300)
        var triggered: Int?
        for i in 1...12 {
            // 12 keystrokes spaced across 46 minutes (gap 170s < 180s rest gap)
            let ts = start2.addingTimeInterval(Double(i) * 170.0)
            if let mins = guardEngine.recordKeystroke(at: ts, interval: .minutes45) {
                triggered = mins
            }
        }
        // 12 * 170s = 2040s (34m) < 45m -> push to 46m (2760s)
        #expect(triggered == nil)
        for i in 13...18 {
            let ts = start2.addingTimeInterval(Double(i) * 170.0)
            if let mins = guardEngine.recordKeystroke(at: ts, interval: .minutes45) {
                triggered = mins
            }
        }
        #expect(triggered != nil)
        #expect((triggered ?? 0) >= 45)
    }

    @Test("AudioSpectrumAnalyzer separates bass/mid/treble via vDSP FFT, smooths without strobe, and decays cleanly on silence")
    func audioSpectrumAnalyzerDSP() {
        let sampleRate = 48_000.0
        let frameSize = 1024

        // 1. Pure 90 Hz bass tone -> locks on immediately within 2 frames (~33ms) and bass dominates treble
        let bassAnalyzer = AudioSpectrumAnalyzer()
        let bassSamples: [Float] = (0..<frameSize).map { i in
            Float(0.45 * sin(2.0 * .pi * 90.0 * Double(i) / sampleRate))
        }
        let onset1 = bassAnalyzer.process(samples: bassSamples, sampleRate: sampleRate, dt: 1.0 / 60.0)
        let onset2 = bassAnalyzer.process(samples: bassSamples, sampleRate: sampleRate, dt: 1.0 / 60.0)
        #expect(onset1.isAudible == true)
        #expect(onset2.bass > 0.40)

        var bassMetrics = onset2
        for _ in 0..<6 {
            bassMetrics = bassAnalyzer.process(samples: bassSamples, sampleRate: sampleRate, dt: 1.0 / 60.0)
        }
        #expect(bassMetrics.isAudible == true)
        #expect(bassMetrics.bass > 0.45)
        #expect(bassMetrics.bass > bassMetrics.treble * 2.5)

        // 2. Pure 5200 Hz treble tone -> treble dominates bass
        let trebleAnalyzer = AudioSpectrumAnalyzer()
        let trebleSamples: [Float] = (0..<frameSize).map { i in
            Float(0.45 * sin(2.0 * .pi * 5200.0 * Double(i) / sampleRate))
        }
        var trebleMetrics = AudioFrameMetrics.silent
        for _ in 0..<8 {
            trebleMetrics = trebleAnalyzer.process(samples: trebleSamples, sampleRate: sampleRate, dt: 1.0 / 30.0)
        }
        #expect(trebleMetrics.isAudible == true)
        #expect(trebleMetrics.treble > 0.35)
        #expect(trebleMetrics.treble > trebleMetrics.bass * 2.5)

        // 3. Silence decay cools smoothly back to zero without abrupt snap
        var cooled = bassMetrics
        for _ in 0..<120 {
            cooled = bassAnalyzer.stepIdleDecay(dt: 1.0 / 30.0)
        }
        #expect(cooled.isAudible == false)
        #expect(cooled.energy == 0)

        // 4. Synthetic preview wave rises smoothly and dissolves at end
        let midPreview = AudioSpectrumAnalyzer.syntheticDemoMetrics(at: 2.5)
        let endPreview = AudioSpectrumAnalyzer.syntheticDemoMetrics(at: 6.5)
        #expect(midPreview.isAudible == true)
        #expect(midPreview.energy > 0.15)
        #expect(endPreview.isAudible == false)
    }

    @Test("AudioSpectrumAnalyzer separates stereo left/right instruments, center vocals, sub-kick, and high-frequency stereo pan")
    func audioStereoSpatialSeparation() {
        let sampleRate = 48_000.0
        let frameSize = 1024
        let zeros = [Float](repeating: 0, count: frameSize)

        // 1. Left-panned 1500 Hz instrument -> instrumentLeft dominates instrumentRight
        let leftAnalyzer = AudioSpectrumAnalyzer()
        let tone1500: [Float] = (0..<frameSize).map { i in
            Float(0.45 * sin(2.0 * .pi * 1500.0 * Double(i) / sampleRate))
        }
        var leftOut = AudioFrameMetrics.silent
        for _ in 0..<6 {
            leftOut = leftAnalyzer.processStereo(left: tone1500, right: zeros, sampleRate: sampleRate, dt: 1.0 / 60.0)
        }
        #expect(leftOut.instrumentLeft > 0.40)
        #expect(leftOut.instrumentLeft > leftOut.instrumentRight * 3.0)

        // 2. Right-panned 7200 Hz hi-hat -> airShimmer active and airPan leans strongly right (> +0.5)
        let rightAirAnalyzer = AudioSpectrumAnalyzer()
        let tone7200: [Float] = (0..<frameSize).map { i in
            Float(0.45 * sin(2.0 * .pi * 7200.0 * Double(i) / sampleRate))
        }
        var rightAirOut = AudioFrameMetrics.silent
        for _ in 0..<10 {
            rightAirOut = rightAirAnalyzer.processStereo(left: zeros, right: tone7200, sampleRate: sampleRate, dt: 1.0 / 60.0)
        }
        #expect(rightAirOut.airShimmer > 0.35)
        #expect(rightAirOut.airPan > 0.5)

        // 3. Center-panned (L == R) 600 Hz vocal -> vocalCenter strongly elevated
        let vocalAnalyzer = AudioSpectrumAnalyzer()
        let tone600: [Float] = (0..<frameSize).map { i in
            Float(0.45 * sin(2.0 * .pi * 600.0 * Double(i) / sampleRate))
        }
        var vocalOut = AudioFrameMetrics.silent
        for _ in 0..<6 {
            vocalOut = vocalAnalyzer.processStereo(left: tone600, right: tone600, sampleRate: sampleRate, dt: 1.0 / 60.0)
        }
        #expect(vocalOut.vocalCenter > 0.40)
    }

    @Test("Audio glow palettes, settings persistence, and ohmyclock://audioglow URL route work end-to-end")
    @MainActor
    func audioGlowThemeSettingsAndURL() throws {
        // Every StandBy theme has a distinct palette and Night Red keeps lower glare
        let classic = ClockTheme.standByClassic.audioAuraPalette
        let night = ClockTheme.nightRed.audioAuraPalette
        let amber = ClockTheme.warmAmber.audioAuraPalette
        let graphite = ClockTheme.graphite.audioAuraPalette
        #expect(classic != night)
        #expect(amber != graphite)
        #expect(night.opacityScale < classic.opacityScale)

        // URL scheme routes
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://audioglow/on")!) == .audioGlow(state: .on))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://audioglow?state=off")!) == .audioGlow(state: .off))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://aura")!) == .audioGlow(state: .toggle))

        // Settings persistence round-trip
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ohmyclock-audio-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let paths = AppStoragePaths(baseDirectory: tempDir)
        let s1 = ClockSettings(storagePaths: paths, legacyDefaults: nil)
        #expect(s1.enableAudioGlow == false)
        #expect(s1.audioGlowIntensity == .balanced)

        s1.enableAudioGlow = true
        s1.audioGlowIntensity = .vivid

        let s2 = ClockSettings(storagePaths: paths, legacyDefaults: nil)
        #expect(s2.enableAudioGlow == true)
        #expect(s2.audioGlowIntensity == .vivid)
    }

    @Test("ClockFontStyle parses aliases, URL scheme routes, and persists across ClockSettings reloads")
    @MainActor
    func clockFontStylePersistenceAndParsing() {
        #expect(ClockFontStyle.allCases.count == 6)
        #expect(ClockFontStyle.parse(alias: "rounded") == .standByRounded)
        #expect(ClockFontStyle.parse(alias: "tall") == .posterTall)
        #expect(ClockFontStyle.parse(alias: "poster") == .posterTall)
        #expect(ClockFontStyle.parse(alias: "swiss") == .swissClean)
        #expect(ClockFontStyle.parse(alias: "serif") == .editorialSerif)
        #expect(ClockFontStyle.parse(alias: "thin") == .ultraLight)
        #expect(ClockFontStyle.parse(alias: "mono") == .studioMono)
        #expect(ClockFontStyle.parse(alias: "editorialSerif") == .editorialSerif)
        #expect(ClockFontStyle.parse(alias: "unknown") == nil)

        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://font?name=serif")!) == .setFontStyle(.editorialSerif))
        #expect(URLCommandRouter.parse(URL(string: "ohmyclock://font/tall")!) == .setFontStyle(.posterTall))

        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ohmyclock-font-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let paths = AppStoragePaths(baseDirectory: tempDir)
        let s1 = ClockSettings(storagePaths: paths, legacyDefaults: nil)
        #expect(s1.clockFontStyle == .standByRounded)
        s1.clockFontStyle = .editorialSerif

        let s2 = ClockSettings(storagePaths: paths, legacyDefaults: nil)
        #expect(s2.clockFontStyle == .editorialSerif)
    }

    @Test("HUDClockAlignment computes above/below attached frames, leading/center/trailing alignment, and magnetic snap zones")
    @MainActor
    func hudMagneticClockDocking() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let hudSize = CGSize(width: 276, height: 144)

        // Clock in lower half -> HUD attaches ABOVE clock with exact 10pt gap
        let lowerClock = CGRect(x: 900, y: 120, width: 320, height: 170)
        let trailingAbove = HUDClockAlignment.attachedHUDLayout(
            hudSize: hudSize,
            clockFrame: lowerClock,
            in: screen,
            alignment: .trailing,
            gap: 10
        )
        #expect(trailingAbove.placeAbove == true)
        #expect(trailingAbove.frame.minY == lowerClock.maxY + 10)
        #expect(trailingAbove.frame.maxX == lowerClock.maxX)

        let centerAbove = HUDClockAlignment.attachedHUDLayout(
            hudSize: hudSize,
            clockFrame: lowerClock,
            in: screen,
            alignment: .center,
            gap: 10
        )
        #expect(centerAbove.frame.midX == lowerClock.midX)

        let leadingAbove = HUDClockAlignment.attachedHUDLayout(
            hudSize: hudSize,
            clockFrame: lowerClock,
            in: screen,
            alignment: .leading,
            gap: 10
        )
        #expect(leadingAbove.frame.minX == lowerClock.minX)

        // Clock near top-right below Menu Bar -> HUD flips cleanly BELOW clock
        let topClock = CGRect(x: 1100, y: 700, width: 320, height: 170)
        let belowLayout = HUDClockAlignment.attachedHUDLayout(
            hudSize: hudSize,
            clockFrame: topClock,
            in: screen,
            alignment: .trailing,
            gap: 10
        )
        #expect(belowLayout.placeAbove == false)
        #expect(belowLayout.frame.maxY == topClock.minY - 10)

        // Magnetic drop snap detects leading, center, trailing, and nil when dragged far away
        #expect(HUDClockAlignment.magneticSnapAlignment(
            pillCenterX: lowerClock.minX + 40,
            pillYRange: (lowerClock.maxY + 8)...(lowerClock.maxY + 42),
            clockFrame: lowerClock
        ) == .leading)
        #expect(HUDClockAlignment.magneticSnapAlignment(
            pillCenterX: lowerClock.midX,
            pillYRange: (lowerClock.maxY + 8)...(lowerClock.maxY + 42),
            clockFrame: lowerClock
        ) == .center)
        #expect(HUDClockAlignment.magneticSnapAlignment(
            pillCenterX: lowerClock.maxX - 40,
            pillYRange: (lowerClock.maxY + 8)...(lowerClock.maxY + 42),
            clockFrame: lowerClock
        ) == .trailing)
        #expect(HUDClockAlignment.magneticSnapAlignment(
            pillCenterX: 100,
            pillYRange: 100...134,
            clockFrame: lowerClock
        ) == nil)

        // Default persisted settings attach HUD to clock at trailing alignment
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("ohmyclock-hud-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }
        let paths = AppStoragePaths(baseDirectory: tempDir)
        let s1 = ClockSettings(storagePaths: paths, legacyDefaults: nil)
        #expect(s1.hudAttachedToClock == true)
        #expect(s1.hudClockAlignment == .trailing)
        s1.attachHUDToClock(alignment: .center)
        let s2 = ClockSettings(storagePaths: paths, legacyDefaults: nil)
        #expect(s2.hudAttachedToClock == true)
        #expect(s2.hudClockAlignment == .center)
    }

    @Test("OptionMiddleClickTrigger detects pure Option + middle mouse click and debounces rapid bounces")
    func optionMiddleClickStandByToggle() {
        var trigger = OptionMiddleClickTrigger(debounceInterval: 0.25)

        // Wrong button or missing Option -> ignored
        #expect(trigger.shouldTrigger(buttonNumber: 0, optionPressed: true, otherModifiersPressed: false, timestamp: 1.0) == false)
        #expect(trigger.shouldTrigger(buttonNumber: 2, optionPressed: false, otherModifiersPressed: false, timestamp: 1.0) == false)
        // Extra modifier (e.g. Cmd+Option+Middle) -> ignored so it won't conflict with other apps
        #expect(trigger.shouldTrigger(buttonNumber: 2, optionPressed: true, otherModifiersPressed: true, timestamp: 1.0) == false)

        // Pure Option + Middle click -> triggers
        #expect(trigger.shouldTrigger(buttonNumber: 2, optionPressed: true, otherModifiersPressed: false, timestamp: 1.0) == true)
        // Hardware switch bounce 80ms later -> debounced
        #expect(trigger.shouldTrigger(buttonNumber: 2, optionPressed: true, otherModifiersPressed: false, timestamp: 1.08) == false)
        // Deliberate second click 400ms later -> triggers again (exits fullscreen)
        #expect(trigger.shouldTrigger(buttonNumber: 2, optionPressed: true, otherModifiersPressed: false, timestamp: 1.40) == true)
    }
}
