import CoreGraphics
import Foundation
import Testing
@testable import OhMyClockCore

@Suite("ohmyclock Core Logic")
struct ClockTests {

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

    @Test("KeystrokeFormatter formats shortcuts in Apple glyph order and filters plain typing in shortcutsOnly mode")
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

        let ctrlOptSpace = KeyEventInput(
            keyCode: 49,
            charactersIgnoringModifiers: " ",
            hasControl: true,
            hasOption: true
        )
        #expect(KeystrokeFormatter.format(ctrlOptSpace, mode: .shortcutsOnly)?.label == "⌃⌥␣")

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
    @Test("TypingMetricsEngine computes rolling KPM/WPM, peak, today total, and decays when idle")
    func typingMetricsCalculation() {
        let start = Date(timeIntervalSince1970: 10_000)
        let engine = TypingMetricsEngine(windowSeconds: 60, minimumActiveWindowSeconds: 5, now: start)

        // 20 keystrokes over 10 seconds => 120 KPM, 24 WPM
        for i in 0..<20 {
            let ts = start.addingTimeInterval(Double(i) * 0.5)
            engine.recordKeystroke(at: ts)
        }
        engine.refresh(at: start.addingTimeInterval(10.0))

        #expect(engine.todayKeystrokes == 20)
        #expect(engine.currentKPM == 120)
        #expect(engine.currentWPM == 24)
        #expect(engine.peakKPM >= 120)
        #expect(engine.isActivelyTyping == true)

        // Idle for >12 seconds => live rate smoothly decays to 0 while keeping today total & peak
        engine.refresh(at: start.addingTimeInterval(25.0))
        #expect(engine.currentKPM == 0)
        #expect(engine.currentWPM == 0)
        #expect(engine.todayKeystrokes == 20)
        #expect(engine.peakKPM >= 120)

        engine.reset(now: start.addingTimeInterval(26.0))
        #expect(engine.todayKeystrokes == 0)
        #expect(engine.peakKPM == 0)
    }

    @MainActor
    @Test("ClockSettings persists KeyCastr, typing metrics, continuous scale, display info toggles, and corner")
    func settingsPersistence() {
        let suiteName = "ohmyclock.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = ClockSettings(defaults: defaults)
        #expect(settings.style == .digital)
        #expect(settings.isAlwaysOnTop == true)
        #expect(settings.dockedCorner == .topRight)
        #expect(settings.hudCorner == .bottomLeft)
        #expect(settings.clockScale == 1.0)
        #expect(settings.enableKeyCastr == true)
        #expect(settings.keyCastrMode == .shortcutsOnly)
        #expect(settings.showTypingMetrics == true)

        settings.toggleStyle()
        settings.theme = .nightRed
        settings.isAlwaysOnTop = false
        settings.dock(to: .bottomLeft)
        settings.dockHUD(to: .bottomRight)
        settings.clockScale = 1.45
        settings.showSeconds = false
        settings.showDate = true
        settings.showWeekday = true
        settings.enableKeyCastr = false
        settings.keyCastrMode = .allKeys
        settings.showTypingMetrics = false

        let reloaded = ClockSettings(defaults: defaults)
        #expect(reloaded.style == .analog)
        #expect(reloaded.theme == .nightRed)
        #expect(reloaded.isAlwaysOnTop == false)
        #expect(reloaded.dockedCorner == .bottomLeft)
        #expect(reloaded.hudCorner == .bottomRight)
        #expect(abs(reloaded.clockScale - 1.45) < 0.001)
        #expect(reloaded.showSeconds == false)
        #expect(reloaded.showDate == true)
        #expect(reloaded.showWeekday == true)
        #expect(reloaded.enableKeyCastr == false)
        #expect(reloaded.keyCastrMode == .allKeys)
        #expect(reloaded.showTypingMetrics == false)
    }
}
