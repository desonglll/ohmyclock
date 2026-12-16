import SwiftUI

/// Descriptor for a connected macOS display (`NSScreen`).
public struct DisplayDescriptor: Identifiable, Equatable, Sendable {
    public let id: UInt32
    public let name: String

    public init(id: UInt32, name: String) {
        self.id = id
        self.name = name
    }
}

/// Actions bridged from SwiftUI views to the AppKit floating window controller.
@MainActor
public struct ClockWindowActions {
    public let onToggleStyle: () -> Void
    public let onSelectStyle: (ClockStyle) -> Void
    public let onToggleAlwaysOnTop: () -> Void
    public let onDockToCorner: (ScreenCorner) -> Void
    public let onDockHUDToCorner: (ScreenCorner) -> Void
    public let onToggleHUDAttachToClock: () -> Void
    public let onSelectHUDClockAlignment: (HUDClockAlignment) -> Void
    public let onSelectSize: (ClockSize) -> Void
    public let onSelectScale: (Double) -> Void
    public let onSelectTheme: (ClockTheme) -> Void
    public let onSelectFontStyle: (ClockFontStyle) -> Void
    public let onToggle24Hour: () -> Void
    public let onToggleSeconds: () -> Void
    public let onToggleDate: () -> Void
    public let onToggleWeekday: () -> Void
    public let onToggleSmoothSecondHand: () -> Void
    public let onSelectOpacity: (Double) -> Void
    public let onToggleKeyCastr: () -> Void
    public let onSelectKeyCastrMode: (KeyCastrMode) -> Void
    public let onToggleTypingMetrics: () -> Void
    public let onToggleEasterEggs: () -> Void
    public let onPreviewEasterEgg: () -> Void
    public let onResetTypingMetrics: () -> Void
    public let onRequestClearData: (ClearTypingDataScope) -> Void
    public let onRequestAccessibility: () -> Void
    public let onExportJSON: () -> Void
    public let onExportCSV: () -> Void
    public let onImportData: () -> Void
    public let onOpenDataFolder: () -> Void
    public let onOpenTypingInsights: () -> Void
    public let onOpenCustomKeymapEditor: () -> Void
    public let onToggleFullscreenStandBy: () -> Void
    public let onToggleQuickFocusPicker: () -> Void
    public let onStartFocusTimer: (Int) -> Void
    public let onToggleFocusPause: () -> Void
    public let onExtendFocus5: () -> Void
    public let onStopFocusTimer: () -> Void
    public let onSelectNightModePolicy: (NightModePolicy) -> Void
    public let onToggleGhostMode: () -> Void
    public let onToggleLaunchAtLogin: () -> Void
    public let onSelectLanguage: (AppLanguage) -> Void
    public let onSelectKeyboardLayout: (KeyboardLayoutPreset) -> Void
    public let onSaveCustomKeymap: (CustomKeymapConfig) -> Void
    public let onSelectTimezone: (ClockTimezonePreset) -> Void
    public let onSelectSecondaryTimezone: (ClockTimezonePreset) -> Void
    public let onSelectHourlyChime: (HourlyChimeMode) -> Void
    public let onSelectMenuBarDisplayMode: (MenuBarDisplayMode) -> Void
    public let onSelectStandByWidgetMode: (StandByWidgetMode) -> Void
    public let onToggleStandByBurnInShift: () -> Void
    public let onSelectAutoStandByIdle: (AutoStandByIdleMinutes) -> Void
    public let onToggleAutoStandByACOnly: () -> Void
    public let onSelectErgonomicBreak: (ErgonomicBreakInterval) -> Void
    public let onSetCustomHotKey: (GlobalHotKeyAction, HotKeyBinding) -> Void
    public let onResetHotKeys: () -> Void
    public let onCopyURLSchemeExample: () -> Void
    public let onTogglePrivacyPause: () -> Void
    public let onSelectClockDisplay: (UInt32?) -> Void
    public let onSelectStandByDisplay: (UInt32?) -> Void
    public let onToggleAudioGlow: () -> Void
    public let onSelectAudioGlowIntensity: (AudioGlowIntensity) -> Void
    public let onPreviewAudioGlow: () -> Void
    public let onOpenAudioPermissionSettings: () -> Void
    public let onCheckForUpdates: () -> Void
    public let onOpenReleasePage: () -> Void
    public let onCopyReportCard: () -> Void
    public let onOpenSettings: () -> Void
    public let onHideClock: () -> Void
    public let onQuit: () -> Void

