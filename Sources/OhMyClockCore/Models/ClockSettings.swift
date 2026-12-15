import CoreGraphics
import Foundation
import Observation

/// Central persisted preferences for the focused clock window and the independent KeyCastr / typing HUD window.
@MainActor
@Observable
public final class ClockSettings {
    private enum Keys {
        static let style = "ohmyclock.style"
        static let size = "ohmyclock.size"
        static let clockScale = "ohmyclock.clockScale"
        static let theme = "ohmyclock.theme"
        static let isAlwaysOnTop = "ohmyclock.isAlwaysOnTop"
        static let dockedCorner = "ohmyclock.dockedCorner"
        static let uses24HourFormat = "ohmyclock.uses24HourFormat"
        static let showSeconds = "ohmyclock.showSeconds"
        static let showDate = "ohmyclock.showDate"
        static let showWeekday = "ohmyclock.showWeekday"
        static let smoothSecondHand = "ohmyclock.smoothSecondHand"
        static let windowOpacity = "ohmyclock.windowOpacity"
        static let customOriginX = "ohmyclock.customOriginX"
        static let customOriginY = "ohmyclock.customOriginY"
        static let hasCustomOrigin = "ohmyclock.hasCustomOrigin"
        static let isClockVisible = "ohmyclock.isClockVisible"
        static let enableKeyCastr = "ohmyclock.enableKeyCastr"
        static let keyCastrMode = "ohmyclock.keyCastrMode"
        static let showTypingMetrics = "ohmyclock.showTypingMetrics"
        static let hudCorner = "ohmyclock.hudCorner"
        static let hudCustomOriginX = "ohmyclock.hudCustomOriginX"
        static let hudCustomOriginY = "ohmyclock.hudCustomOriginY"
        static let hudHasCustomOrigin = "ohmyclock.hudHasCustomOrigin"
    }

    private let defaults: UserDefaults

    public var style: ClockStyle {
        didSet { defaults.set(style.rawValue, forKey: Keys.style) }
    }

    /// Continuous size multiplier in `[ClockSize.minScale, ClockSize.maxScale]`.
    public var clockScale: Double {
        didSet {
            let clamped = ClockSize.clampScale(clockScale)
            if clamped != clockScale {
                clockScale = clamped
                return
            }
            defaults.set(clockScale, forKey: Keys.clockScale)
            if let preset = ClockSize.matchingPreset(for: clockScale) {
                defaults.set(preset.rawValue, forKey: Keys.size)
            }
        }
    }

    /// Convenience preset projection over `clockScale`.
    public var size: ClockSize {
        get { ClockSize.matchingPreset(for: clockScale) ?? .standard }
        set {
            clockScale = newValue.scaleValue
            defaults.set(newValue.rawValue, forKey: Keys.size)
        }
    }

    public var theme: ClockTheme {
        didSet { defaults.set(theme.rawValue, forKey: Keys.theme) }
    }

    public var isAlwaysOnTop: Bool {
        didSet { defaults.set(isAlwaysOnTop, forKey: Keys.isAlwaysOnTop) }
    }

    public var dockedCorner: ScreenCorner? {
        didSet {
            if let corner = dockedCorner {
                defaults.set(corner.rawValue, forKey: Keys.dockedCorner)
                defaults.set(false, forKey: Keys.hasCustomOrigin)
            } else {
                defaults.removeObject(forKey: Keys.dockedCorner)
            }
        }
    }

    public var customOrigin: CGPoint? {
        didSet {
            if let point = customOrigin {
                defaults.set(Double(point.x), forKey: Keys.customOriginX)
                defaults.set(Double(point.y), forKey: Keys.customOriginY)
                defaults.set(true, forKey: Keys.hasCustomOrigin)
            } else {
                defaults.set(false, forKey: Keys.hasCustomOrigin)
            }
        }
    }

    public var uses24HourFormat: Bool {
        didSet { defaults.set(uses24HourFormat, forKey: Keys.uses24HourFormat) }
    }

    /// Controls seconds precision: `HH:MM:SS` in digital mode and second hand visibility in analog mode.
    public var showSeconds: Bool {
        didSet { defaults.set(showSeconds, forKey: Keys.showSeconds) }
    }

