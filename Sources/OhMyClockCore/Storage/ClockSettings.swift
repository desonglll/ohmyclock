import CoreGraphics
import Foundation
import Observation

/// Central persisted preferences stored in `~/Library/Application Support/ohmyclock/settings.json`
/// so debug builds, Xcode runs, and installed `/Applications/ohmyclock.app` share one unified source of truth.
@MainActor
@Observable
public final class ClockSettings {
    private enum LegacyKeys {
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

    public let storagePaths: AppStoragePaths
    private var isSuppressingPersist = false

    public var style: ClockStyle {
        didSet { persist() }
    }

    /// Continuous size multiplier in `[ClockSize.minScale, ClockSize.maxScale]`.
    public var clockScale: Double {
        didSet {
            let clamped = ClockSize.clampScale(clockScale)
            if clamped != clockScale {
                clockScale = clamped
                return
            }
            persist()
        }
    }

    /// Convenience preset projection over `clockScale`.
    public var size: ClockSize {
        get { ClockSize.matchingPreset(for: clockScale) ?? .standard }
        set { clockScale = newValue.scaleValue }
    }

    public var theme: ClockTheme {
        didSet { persist() }
    }

    public var isAlwaysOnTop: Bool {
        didSet { persist() }
    }

    public var dockedCorner: ScreenCorner? {
        didSet { persist() }
    }

    public var customOrigin: CGPoint? {
        didSet { persist() }
    }

    public var uses24HourFormat: Bool {
        didSet { persist() }
    }

    /// Controls seconds precision: `HH:MM:SS` in digital mode and second hand visibility in analog mode.
    public var showSeconds: Bool {
        didSet { persist() }
    }

    /// Displays the calendar date (e.g. `12月15日` / `12/15`).
    public var showDate: Bool {
        didSet { persist() }
    }

    /// Displays the weekday label (e.g. `周二`).
    public var showWeekday: Bool {
        didSet { persist() }
    }

    public var smoothSecondHand: Bool {
        didSet { persist() }
    }

    public var windowOpacity: Double {
        didSet { persist() }
    }

    public var isClockVisible: Bool {
        didSet { persist() }
    }

    /// Native macOS KeyCastr-style ephemeral keystroke overlay in its own floating window.
    public var enableKeyCastr: Bool {
        didSet { persist() }
    }

    /// Controls whether KeyCastr displays shortcuts only or all keystrokes.
    public var keyCastrMode: KeyCastrMode {
        didSet { persist() }
    }

    /// Shows typing speed (KPM / WPM) inside the independent floating overlay window (never inside the clock).
    public var showTypingMetrics: Bool {
        didSet { persist() }
    }

    /// Independent screen corner for the standalone KeyCastr / typing metrics floating window.
    public var hudCorner: ScreenCorner? {
        didSet { persist() }
    }

    /// Independent custom screen origin when the user drags the floating HUD freely.
    public var hudCustomOrigin: CGPoint? {
        didSet { persist() }
    }

    /// Tracks whether the user has already completed or dismissed the guided Accessibility onboarding.
    public var hasCompletedPermissionOnboarding: Bool {
        didSet { persist() }
    }

    /// Enables subtle, restrained typing speed, milestone, and iconic clock moment Easter Eggs.
    public var enableEasterEggs: Bool {
        didSet { persist() }
    }

    /// Interface language override (defaults to following macOS system language).
    public var appLanguage: AppLanguage {
        didSet {
            L10n.setLanguage(appLanguage)
            persist()
        }
    }

    /// Auto Night Red policy (off / follow macOS dark mode / 22:00-07:00 schedule).
    public var nightModePolicy: NightModePolicy {
        didSet { persist() }
    }

    /// Ghost proximity dodge & click-through when cursor nears the corner clock (hold ⌥ to interact).
    public var enableGhostMode: Bool {
        didSet { persist() }
    }

    /// Physical keyboard layout used to project keystroke analytics (e.g. QWERTY, Colemak-DH, Dvorak, Workman, Custom).
    public var keyboardLayout: KeyboardLayoutPreset {
        didSet { persist() }
    }

