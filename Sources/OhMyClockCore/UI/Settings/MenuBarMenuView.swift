import SwiftUI

/// Native macOS Menu Bar menu for controlling the floating clock, Focus Timer, World Clock,
/// Privacy Pause, Multi-Display routing, KeyCastr, and Typing Analytics.
public struct MenuBarMenuView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let focusTimer: FocusTimerEngine
    public let launchAtLogin: LaunchAtLoginService
    public let updateChecker: UpdateCheckerService
    public let availableDisplays: () -> [DisplayDescriptor]
    public let onToggleVisibility: () -> Void
    public let actions: ClockWindowActions

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        focusTimer: FocusTimerEngine,
        launchAtLogin: LaunchAtLoginService,
        updateChecker: UpdateCheckerService,
        availableDisplays: @escaping () -> [DisplayDescriptor],
        onToggleVisibility: @escaping () -> Void,
        actions: ClockWindowActions
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.focusTimer = focusTimer
        self.launchAtLogin = launchAtLogin
        self.updateChecker = updateChecker
        self.availableDisplays = availableDisplays
        self.onToggleVisibility = onToggleVisibility
        self.actions = actions
    }

    public var body: some View {
        Button(settings.isClockVisible ? L10n.t("action.hideClock") : L10n.t("action.showClock")) {
            onToggleVisibility()
        }

        Button(L10n.t("action.fullscreenStandBy")) {
            actions.onToggleFullscreenStandBy()
        }

        Menu(L10n.t("focus.title")) {
            Button(L10n.t("focus.quickPicker")) {
                actions.onToggleQuickFocusPicker()
            }
            Divider()
            if focusTimer.isActive {
                Text("\(focusTimer.formattedRemaining)")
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

        Toggle(L10n.t("action.privacyPauseShort"), isOn: Binding(
            get: { keyMonitor.isPrivacyPaused },
            set: { _ in actions.onTogglePrivacyPause() }
        ))

        Button(L10n.t("action.typingInsights")) {
            actions.onOpenTypingInsights()
        }
        .keyboardShortcut("i")

        Button(L10n.t("action.preferences")) {
            actions.onOpenSettings()
        }
        .keyboardShortcut(",")

        Divider()

        Picker(L10n.t("menu.displayStyle"), selection: Binding(
            get: { settings.style },
            set: { actions.onSelectStyle($0) }
        )) {
            ForEach(ClockStyle.allCases) { style in
                Text(style.displayName).tag(style)
            }
        }

        Menu(L10n.t("menu.dockCorner")) {
            ForEach(ScreenCorner.allCases) { corner in
                Button {
                    actions.onDockToCorner(corner)
                } label: {
                    if settings.dockedCorner == corner {
                        Label(corner.displayName, systemImage: "checkmark")
                    } else {
                        Text(corner.displayName)
                    }
                }
            }
        }

        let displays = availableDisplays()
        if displays.count > 1 {
            Menu(L10n.t("menu.displayTarget")) {
                Button {
                    actions.onSelectClockDisplay(nil)
                } label: {
                    if settings.preferredClockDisplayID == nil {
                        Label(L10n.t("display.followMain"), systemImage: "checkmark")
                    } else {
                        Text(L10n.t("display.followMain"))
                    }
                }
                Divider()
                ForEach(displays) { disp in
                    Button {
                        actions.onSelectClockDisplay(disp.id)
                    } label: {
                        if settings.preferredClockDisplayID == disp.id {
                            Label(disp.name, systemImage: "checkmark")
                        } else {
                            Text(disp.name)
                        }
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

        Menu(L10n.t("menu.hourlyChime")) {
            ForEach(HourlyChimeMode.allCases) { mode in
                Button {
                    actions.onSelectHourlyChime(mode)
                } label: {
                    if settings.hourlyChimeMode == mode {
                        Label(mode.displayName, systemImage: "checkmark")
                    } else {
                        Text(mode.displayName)
                    }
                }
            }
        }

        Menu(L10n.t("menubar.section")) {
            ForEach(MenuBarDisplayMode.allCases) { mode in
                Button {
                    actions.onSelectMenuBarDisplayMode(mode)
                } label: {
                    if settings.menuBarDisplayMode == mode {
                        Label(mode.displayName, systemImage: "checkmark")
                    } else {
                        Text(mode.displayName)
                    }
                }
            }
        }

        Menu(L10n.t("standBy.widgetLabel")) {
            ForEach(StandByWidgetMode.allCases) { mode in
                Button {
                    actions.onSelectStandByWidgetMode(mode)
                } label: {
                    if settings.standByWidgetMode == mode {
                        Label(mode.displayName, systemImage: "checkmark")
                    } else {
                        Text(mode.displayName)
                    }
                }
            }
        }

        Toggle(L10n.t("action.alwaysOnTop"), isOn: Binding(
            get: { settings.isAlwaysOnTop },
            set: { _ in actions.onToggleAlwaysOnTop() }
        ))

        Toggle(L10n.t("action.ghostMode"), isOn: Binding(
            get: { settings.enableGhostMode },
            set: { _ in actions.onToggleGhostMode() }
        ))

        Toggle(L10n.t("action.launchAtLogin"), isOn: Binding(
            get: { launchAtLogin.isEnabled },
            set: { _ in actions.onToggleLaunchAtLogin() }
        ))

        Divider()

        Menu(L10n.t("menu.displayInfo")) {
            Toggle(L10n.t("menu.showSeconds"), isOn: Binding(
                get: { settings.showSeconds },
                set: { _ in actions.onToggleSeconds() }
            ))

            Toggle(L10n.t("menu.showDate"), isOn: Binding(
                get: { settings.showDate },
                set: { _ in actions.onToggleDate() }
            ))

            Toggle(L10n.t("menu.showWeekday"), isOn: Binding(
                get: { settings.showWeekday },
                set: { _ in actions.onToggleWeekday() }
            ))

            Divider()

            Toggle(L10n.t("menu.use24HourDigital"), isOn: Binding(
                get: { settings.uses24HourFormat },
                set: { _ in actions.onToggle24Hour() }
            ))

            Toggle(L10n.t("menu.smoothSecondHandAnalog"), isOn: Binding(
                get: { settings.smoothSecondHand },
                set: { _ in actions.onToggleSmoothSecondHand() }
            ))
        }

        Menu(L10n.t("menu.keysAndTypingHUD")) {
            Menu(L10n.t("menu.keyboardLayout")) {
                ForEach(KeyboardLayoutPreset.allCases) { layout in
                    Button {
                        actions.onSelectKeyboardLayout(layout)
                    } label: {
                        if settings.keyboardLayout == layout {
                            Label(layout.displayName, systemImage: "checkmark")
                        } else {
                            Text(layout.displayName)
                        }
                    }
                }
            }

            Divider()

            Toggle(L10n.t("keycastr.toggle"), isOn: Binding(
                get: { settings.enableKeyCastr },
                set: { _ in actions.onToggleKeyCastr() }
            ))

            Picker(L10n.t("menu.keyRange"), selection: Binding(
                get: { settings.keyCastrMode },
                set: { actions.onSelectKeyCastrMode($0) }
            )) {
                ForEach(KeyCastrMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            Divider()

            Toggle(L10n.t("typing.metricsToggle"), isOn: Binding(
                get: { settings.showTypingMetrics },
                set: { _ in actions.onToggleTypingMetrics() }
            ))

            Toggle(L10n.t("typing.easterEggsToggle"), isOn: Binding(
                get: { settings.enableEasterEggs },
                set: { _ in actions.onToggleEasterEggs() }
            ))

            if settings.enableEasterEggs {
                Button(L10n.t("action.previewEasterEgg")) {
                    actions.onPreviewEasterEgg()
                }
            }

            Toggle(L10n.t("hud.attachToClock"), isOn: Binding(
                get: { settings.hudAttachedToClock },
                set: { _ in actions.onToggleHUDAttachToClock() }
            ))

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

            Menu(L10n.t("menu.hudCorner")) {
                ForEach(ScreenCorner.allCases) { corner in
                    Button {
                        actions.onDockHUDToCorner(corner)
                    } label: {
                        if !settings.hudAttachedToClock && settings.hudCorner == corner {
                            Label(corner.displayName, systemImage: "checkmark")
                        } else {
                            Text(corner.displayName)
                        }
                    }
                }
            }

            Text(L10n.tf("menu.todayAndLifetime", keyMonitor.metrics.todayKeystrokes, keyMonitor.metrics.lifetimeKeystrokes))
                .foregroundStyle(.secondary)

            Menu(L10n.t("clearData.menuTitle")) {
                Button(L10n.t("clearData.scope.last24h")) {
                    actions.onRequestClearData(.last24Hours)
                }
                Button(L10n.t("clearData.scope.all")) {
                    actions.onRequestClearData(.allData)
                }
            }

            Divider()

            Button(L10n.t("action.shareReportCard")) {
                actions.onCopyReportCard()
            }

            Button(L10n.t("action.exportJSON")) {
                actions.onExportJSON()
            }

            Button(L10n.t("action.exportCSV")) {
                actions.onExportCSV()
            }

            Button(L10n.t("action.importJSON")) {
                actions.onImportData()
            }

            Button(L10n.t("action.openDataFolder")) {
                actions.onOpenDataFolder()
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
            Button(L10n.t("action.adjustSizeFreely")) {
                actions.onOpenSettings()
            }
        }

        Picker(L10n.t("menu.standByTheme"), selection: Binding(
            get: { settings.theme },
            set: { actions.onSelectTheme($0) }
        )) {
            ForEach(ClockTheme.allCases) { theme in
                Text(theme.displayName).tag(theme)
            }
        }

        Picker(L10n.t("menu.clockFont"), selection: Binding(
            get: { settings.clockFontStyle },
            set: { actions.onSelectFontStyle($0) }
        )) {
            ForEach(ClockFontStyle.allCases) { fontStyle in
                Text(fontStyle.displayName).tag(fontStyle)
            }
        }

        Menu(L10n.t("audioGlow.menuTitle")) {
            Toggle(L10n.t("audioGlow.toggle"), isOn: Binding(
                get: { settings.enableAudioGlow },
                set: { _ in actions.onToggleAudioGlow() }
            ))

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

        Divider()

        if case .updateAvailable(let tag, _) = updateChecker.status {
            Button(L10n.tf("update.download", tag)) {
                actions.onOpenReleasePage()
            }
        } else {
            Button(updateChecker.status == .checking ? L10n.t("update.checking") : L10n.t("update.check")) {
                actions.onCheckForUpdates()
            }
        }

        Button(L10n.t("app.quit")) {
            actions.onQuit()
        }
        .keyboardShortcut("q")
    }
}