    /// Displays the calendar date (e.g. `12月15日` / `12/15`).
    public var showDate: Bool {
        didSet { defaults.set(showDate, forKey: Keys.showDate) }
    }

    /// Displays the weekday label (e.g. `周二`).
    public var showWeekday: Bool {
        didSet { defaults.set(showWeekday, forKey: Keys.showWeekday) }
    }

    public var smoothSecondHand: Bool {
        didSet { defaults.set(smoothSecondHand, forKey: Keys.smoothSecondHand) }
    }

    public var windowOpacity: Double {
        didSet { defaults.set(windowOpacity, forKey: Keys.windowOpacity) }
    }

    public var isClockVisible: Bool {
        didSet { defaults.set(isClockVisible, forKey: Keys.isClockVisible) }
    }

    /// Native macOS KeyCastr-style ephemeral keystroke overlay in its own floating window.
    public var enableKeyCastr: Bool {
        didSet { defaults.set(enableKeyCastr, forKey: Keys.enableKeyCastr) }
    }

    /// Controls whether KeyCastr displays shortcuts only or all keystrokes.
    public var keyCastrMode: KeyCastrMode {
        didSet { defaults.set(keyCastrMode.rawValue, forKey: Keys.keyCastrMode) }
    }

    /// Shows typing speed (KPM / WPM) inside the independent floating overlay window (never inside the clock).
    public var showTypingMetrics: Bool {
        didSet { defaults.set(showTypingMetrics, forKey: Keys.showTypingMetrics) }
    }

    /// Independent screen corner for the standalone KeyCastr / typing metrics floating window.
    public var hudCorner: ScreenCorner? {
        didSet {
            if let corner = hudCorner {
                defaults.set(corner.rawValue, forKey: Keys.hudCorner)
                defaults.set(false, forKey: Keys.hudHasCustomOrigin)
            } else {
                defaults.removeObject(forKey: Keys.hudCorner)
            }
        }
    }

    /// Independent custom screen origin when the user drags the floating HUD freely.
    public var hudCustomOrigin: CGPoint? {
        didSet {
            if let point = hudCustomOrigin {
                defaults.set(Double(point.x), forKey: Keys.hudCustomOriginX)
                defaults.set(Double(point.y), forKey: Keys.hudCustomOriginY)
                defaults.set(true, forKey: Keys.hudHasCustomOrigin)
            } else {
                defaults.set(false, forKey: Keys.hudHasCustomOrigin)
            }
        }
    }

    public var hasMetadataLine: Bool {
        showDate || showWeekday
    }

    /// Pure clock window size (never expanded by keyboard/typing overlays).
    public var currentWindowSize: CGSize {
        style.windowSize(
            scale: clockScale,
            showSeconds: style == .digital && showSeconds,
            hasMetadataLine: style == .digital && hasMetadataLine
        )
    }

    /// Compact size for the independent KeyCastr / typing metrics floating window.
    public var currentHUDWindowSize: CGSize {
        switch (enableKeyCastr, showTypingMetrics) {
        case (true, true):
            return CGSize(width: 248, height: 84)
        case (false, true):
            return CGSize(width: 192, height: 42)
        case (true, false):
            return CGSize(width: 228, height: 44)
        case (false, false):
            return CGSize(width: 192, height: 42)
        }
    }

    public var currentDigitalCornerRadius: CGFloat {
        ClockStyle.digitalCornerRadius(scale: clockScale)
    }