    /// User's custom keymap overrides applied when `keyboardLayout == .custom`.
    public var customKeymap: CustomKeymapConfig {
        didSet { persist() }
    }

    /// Active World Clock timezone preset (defaults to `.system` local time).
    public var timezonePreset: ClockTimezonePreset {
        didSet { persist() }
    }

    /// Secondary timezone used in Menu Bar live readout & Fullscreen StandBy Dual-Widget mode.
    public var secondaryTimezonePreset: ClockTimezonePreset {
        didSet { persist() }
    }

    /// Top-of-hour subtle reminder mode (off / visual rim pulse / subtle Tink sound).
    public var hourlyChimeMode: HourlyChimeMode {
        didSet { persist() }
    }

    /// Preferred display CGDirectDisplayID for the floating clock (`nil` = active / main display).
    public var preferredClockDisplayID: UInt32? {
        didSet { persist() }
    }

    /// Preferred display CGDirectDisplayID for Fullscreen StandBy (`nil` = follow clock display).
    public var preferredStandByDisplayID: UInt32? {
        didSet { persist() }
    }

    /// Optional compact live status text rendered next to the Menu Bar icon.
    public var menuBarDisplayMode: MenuBarDisplayMode {
        didSet { persist() }
    }

    /// Companion widget layout inside Fullscreen StandBy mode.
    public var standByWidgetMode: StandByWidgetMode {
        didSet { persist() }
    }

    /// Subtle OLED burn-in prevention pixel shift inside Fullscreen StandBy mode.
    public var enableStandByBurnInShift: Bool {
        didSet { persist() }
    }

    /// Idle threshold for automatically entering Fullscreen StandBy (`0` = off).
    public var autoStandByIdleMinutes: AutoStandByIdleMinutes {
        didSet { persist() }
    }

    /// Only trigger Auto-StandBy when Mac is connected to AC power.
    public var autoStandByRequiresACPower: Bool {
        didSet { persist() }
    }

    /// Activity-driven continuous typing wrist-break reminder interval.
    public var ergonomicBreakInterval: ErgonomicBreakInterval {
        didSet { persist() }
    }

    /// Custom global hotkey overrides keyed by `GlobalHotKeyAction.persistenceKey`.
    public var customHotKeys: [String: HotKeyBinding] {
        didSet { persist() }
    }

    /// Enables Apple-grade system audio reactive ambient luminance tailored to the active StandBy theme.
    public var enableAudioGlow: Bool {
        didSet { persist() }
    }

    /// Luminance & motion intensity preset for Audio Reactive Ambient Glow.
    public var audioGlowIntensity: AudioGlowIntensity {
        didSet { persist() }
    }

    /// Selected native typography style applied across Digital, Flip, Analog, and Fullscreen StandBy clocks.
    public var clockFontStyle: ClockFontStyle {
        didSet { persist() }
    }

    /// Magnetically attaches the KeyCastr / Typing Speed HUD to follow the floating clock window (default: true).
    public var hudAttachedToClock: Bool {
        didSet { persist() }
    }

    /// Horizontal alignment of the HUD when magnetically attached to the clock (`leading`, `center`, or `trailing`).
    public var hudClockAlignment: HUDClockAlignment {
        didSet { persist() }
    }

    /// Runtime-only visual pulse state triggered on top-of-hour chime (not persisted).
    public var isHourlyPulseActive: Bool = false

    public func effectiveTheme(at date: Date = Date()) -> ClockTheme {
        NightModeResolver.effectiveTheme(
            baseTheme: theme,
            policy: nightModePolicy,
            date: date,
            isSystemDark: NightModeResolver.currentSystemIsDark()
        )
    }

    public var hasMetadataLine: Bool {
        showDate || showWeekday
    }

