import SwiftUI

/// Dedicated native macOS Settings panel for sizing, display info, timezone, chime, keyboard layout,
/// multi-display routing, KeyCastr, typing analytics, and native GitHub updates.
public struct ClockSettingsView: View {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let focusTimer: FocusTimerEngine
    public let audioMonitor: SystemAudioMonitorService
    public let launchAtLogin: LaunchAtLoginService
    public let updateChecker: UpdateCheckerService
    public let availableDisplays: () -> [DisplayDescriptor]
    public let actions: ClockWindowActions

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService,
        focusTimer: FocusTimerEngine,
        audioMonitor: SystemAudioMonitorService,
        launchAtLogin: LaunchAtLoginService,
        updateChecker: UpdateCheckerService,
        availableDisplays: @escaping () -> [DisplayDescriptor],
        actions: ClockWindowActions
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.focusTimer = focusTimer
        self.audioMonitor = audioMonitor
        self.launchAtLogin = launchAtLogin
        self.updateChecker = updateChecker
        self.availableDisplays = availableDisplays
        self.actions = actions
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                styleSection
                appearanceSection
                focusAndStandBySection
                sizeSection
                displayInfoSection
                keyCastrAndTypingSection
                dataStorageSection
                cornerAndDisplaySection
                hotKeysAndAutomationSection
            }
            .padding(18)
        }
        .frame(width: 404, height: 710)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear {
            keyMonitor.refreshPermissionStatus()
        }
        .id(settings.appLanguage)
    }

    // MARK: - Sections

    private var styleSection: some View {
        sectionCard(title: L10n.t("settings.section.style")) {
            Picker(L10n.t("settings.section.style"), selection: Binding(
                get: { settings.style },
                set: { actions.onSelectStyle($0) }
            )) {
                ForEach(ClockStyle.allCases) { style in
                    Label(style.displayName, systemImage: style.symbolName).tag(style)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
    }

    private var focusAndStandBySection: some View {
        let metrics = keyMonitor.metrics
        return sectionCard(title: L10n.t("settings.section.focusStandBy")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    if focusTimer.isActive {
                        Text(focusTimer.formattedRemaining)
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.orange)
                        Spacer()
                        Button(focusTimer.phase == .paused ? L10n.t("focus.resume") : L10n.t("focus.pause")) {
                            actions.onToggleFocusPause()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        Button(L10n.t("focus.extend5")) {
                            actions.onExtendFocus5()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        Button(L10n.t("focus.stop")) {
                            actions.onStopFocusTimer()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    } else {
                        Button(L10n.t("focus.quickPicker")) {
                            actions.onToggleQuickFocusPicker()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)

                        Button(L10n.t("focus.start25")) {
                            actions.onStartFocusTimer(25)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(L10n.t("focus.startBreak5")) {
                            actions.onStartFocusTimer(5)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Spacer()
                    }
                }

                if metrics.todayFocusSessions > 0 {
                    Text(L10n.tf("focus.todaySummary", metrics.todayFocusSessions, metrics.todayFocusMinutes))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Divider()

                HStack {
                    Button {
                        actions.onToggleFullscreenStandBy()
                    } label: {
                        Label(L10n.t("action.fullscreenStandBy"), systemImage: "rectangle.inset.filled")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()
                }

                HStack {
                    Text(L10n.t("standBy.widgetLabel"))
                        .font(.system(size: 12))
                    Spacer()
                    Picker(L10n.t("standBy.widgetLabel"), selection: Binding(
                        get: { settings.standByWidgetMode },
                        set: { actions.onSelectStandByWidgetMode($0) }
                    )) {
                        ForEach(StandByWidgetMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 195)
                }

                Toggle(L10n.t("standBy.burnInShift"), isOn: Binding(
                    get: { settings.enableStandByBurnInShift },
                    set: { _ in actions.onToggleStandByBurnInShift() }
                ))
                .font(.system(size: 12))

                HStack {
                    Text(L10n.t("autoStandBy.label"))
                        .font(.system(size: 12))
                    Spacer()
                    Picker(L10n.t("autoStandBy.label"), selection: Binding(
                        get: { settings.autoStandByIdleMinutes },
                        set: { actions.onSelectAutoStandByIdle($0) }
                    )) {
                        ForEach(AutoStandByIdleMinutes.allCases) { idle in
                            Text(idle.displayName).tag(idle)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 165)
                }

                if settings.autoStandByIdleMinutes != .off {
                    Toggle(L10n.t("autoStandBy.acOnly"), isOn: Binding(
                        get: { settings.autoStandByRequiresACPower },
                        set: { _ in actions.onToggleAutoStandByACOnly() }
                    ))
                    .font(.system(size: 12))
                }
            }
        }
    }

    private var sizeSection: some View {
        let currentSize = settings.currentWindowSize
        return sectionCard(title: L10n.t("settings.section.size")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.tf("settings.scaleLabel", settings.scalePercentageText))
                        .font(.system(size: 12.5, weight: .medium))
                    Spacer()
                    Text("\(Int(currentSize.width)) × \(Int(currentSize.height)) pt")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                Slider(
                    value: Binding(
                        get: { settings.clockScale },
                        set: { actions.onSelectScale($0) }
                    ),
                    in: ClockSize.minScale...ClockSize.maxScale,
                    step: 0.05
                )

                HStack(spacing: 6) {
                    ForEach([
                        (L10n.t("size.compact"), 0.80),
                        (L10n.t("size.standard"), 1.00),
                        (L10n.t("size.large"), 1.25),
                        (L10n.t("size.extraLarge"), 1.55)
                    ], id: \.1) { title, value in
                        let isSelected = abs(settings.clockScale - value) < 0.025
                        Button(title) {
                            actions.onSelectScale(value)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .tint(isSelected ? settings.theme.accentColor : nil)
                    }
                }
            }
        }
    }

    private var displayInfoSection: some View {
        sectionCard(title: L10n.t("settings.section.displayInfo")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.t("settings.timePrecision"))
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker(L10n.t("settings.timePrecision"), selection: Binding(
                        get: { settings.showSeconds },
                        set: { newValue in
                            if newValue != settings.showSeconds {
                                actions.onToggleSeconds()
                            }
                        }
                    )) {
                        Text(L10n.t("settings.precision.minute")).tag(false)
                        Text(L10n.t("settings.precision.second")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 170)
                }

                Divider()

                Toggle(L10n.t("settings.showDateExample"), isOn: Binding(
                    get: { settings.showDate },
                    set: { _ in actions.onToggleDate() }
                ))

                Toggle(L10n.t("settings.showWeekdayExample"), isOn: Binding(
                    get: { settings.showWeekday },
                    set: { _ in actions.onToggleWeekday() }
                ))

                if settings.style != .analog {
                    Toggle(L10n.t("menu.use24Hour"), isOn: Binding(
                        get: { settings.uses24HourFormat },
                        set: { _ in actions.onToggle24Hour() }
                    ))
                } else if settings.showSeconds {
                    Toggle(L10n.t("menu.smoothSecondHand"), isOn: Binding(
                        get: { settings.smoothSecondHand },
                        set: { _ in actions.onToggleSmoothSecondHand() }
                    ))
                }

                Divider()

                HStack {
                    Text(L10n.t("menu.timezone"))
                    Spacer()
                    Picker(L10n.t("menu.timezone"), selection: Binding(
                        get: { settings.timezonePreset },
                        set: { actions.onSelectTimezone($0) }
                    )) {
                        ForEach(ClockTimezonePreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                HStack {
                    Text(L10n.t("menubar.secondaryTimezone"))
                    Spacer()
                    Picker(L10n.t("menubar.secondaryTimezone"), selection: Binding(
                        get: { settings.secondaryTimezonePreset },
                        set: { actions.onSelectSecondaryTimezone($0) }
                    )) {
                        ForEach(ClockTimezonePreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                HStack {
                    Text(L10n.t("menubar.section"))
                    Spacer()
                    Picker(L10n.t("menubar.section"), selection: Binding(
                        get: { settings.menuBarDisplayMode },
                        set: { actions.onSelectMenuBarDisplayMode($0) }
                    )) {
                        ForEach(MenuBarDisplayMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }

                HStack {
                    Text(L10n.t("menu.hourlyChime"))
                    Spacer()
                    Picker(L10n.t("menu.hourlyChime"), selection: Binding(
                        get: { settings.hourlyChimeMode },
                        set: { actions.onSelectHourlyChime($0) }
                    )) {
                        ForEach(HourlyChimeMode.allCases) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 185)
                }
            }
            .font(.system(size: 12.5))
        }
    }

    private var keyCastrAndTypingSection: some View {
        let metrics = keyMonitor.metrics
        return sectionCard(title: L10n.t("settings.section.hud")) {
            VStack(alignment: .leading, spacing: 10) {
                if keyMonitor.isPrivacyPaused {
                    HStack(spacing: 8) {
                        Image(systemName: "eye.slash.fill")
                            .foregroundStyle(.orange)
                        Text(L10n.t("typing.privacyPausedBanner"))
                            .font(.system(size: 11.5, weight: .medium))
                        Spacer()
                    }
                    .padding(9)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.orange.opacity(0.12))
                    )
                } else if !keyMonitor.isGlobalCaptureReady {
                    HStack(spacing: 8) {
                        Image(systemName: "lock.shield")
                            .foregroundStyle(.orange)
                        Text(L10n.t("settings.permissionMissing"))
                            .font(.system(size: 12, weight: .medium))
                        Spacer()
                        Button(L10n.t("action.openGuide")) {
                            actions.onRequestAccessibility()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color.orange.opacity(0.10))
                    )
                } else {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text(L10n.t("settings.permissionReady"))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle(L10n.t("action.privacyPause"), isOn: Binding(
                    get: { keyMonitor.isPrivacyPaused },
                    set: { _ in actions.onTogglePrivacyPause() }
                ))

                Divider()

                // Physical / hardware keyboard layout selector (QWERTY / Colemak-DH / Matrix / Dvorak / Workman / Custom)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(L10n.t("menu.keyboardLayout"))
                        Spacer()
                        Picker(L10n.t("menu.keyboardLayout"), selection: Binding(
                            get: { settings.keyboardLayout },
                            set: { actions.onSelectKeyboardLayout($0) }
                        )) {
                            ForEach(KeyboardLayoutPreset.allCases) { layout in
                                Text(layout.displayName).tag(layout)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 195)
                    }
                    HStack {
                        Text(L10n.t("layout.hint"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(L10n.t("keymap.editButton")) {
                            actions.onOpenCustomKeymapEditor()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }

                HStack {
                    Text(L10n.t("breakGuard.label"))
                    Spacer()
                    Picker(L10n.t("breakGuard.label"), selection: Binding(
                        get: { settings.ergonomicBreakInterval },
                        set: { actions.onSelectErgonomicBreak($0) }
                    )) {
                        ForEach(ErgonomicBreakInterval.allCases) { interval in
                            Text(interval.displayName).tag(interval)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 195)
                }

                Divider()

                Toggle(L10n.t("keycastr.toggleDetail"), isOn: Binding(
                    get: { settings.enableKeyCastr },
                    set: { _ in actions.onToggleKeyCastr() }
                ))

                if settings.enableKeyCastr {
                    HStack {
                        Text(L10n.t("menu.keyRange"))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Picker(L10n.t("menu.keyRange"), selection: Binding(
                            get: { settings.keyCastrMode },
                            set: { actions.onSelectKeyCastrMode($0) }
                        )) {
                            ForEach(KeyCastrMode.allCases) { mode in
                                Text(mode.displayName).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 175)
                    }
                }

                Divider()

                Toggle(L10n.t("typing.metricsToggleDetail"), isOn: Binding(
                    get: { settings.showTypingMetrics },
                    set: { _ in actions.onToggleTypingMetrics() }
                ))

                if settings.showTypingMetrics {
                    HStack(spacing: 0) {
                        metricBadge(title: L10n.t("settings.metric.liveKPM"), value: "\(metrics.currentKPM)")
                        metricBadge(title: L10n.t("settings.metric.wpm"), value: "\(metrics.currentWPM)")
                        metricBadge(title: L10n.t("settings.metric.todayPeak"), value: "\(metrics.peakKPM)")
                        metricBadge(title: L10n.t("settings.metric.todayKeys"), value: "\(metrics.todayKeystrokes)")
                    }
                    .padding(.vertical, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )

                    HStack {
                        if let topApp = metrics.todayTopApp {
                            Text(L10n.tf("settings.topAppToday", topApp))
                                .font(.system(size: 10.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        Button(L10n.t("action.resetTodayStats")) {
                            actions.onResetTypingMetrics()
                        }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                    }
                }

                Divider()

                HStack {
                    Toggle(L10n.t("typing.easterEggsDetail"), isOn: Binding(
                        get: { settings.enableEasterEggs },
                        set: { _ in actions.onToggleEasterEggs() }
                    ))
                    Spacer()
                    if settings.enableEasterEggs {
                        Button(L10n.t("action.preview")) {
                            actions.onPreviewEasterEgg()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                }

                if settings.enableKeyCastr || settings.showTypingMetrics {
                    Divider()

                    Toggle(L10n.t("hud.attachToClock"), isOn: Binding(
                        get: { settings.hudAttachedToClock },
                        set: { _ in actions.onToggleHUDAttachToClock() }
                    ))

                    if settings.hudAttachedToClock {
                        HStack(spacing: 8) {
                            Text(L10n.t("hud.alignLabel"))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Picker(L10n.t("hud.alignLabel"), selection: Binding(
                                get: { settings.hudClockAlignment },
                                set: { actions.onSelectHUDClockAlignment($0) }
                            )) {
                                ForEach(HUDClockAlignment.allCases) { align in
                                    Text(align.displayName).tag(align)
                                }
                            }
                            .pickerStyle(.segmented)
                            .labelsHidden()
                            .frame(width: 186)
                        }
                    } else {
                        HStack(spacing: 6) {
                            Text(L10n.t("menu.hudCorner"))
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                            Spacer()
                            ForEach(ScreenCorner.allCases) { corner in
                                let isSelected = settings.hudCorner == corner
                                Button(corner.shortDisplayName) {
                                    actions.onDockHUDToCorner(corner)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.mini)
                                .tint(isSelected ? settings.theme.accentColor : nil)
                            }
                        }
                    }
                }
            }
            .font(.system(size: 12.5))
        }
    }

    private func metricBadge(title: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 13.5, weight: .bold, design: .rounded))
                .monospacedDigit()
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var dataStorageSection: some View {
        let metrics = keyMonitor.metrics
        return sectionCard(title: L10n.t("settings.section.data")) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 0) {
                    metricBadge(title: L10n.t("settings.metric.lifetimeKeys"), value: "\(metrics.lifetimeKeystrokes)")
                    metricBadge(title: L10n.t("settings.metric.activeDays"), value: "\(metrics.lifetimeActiveDays)")
                    metricBadge(
                        title: L10n.t("settings.metric.longestStreak"),
                        value: L10n.tf("settings.metric.daysValue", metrics.longestStreakDays)
                    )
                }
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                )

                Text(L10n.t("settings.dataDescription"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)

                Button {
                    actions.onOpenTypingInsights()
                } label: {
                    Label(L10n.t("settings.openInsightsCTA"), systemImage: "chart.bar.xaxis")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 3)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                HStack(spacing: 6) {
                    Button(L10n.t("settings.exportJSONShort")) {
                        actions.onExportJSON()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(L10n.t("settings.exportCSVShort")) {
                        actions.onExportCSV()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(L10n.t("settings.importShort")) {
                        actions.onImportData()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Spacer()
                }

                Divider()

                // Two-step verified destructive data clearing
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("clearData.menuTitle"))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Button(role: .destructive) {
                            actions.onRequestClearData(.last24Hours)
                        } label: {
                            Text(L10n.t("clearData.scope.last24h"))
                                .font(.system(size: 11.5))
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                        Button(role: .destructive) {
                            actions.onRequestClearData(.allData)
                        } label: {
                            Text(L10n.t("clearData.scope.all"))
                                .font(.system(size: 11.5))
                        }
                        .buttonStyle(.bordered)
                        .tint(.red)
                        .controlSize(.small)

                        Spacer()
                    }
                }

                Divider()

                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("settings.storagePathTitle"))
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                        Text(settings.storagePaths.displayPath)
                            .font(.system(size: 10.5, design: .monospaced))
                            .foregroundStyle(.primary.opacity(0.85))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    Spacer()
                    Button(L10n.t("action.openFolder")) {
                        actions.onOpenDataFolder()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
    }

    private var cornerAndDisplaySection: some View {
        let displays = availableDisplays()
        return sectionCard(title: L10n.t("settings.section.corner")) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.black.opacity(0.28))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.secondary.opacity(0.32), lineWidth: 1)
                        )

                    VStack {
                        HStack {
                            cornerSelectButton(.topLeft)
                            Spacer()
                            cornerSelectButton(.topRight)
                        }
                        Spacer()
                        Text(
                            settings.dockedCorner.map { L10n.tf("settings.dockedAt", $0.displayName) }
                                ?? L10n.t("settings.freePosition")
                        )
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        Spacer()
                        HStack {
                            cornerSelectButton(.bottomLeft)
                            Spacer()
                            cornerSelectButton(.bottomRight)
                        }
                    }
                    .padding(10)
                }
                .frame(height: 112)

                if !displays.isEmpty {
                    Divider()

                    HStack {
                        Text(L10n.t("display.clockScreen"))
                            .font(.system(size: 12))
                        Spacer()
                        Picker(L10n.t("display.clockScreen"), selection: Binding<UInt32?>(
                            get: { settings.preferredClockDisplayID },
                            set: { actions.onSelectClockDisplay($0) }
                        )) {
                            Text(L10n.t("display.followMain")).tag(Optional<UInt32>.none)
                            ForEach(displays) { disp in
                                Text(disp.name).tag(Optional<UInt32>.some(disp.id))
                            }
                        }
                        .labelsHidden()
                        .frame(width: 195)
                    }

                    HStack {
                        Text(L10n.t("display.standByScreen"))
                            .font(.system(size: 12))
                        Spacer()
                        Picker(L10n.t("display.standByScreen"), selection: Binding<UInt32?>(
                            get: { settings.preferredStandByDisplayID },
                            set: { actions.onSelectStandByDisplay($0) }
                        )) {
                            Text(L10n.t("display.followClock")).tag(Optional<UInt32>.none)
                            ForEach(displays) { disp in
                                Text(disp.name).tag(Optional<UInt32>.some(disp.id))
                            }
                        }
                        .labelsHidden()
                        .frame(width: 195)
                    }
                }
            }
        }
    }

    private func cornerSelectButton(_ corner: ScreenCorner) -> some View {
        let isSelected = settings.dockedCorner == corner
        return Button {
            actions.onDockToCorner(corner)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: corner.symbolName)
                    .font(.system(size: 10, weight: .bold))
                Text(corner.displayName)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .foregroundStyle(isSelected ? Color.black : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isSelected ? settings.theme.accentColor : Color.secondary.opacity(0.18))
            )
        }
        .buttonStyle(.plain)
    }

    private var hotKeysAndAutomationSection: some View {
        sectionCard(title: L10n.t("hotkey.section")) {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(GlobalHotKeyAction.allCases) { action in
                    HotKeyRecorderRow(
                        action: action,
                        currentBinding: action.resolvedBinding(overrides: settings.customHotKeys)
                    ) { newBinding in
                        actions.onSetCustomHotKey(action, newBinding)
                    }
                }

                HStack {
                    Text(L10n.t("hotkey.hint"))
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.t("hotkey.resetDefaults")) {
                        actions.onResetHotKeys()
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11))
                    .disabled(settings.customHotKeys.isEmpty)
                }

                Divider()

                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.t("urlScheme.title"))
                            .font(.system(size: 11.5, weight: .medium))
                        Text(L10n.t("urlScheme.example"))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    Spacer()
                    Button(L10n.t("urlScheme.copyExample")) {
                        actions.onCopyURLSchemeExample()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
            }
        }
    }

    private var appearanceSection: some View {
        sectionCard(title: L10n.t("settings.section.appearance")) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    ForEach(ClockTheme.allCases) { theme in
                        let isSelected = settings.theme == theme
                        Button {
                            actions.onSelectTheme(theme)
                        } label: {
                            VStack(spacing: 5) {
                                ZStack {
                                    Circle()
                                        .fill(theme.backgroundColor)
                                        .frame(width: 28, height: 28)
                                        .overlay(
                                            Circle()
                                                .strokeBorder(
                                                    isSelected ? theme.accentColor : Color.secondary.opacity(0.35),
                                                    lineWidth: isSelected ? 2.2 : 1
                                                )
                                        )
                                    Circle()
                                        .fill(theme.primaryInk)
                                        .frame(width: 10, height: 10)
                                }
                                Text(theme.displayName)
                                    .font(.system(size: 10.5, weight: isSelected ? .semibold : .regular))
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    }
                }

                Divider()

                clockFontPickerBlock

                Divider()

                audioGlowControlBlock

                Divider()

                HStack {
                    Text(L10n.t("action.autoNightMode"))
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker(L10n.t("action.autoNightMode"), selection: Binding(
                        get: { settings.nightModePolicy },
                        set: { actions.onSelectNightModePolicy($0) }
                    )) {
                        ForEach(NightModePolicy.allCases) { policy in
                            Text(policy.displayName).tag(policy)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 224)
                }

                Toggle(L10n.t("action.alwaysOnTop"), isOn: Binding(
                    get: { settings.isAlwaysOnTop },
                    set: { _ in actions.onToggleAlwaysOnTop() }
                ))
                .font(.system(size: 12.5))

                Toggle(L10n.t("action.ghostMode"), isOn: Binding(
                    get: { settings.enableGhostMode },
                    set: { _ in actions.onToggleGhostMode() }
                ))
                .font(.system(size: 12.5))

                Toggle(L10n.t("action.launchAtLogin"), isOn: Binding(
                    get: { launchAtLogin.isEnabled },
                    set: { _ in actions.onToggleLaunchAtLogin() }
                ))
                .font(.system(size: 12.5))

                HStack {
                    Text(L10n.t("language.section"))
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker(L10n.t("language.section"), selection: Binding(
                        get: { settings.appLanguage },
                        set: { actions.onSelectLanguage($0) }
                    )) {
                        ForEach(AppLanguage.allCases) { lang in
                            Text(lang.displayName).tag(lang)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 224)
                }

                HStack(spacing: 10) {
                    Text(L10n.tf("settings.opacityLabel", Int(round(settings.windowOpacity * 100))))
                        .font(.system(size: 12.5))
                        .frame(width: 96, alignment: .leading)
                    Slider(
                        value: Binding(
                            get: { settings.windowOpacity },
                            set: { actions.onSelectOpacity($0) }
                        ),
                        in: 0.5...1.0,
                        step: 0.05
                    )
                }

                Divider()

                // Zero-dependency GitHub Releases update row
                HStack(spacing: 8) {
                    Text(updateStatusText)
                        .font(.system(size: 11.5))
                        .foregroundStyle(isUpdateAvailable ? .orange : .secondary)
                        .lineLimit(1)
                    Spacer()
                    if case .updateAvailable(let tag, _) = updateChecker.status {
                        Button(L10n.tf("update.download", tag)) {
                            actions.onOpenReleasePage()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    } else {
                        Button(updateChecker.status == .checking ? L10n.t("update.checking") : L10n.t("update.check")) {
                            actions.onCheckForUpdates()
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(updateChecker.status == .checking)
                    }
                }
            }
        }
    }

    private var clockFontPickerBlock: some View {
        let activeTheme = settings.effectiveTheme()
        let selectedFont = settings.clockFontStyle
        let sampleDateLine = TimeSnapshot(date: Date(), calendar: settings.timezonePreset.calendar)
            .metadataLine(showDate: true, showWeekday: true, compact: false, language: settings.appLanguage)
            ?? L10n.t("font.previewDateShort")
        let sampleShortDate = L10n.t("font.previewDateShort")
        let columns = [
            GridItem(.flexible(), spacing: 7),
            GridItem(.flexible(), spacing: 7),
            GridItem(.flexible(), spacing: 7)
        ]

        return VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text(L10n.t("menu.clockFont"))
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text(selectedFont.subtitleDescription)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            // Live Mini-Clock Hero Preview showing exact synchronized digits + date/weekday typography
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(activeTheme.backgroundColor)
                RadialGradient(
                    colors: [activeTheme.ambientGlowColor.opacity(1.3), .clear],
                    center: .center,
                    startRadius: 2,
                    endRadius: 150
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(spacing: 2) {
                    Text(sampleDateLine)
                        .font(selectedFont.metadataFont(size: 11.5))
                        .tracking(selectedFont.metadataTracking)
                        .foregroundStyle(activeTheme.primaryInk.opacity(0.72))
                        .lineLimit(1)

                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("10")
                        Text(":")
                            .foregroundStyle(activeTheme.accentColor)
                            .offset(y: 38 * selectedFont.colonOffsetFactor)
                        Text("09")
                    }
                    .font(selectedFont.digitFont(size: 38))
                    .tracking(selectedFont.digitTracking)
                    .monospacedDigit()
                    .foregroundStyle(activeTheme.primaryInk)
                    .lineLimit(1)
                    .frame(height: 44)
                }
                .padding(.vertical, 10)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 82)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(activeTheme.bezelBorderColor.opacity(1.2), lineWidth: 1.0)
            )
            .id("\(selectedFont.rawValue)-\(activeTheme.rawValue)")

            // 3×2 side-by-side typography specimen cards (real date + digits rendered in each typeface)
            LazyVGrid(columns: columns, spacing: 7) {
                ForEach(ClockFontStyle.allCases) { fontStyle in
                    let isSelected = settings.clockFontStyle == fontStyle
                    Button {
                        actions.onSelectFontStyle(fontStyle)
                    } label: {
                        VStack(spacing: 2) {
                            Text(sampleShortDate)
                                .font(fontStyle.metadataFont(size: 8.5))
                                .tracking(fontStyle.metadataTracking * 0.4)
                                .foregroundStyle(activeTheme.primaryInk.opacity(0.62))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)

                            Text("10:09")
                                .font(fontStyle.digitFont(size: 20))
                                .tracking(fontStyle.digitTracking * 0.45)
                                .monospacedDigit()
                                .foregroundStyle(activeTheme.primaryInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.72)
                                .frame(height: 25)

                            Text(fontStyle.displayName)
                                .font(.system(size: 9.5, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? activeTheme.accentColor : Color.white.opacity(0.65))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .padding(.horizontal, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(activeTheme.backgroundColor)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? activeTheme.accentColor : Color.secondary.opacity(0.28),
                                            lineWidth: isSelected ? 1.8 : 0.8
                                        )
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    @ViewBuilder
    private var audioGlowControlBlock: some View {
        let activePalette = settings.effectiveTheme().audioAuraPalette
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Toggle(L10n.t("audioGlow.toggle"), isOn: Binding(
                    get: { settings.enableAudioGlow },
                    set: { _ in actions.onToggleAudioGlow() }
                ))
                .font(.system(size: 12.5, weight: .medium))

                Spacer()

                AudioLevelBarsView(
                    settings: settings,
                    audioMonitor: audioMonitor,
                    palette: activePalette
                )

                Button(L10n.t("audioGlow.preview")) {
                    actions.onPreviewAudioGlow()
                }
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            Text(L10n.t("audioGlow.subtitle"))
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)

            if settings.enableAudioGlow {
                HStack {
                    Text(L10n.t("audioGlow.intensityLabel"))
                        .font(.system(size: 12))
                    Spacer()
                    Picker(L10n.t("audioGlow.intensityLabel"), selection: Binding(
                        get: { settings.audioGlowIntensity },
                        set: { actions.onSelectAudioGlowIntensity($0) }
                    )) {
                        ForEach(AudioGlowIntensity.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 210)
                }
            }

            if settings.enableAudioGlow && audioMonitor.status == .permissionDenied {
                HStack(spacing: 8) {
                    Image(systemName: "waveform.badge.exclamationmark")
                        .font(.system(size: 12))
                        .foregroundStyle(.orange)
                    Text(L10n.t("audioGlow.permissionHint"))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button(L10n.t("audioGlow.openSettings")) {
                        actions.onOpenAudioPermissionSettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                .padding(8)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.orange.opacity(0.10))
                )
            } else if settings.enableAudioGlow && audioMonitor.status == .unsupportedOS {
                Text(L10n.t("audioGlow.unsupportedOS"))
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var isUpdateAvailable: Bool {
        if case .updateAvailable = updateChecker.status { return true }
        return false
    }

    private var updateStatusText: String {
        switch updateChecker.status {
        case .idle:
            return L10n.tf("update.versionLabel", updateChecker.currentVersionString)
        case .checking:
            return L10n.t("update.checking")
        case .upToDate(let current):
            return L10n.tf("update.upToDate", current)
        case .updateAvailable(let tag, _):
            return L10n.tf("update.available", tag)
        case .failed:
            return L10n.t("update.failed")
        }
    }

    private func sectionCard<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
        }
    }
}

/// Isolated 5-voice stereo live indicator (`Kick · Left · Vocal · Right · Air`)
/// so `ClockSettingsView` never re-renders at 60 fps while music plays.
private struct AudioLevelBarsView: View {
    let settings: ClockSettings
    let audioMonitor: SystemAudioMonitorService
    let palette: AudioAuraPalette

    var body: some View {
        if settings.enableAudioGlow || audioMonitor.isPreviewActive {
            let m = audioMonitor.metrics
            HStack(spacing: 2) {
                Capsule()
                    .fill(palette.deep.opacity(0.9))
                    .frame(width: 2.6, height: CGFloat(4 + m.subKick * 12))
                Capsule()
                    .fill(palette.secondary)
                    .frame(width: 2.6, height: CGFloat(4 + m.instrumentLeft * 12))
                Capsule()
                    .fill(palette.primary)
                    .frame(width: 2.6, height: CGFloat(4 + m.vocalCenter * 12))
                Capsule()
                    .fill(palette.secondary)
                    .frame(width: 2.6, height: CGFloat(4 + m.instrumentRight * 12))
                Capsule()
                    .fill(palette.highlight)
                    .frame(width: 2.6, height: CGFloat(4 + m.airShimmer * 12))
            }
            .frame(height: 16, alignment: .center)
        }
    }
}