    public var scalePercentageText: String {
        "\(Int(round(clockScale * 100)))%"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        if let rawStyle = defaults.string(forKey: Keys.style),
           let parsed = ClockStyle(rawValue: rawStyle) {
            self.style = parsed
        } else {
            self.style = .digital
        }

        if defaults.object(forKey: Keys.clockScale) != nil {
            self.clockScale = ClockSize.clampScale(defaults.double(forKey: Keys.clockScale))
        } else if let rawSize = defaults.string(forKey: Keys.size),
                  let parsed = ClockSize(rawValue: rawSize) {
            self.clockScale = parsed.scaleValue
        } else {
            self.clockScale = ClockSize.standard.scaleValue
        }

        if let rawTheme = defaults.string(forKey: Keys.theme),
           let parsed = ClockTheme(rawValue: rawTheme) {
            self.theme = parsed
        } else {
            self.theme = .standByClassic
        }

        if defaults.object(forKey: Keys.isAlwaysOnTop) != nil {
            self.isAlwaysOnTop = defaults.bool(forKey: Keys.isAlwaysOnTop)
        } else {
            self.isAlwaysOnTop = true
        }

        if defaults.bool(forKey: Keys.hasCustomOrigin) {
            self.dockedCorner = nil
            self.customOrigin = CGPoint(
                x: defaults.double(forKey: Keys.customOriginX),
                y: defaults.double(forKey: Keys.customOriginY)
            )
        } else if let rawCorner = defaults.string(forKey: Keys.dockedCorner),
                  let parsed = ScreenCorner(rawValue: rawCorner) {
            self.dockedCorner = parsed
            self.customOrigin = nil
        } else {
            self.dockedCorner = .topRight
            self.customOrigin = nil
        }

        if defaults.object(forKey: Keys.uses24HourFormat) != nil {
            self.uses24HourFormat = defaults.bool(forKey: Keys.uses24HourFormat)
        } else {
            self.uses24HourFormat = true
        }

        if defaults.object(forKey: Keys.showSeconds) != nil {
            self.showSeconds = defaults.bool(forKey: Keys.showSeconds)
        } else {
            self.showSeconds = true
        }

        if defaults.object(forKey: Keys.showDate) != nil {
            self.showDate = defaults.bool(forKey: Keys.showDate)
        } else {
            self.showDate = false
        }

        if defaults.object(forKey: Keys.showWeekday) != nil {
            self.showWeekday = defaults.bool(forKey: Keys.showWeekday)
        } else {
            self.showWeekday = false
        }

        if defaults.object(forKey: Keys.smoothSecondHand) != nil {
            self.smoothSecondHand = defaults.bool(forKey: Keys.smoothSecondHand)
        } else {
            self.smoothSecondHand = false
        }

        if defaults.object(forKey: Keys.windowOpacity) != nil {
            let stored = defaults.double(forKey: Keys.windowOpacity)
            self.windowOpacity = min(max(stored, 0.5), 1.0)
        } else {
            self.windowOpacity = 1.0
        }

        if defaults.object(forKey: Keys.isClockVisible) != nil {
            self.isClockVisible = defaults.bool(forKey: Keys.isClockVisible)
        } else {
            self.isClockVisible = true
        }

        if defaults.object(forKey: Keys.enableKeyCastr) != nil {
            self.enableKeyCastr = defaults.bool(forKey: Keys.enableKeyCastr)
        } else {
            self.enableKeyCastr = true
        }

        if let rawMode = defaults.string(forKey: Keys.keyCastrMode),
           let parsed = KeyCastrMode(rawValue: rawMode) {
            self.keyCastrMode = parsed
        } else {
            self.keyCastrMode = .shortcutsOnly
        }

        if defaults.object(forKey: Keys.showTypingMetrics) != nil {
            self.showTypingMetrics = defaults.bool(forKey: Keys.showTypingMetrics)
        } else {
            self.showTypingMetrics = true
        }

        if defaults.bool(forKey: Keys.hudHasCustomOrigin) {
            self.hudCorner = nil
            self.hudCustomOrigin = CGPoint(
                x: defaults.double(forKey: Keys.hudCustomOriginX),
                y: defaults.double(forKey: Keys.hudCustomOriginY)
            )
        } else if let rawHUDCorner = defaults.string(forKey: Keys.hudCorner),
                  let parsed = ScreenCorner(rawValue: rawHUDCorner) {
            self.hudCorner = parsed
            self.hudCustomOrigin = nil
        } else {
            // Default to bottom-left so it sits completely separate from the top-right clock.
            self.hudCorner = .bottomLeft
            self.hudCustomOrigin = nil
        }
    }

    public func toggleStyle() {
        style = style.toggled
    }

    public func dock(to corner: ScreenCorner) {
        dockedCorner = corner
        customOrigin = nil
    }

    public func dockHUD(to corner: ScreenCorner) {
        hudCorner = corner
        hudCustomOrigin = nil
    }
}