    /// Pure clock window size (never expanded by keyboard/typing overlays).
    public var currentWindowSize: CGSize {
        let isRect = (style == .digital || style == .flip)
        return style.windowSize(
            scale: clockScale,
            showSeconds: isRect && showSeconds,
            hasMetadataLine: isRect && hasMetadataLine
        )
    }

    /// Compact size for the independent KeyCastr / typing metrics / Easter Egg floating window.
    public var currentHUDWindowSize: CGSize {
        let width: CGFloat = 276
        if enableEasterEggs {
            return CGSize(width: width, height: 144)
        }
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

    public init(
        storagePaths: AppStoragePaths = .standard,
        legacyDefaults: UserDefaults? = .standard
    ) {
        self.storagePaths = storagePaths

        let initialSnapshot: ClockSettingsSnapshot
        let needsInitialPersist: Bool

        if let loaded = Self.loadSnapshot(from: storagePaths.settingsFileURL) {
            initialSnapshot = loaded
            needsInitialPersist = false
        } else if let legacyDefaults, let migrated = Self.migrateFromLegacyDefaults(legacyDefaults) {
            initialSnapshot = migrated
            needsInitialPersist = true
        } else {
            initialSnapshot = ClockSettingsSnapshot()
            needsInitialPersist = true
        }

        self.style = initialSnapshot.style
        self.clockScale = ClockSize.clampScale(initialSnapshot.clockScale)
        self.theme = initialSnapshot.theme
        self.isAlwaysOnTop = initialSnapshot.isAlwaysOnTop
        self.dockedCorner = initialSnapshot.dockedCorner
        if let x = initialSnapshot.customOriginX, let y = initialSnapshot.customOriginY, initialSnapshot.dockedCorner == nil {
            self.customOrigin = CGPoint(x: x, y: y)
        } else {
            self.customOrigin = nil
        }
        self.uses24HourFormat = initialSnapshot.uses24HourFormat
        self.showSeconds = initialSnapshot.showSeconds
        self.showDate = initialSnapshot.showDate
        self.showWeekday = initialSnapshot.showWeekday
        self.smoothSecondHand = initialSnapshot.smoothSecondHand
        self.windowOpacity = min(max(initialSnapshot.windowOpacity, 0.5), 1.0)
        self.isClockVisible = initialSnapshot.isClockVisible
        self.enableKeyCastr = initialSnapshot.enableKeyCastr
        self.keyCastrMode = initialSnapshot.keyCastrMode
        self.showTypingMetrics = initialSnapshot.showTypingMetrics
        self.hudCorner = initialSnapshot.hudCorner
        if let x = initialSnapshot.hudCustomOriginX, let y = initialSnapshot.hudCustomOriginY, initialSnapshot.hudCorner == nil {
            self.hudCustomOrigin = CGPoint(x: x, y: y)
        } else {
            self.hudCustomOrigin = nil
        }
        self.hasCompletedPermissionOnboarding = initialSnapshot.hasCompletedPermissionOnboarding
        self.enableEasterEggs = initialSnapshot.enableEasterEggs
        self.appLanguage = initialSnapshot.appLanguage
        self.nightModePolicy = initialSnapshot.nightModePolicy
        self.enableGhostMode = initialSnapshot.enableGhostMode
        self.keyboardLayout = initialSnapshot.keyboardLayout
        self.customKeymap = initialSnapshot.customKeymap
        self.timezonePreset = initialSnapshot.timezonePreset
        self.secondaryTimezonePreset = initialSnapshot.secondaryTimezonePreset
        self.hourlyChimeMode = initialSnapshot.hourlyChimeMode
        self.preferredClockDisplayID = initialSnapshot.preferredClockDisplayID
        self.preferredStandByDisplayID = initialSnapshot.preferredStandByDisplayID
        self.menuBarDisplayMode = initialSnapshot.menuBarDisplayMode
        self.standByWidgetMode = initialSnapshot.standByWidgetMode
        self.enableStandByBurnInShift = initialSnapshot.enableStandByBurnInShift
        self.autoStandByIdleMinutes = initialSnapshot.autoStandByIdleMinutes
        self.autoStandByRequiresACPower = initialSnapshot.autoStandByRequiresACPower
        self.ergonomicBreakInterval = initialSnapshot.ergonomicBreakInterval
        self.customHotKeys = initialSnapshot.customHotKeys
        self.enableAudioGlow = initialSnapshot.enableAudioGlow
        self.audioGlowIntensity = initialSnapshot.audioGlowIntensity
        self.clockFontStyle = initialSnapshot.clockFontStyle
        self.hudAttachedToClock = initialSnapshot.hudAttachedToClock
        self.hudClockAlignment = initialSnapshot.hudClockAlignment
        L10n.setLanguage(initialSnapshot.appLanguage)

        if needsInitialPersist {
            persist()
        }
    }

    public func makeSnapshot() -> ClockSettingsSnapshot {
        ClockSettingsSnapshot(
            style: style,
            clockScale: clockScale,
            theme: theme,
            isAlwaysOnTop: isAlwaysOnTop,
            dockedCorner: dockedCorner,
            customOriginX: customOrigin.map { Double($0.x) },
            customOriginY: customOrigin.map { Double($0.y) },
            uses24HourFormat: uses24HourFormat,
            showSeconds: showSeconds,
            showDate: showDate,
            showWeekday: showWeekday,
            smoothSecondHand: smoothSecondHand,
            windowOpacity: windowOpacity,
            isClockVisible: isClockVisible,
            enableKeyCastr: enableKeyCastr,
            keyCastrMode: keyCastrMode,
            showTypingMetrics: showTypingMetrics,
            hudCorner: hudCorner,
            hudCustomOriginX: hudCustomOrigin.map { Double($0.x) },
            hudCustomOriginY: hudCustomOrigin.map { Double($0.y) },
            hasCompletedPermissionOnboarding: hasCompletedPermissionOnboarding,
            enableEasterEggs: enableEasterEggs,
            appLanguage: appLanguage,
            nightModePolicy: nightModePolicy,
            enableGhostMode: enableGhostMode,
            keyboardLayout: keyboardLayout,
            customKeymap: customKeymap,
            timezonePreset: timezonePreset,
            secondaryTimezonePreset: secondaryTimezonePreset,
            hourlyChimeMode: hourlyChimeMode,
            preferredClockDisplayID: preferredClockDisplayID,
            preferredStandByDisplayID: preferredStandByDisplayID,
            menuBarDisplayMode: menuBarDisplayMode,
            standByWidgetMode: standByWidgetMode,
            enableStandByBurnInShift: enableStandByBurnInShift,
            autoStandByIdleMinutes: autoStandByIdleMinutes,
            autoStandByRequiresACPower: autoStandByRequiresACPower,
            ergonomicBreakInterval: ergonomicBreakInterval,
            customHotKeys: customHotKeys,
            enableAudioGlow: enableAudioGlow,
            audioGlowIntensity: audioGlowIntensity,
            clockFontStyle: clockFontStyle,
            hudAttachedToClock: hudAttachedToClock,
            hudClockAlignment: hudClockAlignment
        )
    }

    public func applySnapshot(_ snapshot: ClockSettingsSnapshot) {
        isSuppressingPersist = true
        style = snapshot.style
        clockScale = ClockSize.clampScale(snapshot.clockScale)
        theme = snapshot.theme
        isAlwaysOnTop = snapshot.isAlwaysOnTop
        dockedCorner = snapshot.dockedCorner
        if let x = snapshot.customOriginX, let y = snapshot.customOriginY, snapshot.dockedCorner == nil {
            customOrigin = CGPoint(x: x, y: y)
        } else {
            customOrigin = nil
        }
        uses24HourFormat = snapshot.uses24HourFormat
        showSeconds = snapshot.showSeconds
        showDate = snapshot.showDate
        showWeekday = snapshot.showWeekday
        smoothSecondHand = snapshot.smoothSecondHand
        windowOpacity = min(max(snapshot.windowOpacity, 0.5), 1.0)
        isClockVisible = snapshot.isClockVisible
        enableKeyCastr = snapshot.enableKeyCastr
        keyCastrMode = snapshot.keyCastrMode
        showTypingMetrics = snapshot.showTypingMetrics
        hudCorner = snapshot.hudCorner
        if let x = snapshot.hudCustomOriginX, let y = snapshot.hudCustomOriginY, snapshot.hudCorner == nil {
            hudCustomOrigin = CGPoint(x: x, y: y)
        } else {
            hudCustomOrigin = nil
        }
        hasCompletedPermissionOnboarding = snapshot.hasCompletedPermissionOnboarding
        enableEasterEggs = snapshot.enableEasterEggs
        appLanguage = snapshot.appLanguage
        nightModePolicy = snapshot.nightModePolicy
        enableGhostMode = snapshot.enableGhostMode
        keyboardLayout = snapshot.keyboardLayout
        customKeymap = snapshot.customKeymap
        timezonePreset = snapshot.timezonePreset
        secondaryTimezonePreset = snapshot.secondaryTimezonePreset
        hourlyChimeMode = snapshot.hourlyChimeMode
        preferredClockDisplayID = snapshot.preferredClockDisplayID
        preferredStandByDisplayID = snapshot.preferredStandByDisplayID
        menuBarDisplayMode = snapshot.menuBarDisplayMode
        standByWidgetMode = snapshot.standByWidgetMode
        enableStandByBurnInShift = snapshot.enableStandByBurnInShift
        autoStandByIdleMinutes = snapshot.autoStandByIdleMinutes
        autoStandByRequiresACPower = snapshot.autoStandByRequiresACPower
        ergonomicBreakInterval = snapshot.ergonomicBreakInterval
        customHotKeys = snapshot.customHotKeys
        enableAudioGlow = snapshot.enableAudioGlow
        audioGlowIntensity = snapshot.audioGlowIntensity
        clockFontStyle = snapshot.clockFontStyle
        hudAttachedToClock = snapshot.hudAttachedToClock
        hudClockAlignment = snapshot.hudClockAlignment
        L10n.setLanguage(snapshot.appLanguage)
        isSuppressingPersist = false
        persist()
    }

    public func toggleStyle() {
        style = style.toggled
    }

    public func dock(to corner: ScreenCorner) {
        isSuppressingPersist = true
        dockedCorner = corner
        customOrigin = nil
        isSuppressingPersist = false
        persist()
    }

    public func dockHUD(to corner: ScreenCorner) {
        isSuppressingPersist = true
        hudAttachedToClock = false
        hudCorner = corner
        hudCustomOrigin = nil
        isSuppressingPersist = false
        persist()
    }

    public func attachHUDToClock(alignment: HUDClockAlignment? = nil) {
        isSuppressingPersist = true
        hudAttachedToClock = true
        if let alignment {
            hudClockAlignment = alignment
        }
        isSuppressingPersist = false
        persist()
    }

    public func persist() {
        guard !isSuppressingPersist else { return }
        do {
            try storagePaths.ensureDirectoryExists()
            let data = try OhMyClockJSONCodec.makeEncoder().encode(makeSnapshot())
            try data.write(to: storagePaths.settingsFileURL, options: .atomic)
        } catch {
            // Best-effort settings save.
        }
    }

    private static func loadSnapshot(from url: URL) -> ClockSettingsSnapshot? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? OhMyClockJSONCodec.makeDecoder().decode(ClockSettingsSnapshot.self, from: data)
    }