    public init(
        onToggleStyle: @escaping () -> Void,
        onSelectStyle: @escaping (ClockStyle) -> Void,
        onToggleAlwaysOnTop: @escaping () -> Void,
        onDockToCorner: @escaping (ScreenCorner) -> Void,
        onDockHUDToCorner: @escaping (ScreenCorner) -> Void,
        onToggleHUDAttachToClock: @escaping () -> Void,
        onSelectHUDClockAlignment: @escaping (HUDClockAlignment) -> Void,
        onSelectSize: @escaping (ClockSize) -> Void,
        onSelectScale: @escaping (Double) -> Void,
        onSelectTheme: @escaping (ClockTheme) -> Void,
        onSelectFontStyle: @escaping (ClockFontStyle) -> Void,
        onToggle24Hour: @escaping () -> Void,
        onToggleSeconds: @escaping () -> Void,
        onToggleDate: @escaping () -> Void,
        onToggleWeekday: @escaping () -> Void,
        onToggleSmoothSecondHand: @escaping () -> Void,
        onSelectOpacity: @escaping (Double) -> Void,
        onToggleKeyCastr: @escaping () -> Void,
        onSelectKeyCastrMode: @escaping (KeyCastrMode) -> Void,
        onToggleTypingMetrics: @escaping () -> Void,
        onToggleEasterEggs: @escaping () -> Void,
        onPreviewEasterEgg: @escaping () -> Void,
        onResetTypingMetrics: @escaping () -> Void,
        onRequestClearData: @escaping (ClearTypingDataScope) -> Void,
        onRequestAccessibility: @escaping () -> Void,
        onExportJSON: @escaping () -> Void,
        onExportCSV: @escaping () -> Void,
        onImportData: @escaping () -> Void,
        onOpenDataFolder: @escaping () -> Void,
        onOpenTypingInsights: @escaping () -> Void,
        onOpenCustomKeymapEditor: @escaping () -> Void,
        onToggleFullscreenStandBy: @escaping () -> Void,
        onToggleQuickFocusPicker: @escaping () -> Void,
        onStartFocusTimer: @escaping (Int) -> Void,
        onToggleFocusPause: @escaping () -> Void,
        onExtendFocus5: @escaping () -> Void,
        onStopFocusTimer: @escaping () -> Void,
        onSelectNightModePolicy: @escaping (NightModePolicy) -> Void,
        onToggleGhostMode: @escaping () -> Void,
        onToggleLaunchAtLogin: @escaping () -> Void,
        onSelectLanguage: @escaping (AppLanguage) -> Void,
        onSelectKeyboardLayout: @escaping (KeyboardLayoutPreset) -> Void,
        onSaveCustomKeymap: @escaping (CustomKeymapConfig) -> Void,
        onSelectTimezone: @escaping (ClockTimezonePreset) -> Void,
        onSelectSecondaryTimezone: @escaping (ClockTimezonePreset) -> Void,
        onSelectHourlyChime: @escaping (HourlyChimeMode) -> Void,
        onSelectMenuBarDisplayMode: @escaping (MenuBarDisplayMode) -> Void,
        onSelectStandByWidgetMode: @escaping (StandByWidgetMode) -> Void,
        onToggleStandByBurnInShift: @escaping () -> Void,
        onSelectAutoStandByIdle: @escaping (AutoStandByIdleMinutes) -> Void,
        onToggleAutoStandByACOnly: @escaping () -> Void,
        onSelectErgonomicBreak: @escaping (ErgonomicBreakInterval) -> Void,
        onSetCustomHotKey: @escaping (GlobalHotKeyAction, HotKeyBinding) -> Void,
        onResetHotKeys: @escaping () -> Void,
        onCopyURLSchemeExample: @escaping () -> Void,
        onTogglePrivacyPause: @escaping () -> Void,
        onSelectClockDisplay: @escaping (UInt32?) -> Void,
        onSelectStandByDisplay: @escaping (UInt32?) -> Void,
        onToggleAudioGlow: @escaping () -> Void,
        onSelectAudioGlowIntensity: @escaping (AudioGlowIntensity) -> Void,
        onPreviewAudioGlow: @escaping () -> Void,
        onOpenAudioPermissionSettings: @escaping () -> Void,
        onCheckForUpdates: @escaping () -> Void,
        onOpenReleasePage: @escaping () -> Void,
        onCopyReportCard: @escaping () -> Void,
        onOpenSettings: @escaping () -> Void,
        onHideClock: @escaping () -> Void,
        onQuit: @escaping () -> Void
    ) {
        self.onToggleStyle = onToggleStyle
        self.onSelectStyle = onSelectStyle
        self.onToggleAlwaysOnTop = onToggleAlwaysOnTop
        self.onDockToCorner = onDockToCorner
        self.onDockHUDToCorner = onDockHUDToCorner
        self.onToggleHUDAttachToClock = onToggleHUDAttachToClock
        self.onSelectHUDClockAlignment = onSelectHUDClockAlignment
        self.onSelectSize = onSelectSize
        self.onSelectScale = onSelectScale
        self.onSelectTheme = onSelectTheme
        self.onSelectFontStyle = onSelectFontStyle
        self.onToggle24Hour = onToggle24Hour
        self.onToggleSeconds = onToggleSeconds
        self.onToggleDate = onToggleDate
        self.onToggleWeekday = onToggleWeekday
        self.onToggleSmoothSecondHand = onToggleSmoothSecondHand
        self.onSelectOpacity = onSelectOpacity
        self.onToggleKeyCastr = onToggleKeyCastr
        self.onSelectKeyCastrMode = onSelectKeyCastrMode
        self.onToggleTypingMetrics = onToggleTypingMetrics
        self.onToggleEasterEggs = onToggleEasterEggs
        self.onPreviewEasterEgg = onPreviewEasterEgg
        self.onResetTypingMetrics = onResetTypingMetrics
        self.onRequestClearData = onRequestClearData
        self.onRequestAccessibility = onRequestAccessibility
        self.onExportJSON = onExportJSON
        self.onExportCSV = onExportCSV
        self.onImportData = onImportData
        self.onOpenDataFolder = onOpenDataFolder
        self.onOpenTypingInsights = onOpenTypingInsights
        self.onOpenCustomKeymapEditor = onOpenCustomKeymapEditor
        self.onToggleFullscreenStandBy = onToggleFullscreenStandBy
        self.onToggleQuickFocusPicker = onToggleQuickFocusPicker
        self.onStartFocusTimer = onStartFocusTimer
        self.onToggleFocusPause = onToggleFocusPause
        self.onExtendFocus5 = onExtendFocus5
        self.onStopFocusTimer = onStopFocusTimer
        self.onSelectNightModePolicy = onSelectNightModePolicy
        self.onToggleGhostMode = onToggleGhostMode
        self.onToggleLaunchAtLogin = onToggleLaunchAtLogin
        self.onSelectLanguage = onSelectLanguage
        self.onSelectKeyboardLayout = onSelectKeyboardLayout
        self.onSaveCustomKeymap = onSaveCustomKeymap
        self.onSelectTimezone = onSelectTimezone
        self.onSelectSecondaryTimezone = onSelectSecondaryTimezone
        self.onSelectHourlyChime = onSelectHourlyChime
        self.onSelectMenuBarDisplayMode = onSelectMenuBarDisplayMode
        self.onSelectStandByWidgetMode = onSelectStandByWidgetMode
        self.onToggleStandByBurnInShift = onToggleStandByBurnInShift
        self.onSelectAutoStandByIdle = onSelectAutoStandByIdle
        self.onToggleAutoStandByACOnly = onToggleAutoStandByACOnly
        self.onSelectErgonomicBreak = onSelectErgonomicBreak
        self.onSetCustomHotKey = onSetCustomHotKey
        self.onResetHotKeys = onResetHotKeys
        self.onCopyURLSchemeExample = onCopyURLSchemeExample
        self.onTogglePrivacyPause = onTogglePrivacyPause
        self.onSelectClockDisplay = onSelectClockDisplay
        self.onSelectStandByDisplay = onSelectStandByDisplay
        self.onToggleAudioGlow = onToggleAudioGlow
        self.onSelectAudioGlowIntensity = onSelectAudioGlowIntensity
        self.onPreviewAudioGlow = onPreviewAudioGlow
        self.onOpenAudioPermissionSettings = onOpenAudioPermissionSettings
        self.onCheckForUpdates = onCheckForUpdates
        self.onOpenReleasePage = onOpenReleasePage
        self.onCopyReportCard = onCopyReportCard
        self.onOpenSettings = onOpenSettings
        self.onHideClock = onHideClock
        self.onQuit = onQuit
    }
}