    private static func migrateFromLegacyDefaults(_ defaults: UserDefaults) -> ClockSettingsSnapshot? {
        let sentinelKeys = [
            LegacyKeys.style,
            LegacyKeys.clockScale,
            LegacyKeys.theme,
            LegacyKeys.dockedCorner,
            LegacyKeys.showDate,
            LegacyKeys.showWeekday
        ]
        guard sentinelKeys.contains(where: { defaults.object(forKey: $0) != nil }) else {
            return nil
        }

        var snapshot = ClockSettingsSnapshot()
        if let raw = defaults.string(forKey: LegacyKeys.style), let parsed = ClockStyle(rawValue: raw) {
            snapshot.style = parsed
        }
        if defaults.object(forKey: LegacyKeys.clockScale) != nil {
            snapshot.clockScale = ClockSize.clampScale(defaults.double(forKey: LegacyKeys.clockScale))
        } else if let raw = defaults.string(forKey: LegacyKeys.size), let parsed = ClockSize(rawValue: raw) {
            snapshot.clockScale = parsed.scaleValue
        }
        if let raw = defaults.string(forKey: LegacyKeys.theme), let parsed = ClockTheme(rawValue: raw) {
            snapshot.theme = parsed
        }
        if defaults.object(forKey: LegacyKeys.isAlwaysOnTop) != nil {
            snapshot.isAlwaysOnTop = defaults.bool(forKey: LegacyKeys.isAlwaysOnTop)
        }
        if defaults.bool(forKey: LegacyKeys.hasCustomOrigin) {
            snapshot.dockedCorner = nil
            snapshot.customOriginX = defaults.double(forKey: LegacyKeys.customOriginX)
            snapshot.customOriginY = defaults.double(forKey: LegacyKeys.customOriginY)
        } else if let raw = defaults.string(forKey: LegacyKeys.dockedCorner), let parsed = ScreenCorner(rawValue: raw) {
            snapshot.dockedCorner = parsed
        }
        if defaults.object(forKey: LegacyKeys.uses24HourFormat) != nil {
            snapshot.uses24HourFormat = defaults.bool(forKey: LegacyKeys.uses24HourFormat)
        }
        if defaults.object(forKey: LegacyKeys.showSeconds) != nil {
            snapshot.showSeconds = defaults.bool(forKey: LegacyKeys.showSeconds)
        }
        if defaults.object(forKey: LegacyKeys.showDate) != nil {
            snapshot.showDate = defaults.bool(forKey: LegacyKeys.showDate)
        }
        if defaults.object(forKey: LegacyKeys.showWeekday) != nil {
            snapshot.showWeekday = defaults.bool(forKey: LegacyKeys.showWeekday)
        }
        if defaults.object(forKey: LegacyKeys.smoothSecondHand) != nil {
            snapshot.smoothSecondHand = defaults.bool(forKey: LegacyKeys.smoothSecondHand)
        }
        if defaults.object(forKey: LegacyKeys.windowOpacity) != nil {
            snapshot.windowOpacity = min(max(defaults.double(forKey: LegacyKeys.windowOpacity), 0.5), 1.0)
        }
        if defaults.object(forKey: LegacyKeys.isClockVisible) != nil {
            snapshot.isClockVisible = defaults.bool(forKey: LegacyKeys.isClockVisible)
        }
        if defaults.object(forKey: LegacyKeys.enableKeyCastr) != nil {
            snapshot.enableKeyCastr = defaults.bool(forKey: LegacyKeys.enableKeyCastr)
        }
        if let raw = defaults.string(forKey: LegacyKeys.keyCastrMode), let parsed = KeyCastrMode(rawValue: raw) {
            snapshot.keyCastrMode = parsed
        }
        if defaults.object(forKey: LegacyKeys.showTypingMetrics) != nil {
            snapshot.showTypingMetrics = defaults.bool(forKey: LegacyKeys.showTypingMetrics)
        }
        if defaults.bool(forKey: LegacyKeys.hudHasCustomOrigin) {
            snapshot.hudCorner = nil
            snapshot.hudCustomOriginX = defaults.double(forKey: LegacyKeys.hudCustomOriginX)
            snapshot.hudCustomOriginY = defaults.double(forKey: LegacyKeys.hudCustomOriginY)
        } else if let raw = defaults.string(forKey: LegacyKeys.hudCorner), let parsed = ScreenCorner(rawValue: raw) {
            snapshot.hudCorner = parsed
        }
        return snapshot
    }
}