/// Root floating window surface that adapts between rectangular digital, mechanical flip, and circular analog shapes.
public struct ClockRootView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let focusTimer: FocusTimerEngine
    public let audioMonitor: SystemAudioMonitorService
    public let actions: ClockWindowActions

    @State private var isHovering = false

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        focusTimer: FocusTimerEngine,
        audioMonitor: SystemAudioMonitorService,
        actions: ClockWindowActions
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.focusTimer = focusTimer
        self.audioMonitor = audioMonitor
        self.actions = actions
    }

    public var body: some View {
        let isCircular = settings.style == .analog
        let cornerRadius = settings.currentDigitalCornerRadius
        let theme = settings.effectiveTheme()

        ZStack(alignment: .bottom) {
            // Unified OLED backdrop + isolated GPU Audio Reactive Ambient Luminance behind all 3 clock styles
            // (never reads `audioMonitor.metrics` here so ClockRootView & `.contextMenu` have ZERO 30fps invalidations)
            ZStack {
                theme.backgroundColor

                RadialGradient(
                    colors: [theme.ambientGlowColor, .clear],
                    center: .center,
                    startRadius: isCircular ? 2 : 4,
                    endRadius: isCircular ? 240 : 280
                )

                AudioAmbientAuraLayer(
                    settings: settings,
                    audioMonitor: audioMonitor,
                    isFullscreen: false
                )

                Group {
                    switch settings.style {
                    case .digital:
                        DigitalClockView(settings: settings, focusTimer: focusTimer, showBackground: false)
                    case .analog:
                        AnalogClockView(settings: settings, focusTimer: focusTimer, showBackground: false)
                    case .flip:
                        FlipClockView(settings: settings, focusTimer: focusTimer, showBackground: false)
                    }
                }
                .transition(.opacity)
            }

            // Hover-only minimal micro controls with direct 4-corner selector + Quick Focus Timer button
            HoverControlOverlay(
                settings: settings,
                isFocusing: focusTimer.isActive,
                onToggleStyle: actions.onToggleStyle,
                onToggleAlwaysOnTop: actions.onToggleAlwaysOnTop,
                onDockToCorner: actions.onDockToCorner,
                onToggleQuickFocus: actions.onToggleQuickFocusPicker,
                onOpenSettings: actions.onOpenSettings
            )
            .padding(.bottom, isCircular ? 12 : 6)
            .opacity(isHovering ? 1.0 : 0.0)
            .allowsHitTesting(isHovering)
            .animation(.easeInOut(duration: 0.18), value: isHovering)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipShape(clockClipShape(isCircular: isCircular, cornerRadius: cornerRadius))
        .overlay(
            AudioRimRefractionLayer(
                settings: settings,
                audioMonitor: audioMonitor,
                isCircular: isCircular,
                cornerRadius: cornerRadius
            )
        )
        .contentShape(clockClipShape(isCircular: isCircular, cornerRadius: cornerRadius))
        .opacity(settings.windowOpacity)
        .animation(.easeInOut(duration: 0.55), value: settings.isHourlyPulseActive)
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            contextMenuContent
        }
        .id(settings.appLanguage)
    }

    private func clockClipShape(isCircular: Bool, cornerRadius: CGFloat) -> AnyShape {
        if isCircular {
            return AnyShape(Circle())
        } else {
            return AnyShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }

    @ViewBuilder
    private var contextMenuContent: some View {
        Button {
            actions.onOpenSettings()
        } label: {
            Label(L10n.t("action.preferencesFull"), systemImage: "slider.horizontal.3")
        }

        Button {
            actions.onOpenTypingInsights()
        } label: {
            Label(L10n.t("action.typingInsights"), systemImage: "chart.bar.xaxis")
        }

        Button {
            actions.onToggleFullscreenStandBy()
        } label: {
            Label(L10n.t("action.fullscreenStandBy"), systemImage: "rectangle.inset.filled")
        }

        Menu(L10n.t("focus.title")) {
            Button(L10n.t("focus.quickPicker")) {
                actions.onToggleQuickFocusPicker()
            }
            Divider()
            if focusTimer.isActive {
                Button(focusTimer.phase == .paused ? L10n.t("focus.resume") : L10n.t("focus.pause")) {
                    actions.onToggleFocusPause()
                }
                Button(L10n.t("focus.extend5")) {
                    actions.onExtendFocus5()
                }
                Button(L10n.t("focus.stop")) {
                    actions.onStopFocusTimer()
                }
                Divider()
            }
            Button(L10n.t("focus.startBreak5")) {
                actions.onStartFocusTimer(5)
            }
            Button(L10n.t("focus.start25")) {
                actions.onStartFocusTimer(25)
            }
            Button(L10n.t("focus.start50")) {
                actions.onStartFocusTimer(50)
            }
        }

        Menu(L10n.t("menu.displayStyle")) {
            ForEach(ClockStyle.allCases) { style in
                Button {
                    actions.onSelectStyle(style)
                } label: {
                    if settings.style == style {
                        Label(style.displayName, systemImage: "checkmark")
                    } else {
                        Label(style.displayName, systemImage: style.symbolName)
                    }
                }
            }
        }

        Divider()

        Menu(L10n.t("menu.dockCorner")) {
            ForEach(ScreenCorner.allCases) { corner in
                Button {
                    actions.onDockToCorner(corner)
                } label: {
                    if settings.dockedCorner == corner {
                        Label(corner.displayName, systemImage: "checkmark")
                    } else {
                        Label(corner.displayName, systemImage: corner.symbolName)
                    }
                }
            }
        }

        Menu(L10n.t("menu.timezone")) {
            ForEach(ClockTimezonePreset.allCases) { preset in
                Button {
                    actions.onSelectTimezone(preset)
                } label: {
                    if settings.timezonePreset == preset {
                        Label(preset.displayName, systemImage: "checkmark")
                    } else {
                        Text(preset.displayName)
                    }
                }
            }
        }

        Toggle(isOn: Binding(
            get: { settings.isAlwaysOnTop },
            set: { _ in actions.onToggleAlwaysOnTop() }
        )) {
            Label(L10n.t("action.alwaysOnTop"), systemImage: "pin")
        }

        Toggle(isOn: Binding(
            get: { settings.enableGhostMode },
            set: { _ in actions.onToggleGhostMode() }
        )) {
            Label(L10n.t("action.ghostMode"), systemImage: "eye.slash")
        }

        Toggle(isOn: Binding(
            get: { keyMonitor.isPrivacyPaused },
            set: { _ in actions.onTogglePrivacyPause() }
        )) {
            Label(L10n.t("action.privacyPauseShort"), systemImage: "hand.raised.slash")
        }

        Divider()

        Menu(L10n.t("menu.displayInfo")) {
            Toggle(isOn: Binding(
                get: { settings.showSeconds },
                set: { _ in actions.onToggleSeconds() }
            )) {
                Text(L10n.t("menu.showSeconds"))
            }

            Toggle(isOn: Binding(
                get: { settings.showDate },
                set: { _ in actions.onToggleDate() }
            )) {
                Text(L10n.t("menu.showDate"))
            }

            Toggle(isOn: Binding(
                get: { settings.showWeekday },
                set: { _ in actions.onToggleWeekday() }
            )) {
                Text(L10n.t("menu.showWeekday"))
            }

            Divider()

            if settings.style != .analog {
                Toggle(isOn: Binding(
                    get: { settings.uses24HourFormat },
                    set: { _ in actions.onToggle24Hour() }
                )) {
                    Text(L10n.t("menu.use24Hour"))
                }
            } else if settings.showSeconds {
                Toggle(isOn: Binding(
                    get: { settings.smoothSecondHand },
                    set: { _ in actions.onToggleSmoothSecondHand() }
                )) {
                    Text(L10n.t("menu.smoothSecondHand"))
                }
            }
        }

        Menu(L10n.t("menu.keysAndTyping")) {
            Toggle(isOn: Binding(
                get: { settings.enableKeyCastr },
                set: { _ in actions.onToggleKeyCastr() }
            )) {
                Text(L10n.t("keycastr.toggle"))
            }

            if settings.enableKeyCastr {
                ForEach(KeyCastrMode.allCases) { mode in
                    Button {
                        actions.onSelectKeyCastrMode(mode)
                    } label: {
                        let label = L10n.tf("menu.keyModePrefix", mode.displayName)
                        if settings.keyCastrMode == mode {
                            Label(label, systemImage: "checkmark")
                        } else {
                            Text(label)
                        }
                    }
                }
            }

            Divider()

            Toggle(isOn: Binding(
                get: { settings.showTypingMetrics },
                set: { _ in actions.onToggleTypingMetrics() }
            )) {
                Text(L10n.t("typing.metricsToggle"))
            }

            Toggle(isOn: Binding(
                get: { settings.hudAttachedToClock },
                set: { _ in actions.onToggleHUDAttachToClock() }
            )) {
                Text(L10n.t("hud.attachToClock"))
            }

            Menu(L10n.t("hud.alignMenu")) {
                ForEach(HUDClockAlignment.allCases) { align in
                    Button {
                        actions.onSelectHUDClockAlignment(align)
                    } label: {
                        if settings.hudAttachedToClock && settings.hudClockAlignment == align {
                            Label(align.displayName, systemImage: "checkmark")
                        } else {
                            Label(align.displayName, systemImage: align.symbolName)
                        }
                    }
                }
            }

            Menu(L10n.t("clearData.menuTitle")) {
                Button(L10n.t("clearData.scope.last24h")) {
                    actions.onRequestClearData(.last24Hours)
                }
                Button(L10n.t("clearData.scope.all")) {
                    actions.onRequestClearData(.allData)
                }
            }

            if !keyMonitor.isGlobalCaptureReady {
                Divider()
                Button(L10n.t("action.grantPermission")) {
                    actions.onRequestAccessibility()
                }
            }
        }

        Menu(L10n.tf("menu.windowSize", settings.scalePercentageText)) {
            ForEach([
                (L10n.t("size.compact"), 0.80),
                (L10n.t("size.standard"), 1.00),
                (L10n.t("size.large"), 1.25),
                (L10n.t("size.extraLarge"), 1.55)
            ], id: \.1) { title, value in
                Button {
                    actions.onSelectScale(value)
                } label: {
                    if abs(settings.clockScale - value) < 0.025 {
                        Label(title, systemImage: "checkmark")
                    } else {
                        Text(title)
                    }
                }
            }
            Divider()
            Button(L10n.t("action.customSizeSlider")) {
                actions.onOpenSettings()
            }
        }

        Menu(L10n.t("menu.standByTheme")) {
            ForEach(ClockTheme.allCases) { theme in
                Button {
                    actions.onSelectTheme(theme)
                } label: {
                    if settings.theme == theme {
                        Label(theme.displayName, systemImage: "checkmark")
                    } else {
                        Text(theme.displayName)
                    }
                }
            }
        }

        Menu(L10n.t("menu.clockFont")) {
            ForEach(ClockFontStyle.allCases) { fontStyle in
                Button {
                    actions.onSelectFontStyle(fontStyle)
                } label: {
                    if settings.clockFontStyle == fontStyle {
                        Label(fontStyle.displayName, systemImage: "checkmark")
                    } else {
                        Text(fontStyle.displayName)
                    }
                }
            }
        }

        Menu(L10n.t("audioGlow.menuTitle")) {
            Toggle(isOn: Binding(
                get: { settings.enableAudioGlow },
                set: { _ in actions.onToggleAudioGlow() }
            )) {
                Text(L10n.t("audioGlow.toggle"))
            }

            Divider()

            ForEach(AudioGlowIntensity.allCases) { preset in
                Button {
                    actions.onSelectAudioGlowIntensity(preset)
                } label: {
                    if settings.audioGlowIntensity == preset {
                        Label(preset.displayName, systemImage: "checkmark")
                    } else {
                        Text(preset.displayName)
                    }
                }
            }

            Divider()

            Button(L10n.t("audioGlow.preview")) {
                actions.onPreviewAudioGlow()
            }
        }

        Menu(L10n.t("menu.opacity")) {
            ForEach([1.0, 0.88, 0.72], id: \.self) { level in
                Button {
                    actions.onSelectOpacity(level)
                } label: {
                    let label = "\(Int(level * 100))%"
                    if abs(settings.windowOpacity - level) < 0.02 {
                        Label(label, systemImage: "checkmark")
                    } else {
                        Text(label)
                    }
                }
            }
        }

        Divider()

        Button(L10n.t("action.hideClockTemporarily")) {
            actions.onHideClock()
        }

        Button(L10n.t("app.quit")) {
            actions.onQuit()
        }
    }
}
