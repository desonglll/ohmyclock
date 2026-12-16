import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Borderless, non-activating floating clock panel that stays above other windows without stealing focus.
@MainActor
public final class FloatingClockPanel: DraggableFloatingPanel {}

/// Manages two completely independent floating panels:
/// 1. The pure focused StandBy clock panel.
/// 2. The standalone KeyCastr + Typing Metrics (KPM / WPM) floating HUD panel.
@MainActor
public final class ClockWindowController: NSObject, NSWindowDelegate {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let easterEggs: EasterEggEngine
    public let focusTimer: FocusTimerEngine
    public let audioMonitor: SystemAudioMonitorService
    public let launchAtLogin: LaunchAtLoginService
    public let updateChecker: UpdateCheckerService
    private let hotKeyService: GlobalHotKeyService
    private let ghostController: GhostModeController
    private let sleepGuard: DisplaySleepGuardService
    private let idleStandByMonitor: IdleStandByMonitor

    private var panel: FloatingClockPanel?
    private var hostingView: NSHostingView<ClockRootView>?
    private var keyHUDPanel: KeystrokeHUDPanel?
    private var keyHUDHostingView: NSHostingView<KeystrokeHUDView>?
    private var quickFocusPanel: QuickFocusPanel?
    private var focusCompletionPanel: FocusCompletionPanel?
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var insightsWindow: NSWindow?
    private var customKeymapWindow: NSWindow?
    private var clearDataWindow: NSWindow?
    private var fullscreenWindow: NSWindow?

    private var isProgrammaticClockUpdate = false
    private var isProgrammaticHUDUpdate = false
    private var lastHUDHorizontalAlignment: HorizontalAlignment = .trailing
    private var lastHUDKeyOnTop: Bool = true
    private var hudShadowRefreshTask: Task<Void, Never>?
    private var hourlyPulseTask: Task<Void, Never>?
    private var focusCompletionDismissTask: Task<Void, Never>?
    private var iconicTimeTimer: Timer?
    private var hourlyChimeDetector = HourlyChimeDetector()
    private var ergonomicBreakGuard = ErgonomicBreakGuard()
    private var focusSessionStartKeystrokes: Int = 0
    private var focusSessionStartActiveSeconds: Int = 0
    private var screenParamsObserver: NSObjectProtocol?
    private var inactiveClockMiddleClickMonitor: Any?
    private var optionMiddleClickTrigger = OptionMiddleClickTrigger()

    public let cornerMargin: CGFloat = 20
    public let magneticSnapThreshold: CGFloat = 44

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService = KeyMonitorService(),
        easterEggs: EasterEggEngine = EasterEggEngine(),
        focusTimer: FocusTimerEngine = FocusTimerEngine(),
        audioMonitor: SystemAudioMonitorService = SystemAudioMonitorService(),
        launchAtLogin: LaunchAtLoginService = LaunchAtLoginService(),
        updateChecker: UpdateCheckerService = UpdateCheckerService(),
        hotKeyService: GlobalHotKeyService = GlobalHotKeyService(),
        ghostController: GhostModeController = GhostModeController(),
        sleepGuard: DisplaySleepGuardService = DisplaySleepGuardService(),
        idleStandByMonitor: IdleStandByMonitor = IdleStandByMonitor()
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.easterEggs = easterEggs
        self.focusTimer = focusTimer
        self.audioMonitor = audioMonitor
        self.launchAtLogin = launchAtLogin
        self.updateChecker = updateChecker
        self.hotKeyService = hotKeyService
        self.ghostController = ghostController
        self.sleepGuard = sleepGuard
        self.idleStandByMonitor = idleStandByMonitor
        super.init()
    }

    public lazy var actions: ClockWindowActions = ClockWindowActions(
        onToggleStyle: { [weak self] in
            self?.toggleStyle()
        },
        onSelectStyle: { [weak self] style in
            self?.selectStyle(style)
        },
        onToggleAlwaysOnTop: { [weak self] in
            self?.toggleAlwaysOnTop()
        },
        onDockToCorner: { [weak self] corner in
            self?.dock(to: corner, animated: true)
        },
        onDockHUDToCorner: { [weak self] corner in
            self?.dockHUD(to: corner, animated: true)
        },
        onToggleHUDAttachToClock: { [weak self] in
            self?.toggleHUDAttachToClock()
        },
        onSelectHUDClockAlignment: { [weak self] alignment in
            self?.selectHUDClockAlignment(alignment)
        },
        onSelectSize: { [weak self] size in
            self?.selectSize(size)
        },
        onSelectScale: { [weak self] scale in
            self?.selectScale(scale)
        },
        onSelectTheme: { [weak self] theme in
            self?.selectTheme(theme)
        },
        onSelectFontStyle: { [weak self] fontStyle in
            self?.selectFontStyle(fontStyle)
        },
        onToggle24Hour: { [weak self] in
            self?.toggle24HourFormat()
        },
        onToggleSeconds: { [weak self] in
            self?.toggleSeconds()
        },
        onToggleDate: { [weak self] in
            self?.toggleDate()
        },
        onToggleWeekday: { [weak self] in
            self?.toggleWeekday()
        },
        onToggleSmoothSecondHand: { [weak self] in
            self?.toggleSmoothSecondHand()
        },
        onSelectOpacity: { [weak self] opacity in
            self?.selectOpacity(opacity)
        },
        onToggleKeyCastr: { [weak self] in
            self?.toggleKeyCastr()
        },
        onSelectKeyCastrMode: { [weak self] mode in
            self?.selectKeyCastrMode(mode)
        },
        onToggleTypingMetrics: { [weak self] in
            self?.toggleTypingMetrics()
        },
        onToggleEasterEggs: { [weak self] in
            self?.toggleEasterEggs()
        },
        onPreviewEasterEgg: { [weak self] in
            self?.previewEasterEgg()
        },
        onResetTypingMetrics: { [weak self] in
            self?.openClearDataConfirmation(scope: .last24Hours)
        },
        onRequestClearData: { [weak self] scope in
            self?.openClearDataConfirmation(scope: scope)
        },
        onRequestAccessibility: { [weak self] in
            self?.openPermissionOnboarding()
        },
        onExportJSON: { [weak self] in
            self?.exportFullJSON()
        },
        onExportCSV: { [weak self] in
            self?.exportDailyCSV()
        },
        onImportData: { [weak self] in
            self?.importBackupJSON()
        },
        onOpenDataFolder: { [weak self] in
            self?.openDataFolder()
        },
        onOpenTypingInsights: { [weak self] in
            self?.openTypingInsights()
        },
        onOpenCustomKeymapEditor: { [weak self] in
            self?.openCustomKeymapEditor()
        },
        onToggleFullscreenStandBy: { [weak self] in
            self?.toggleFullscreenStandBy()
        },
        onToggleQuickFocusPicker: { [weak self] in
            self?.toggleQuickFocusPicker()
        },
        onStartFocusTimer: { [weak self] minutes in
            self?.startFocusTimer(minutes: minutes)
        },
        onToggleFocusPause: { [weak self] in
            self?.toggleFocusPause()
        },
        onExtendFocus5: { [weak self] in
            self?.extendFocusTimer(minutes: 5)
        },
        onStopFocusTimer: { [weak self] in
            self?.stopFocusTimer()
        },
        onSelectNightModePolicy: { [weak self] policy in
            self?.selectNightModePolicy(policy)
        },
        onToggleGhostMode: { [weak self] in
            self?.toggleGhostMode()
        },
        onToggleLaunchAtLogin: { [weak self] in
            self?.toggleLaunchAtLogin()
        },
        onSelectLanguage: { [weak self] language in
            self?.selectLanguage(language)
        },
        onSelectKeyboardLayout: { [weak self] layout in
            self?.selectKeyboardLayout(layout)
        },
        onSaveCustomKeymap: { [weak self] config in
            self?.saveCustomKeymap(config)
        },
        onSelectTimezone: { [weak self] preset in
            self?.selectTimezone(preset)
        },
        onSelectSecondaryTimezone: { [weak self] preset in
            self?.selectSecondaryTimezone(preset)
        },
        onSelectHourlyChime: { [weak self] mode in
            self?.selectHourlyChime(mode)
        },
        onSelectMenuBarDisplayMode: { [weak self] mode in
            self?.selectMenuBarDisplayMode(mode)
        },
        onSelectStandByWidgetMode: { [weak self] mode in
            self?.selectStandByWidgetMode(mode)
        },
        onToggleStandByBurnInShift: { [weak self] in
            self?.toggleStandByBurnInShift()
        },
        onSelectAutoStandByIdle: { [weak self] idle in
            self?.selectAutoStandByIdle(idle)
        },
        onToggleAutoStandByACOnly: { [weak self] in
            self?.toggleAutoStandByACOnly()
        },
        onSelectErgonomicBreak: { [weak self] interval in
            self?.selectErgonomicBreak(interval)
        },
        onSetCustomHotKey: { [weak self] action, binding in
            self?.setCustomHotKey(action, binding: binding)
        },
        onResetHotKeys: { [weak self] in
            self?.resetCustomHotKeys()
        },
        onCopyURLSchemeExample: { [weak self] in
            self?.copyURLSchemeExample()
        },
        onTogglePrivacyPause: { [weak self] in
            self?.togglePrivacyPause()
        },
        onSelectClockDisplay: { [weak self] displayID in
            self?.selectClockDisplay(displayID)
        },
        onSelectStandByDisplay: { [weak self] displayID in
            self?.selectStandByDisplay(displayID)
        },
        onToggleAudioGlow: { [weak self] in
            self?.toggleAudioGlow()
        },
        onSelectAudioGlowIntensity: { [weak self] intensity in
            self?.selectAudioGlowIntensity(intensity)
        },
        onPreviewAudioGlow: { [weak self] in
            self?.previewAudioGlow()
        },
        onOpenAudioPermissionSettings: { [weak self] in
            self?.audioMonitor.openSystemAudioSettings()
        },
        onCheckForUpdates: { [weak self] in
            self?.updateChecker.checkForUpdates()
        },
        onOpenReleasePage: { [weak self] in
            if let url = self?.updateChecker.latestReleaseURL {
                NSWorkspace.shared.open(url)
            }
        },
        onCopyReportCard: { [weak self] in
            guard let self else { return }
            let summary = self.keyMonitor.metrics.makeInsights(
                scope: .today,
                layout: self.settings.keyboardLayout,
                customConfig: self.settings.customKeymap
            )
            let title = "\(TypingInsightsScope.today.displayName) · \(TypingStatsArchive.dateKey(for: Date()))"
            self.copyReportCardPNG(summary: summary, dateTitle: title)
        },
        onOpenSettings: { [weak self] in
            self?.openSettings()
        },
        onHideClock: { [weak self] in
            self?.setVisible(false)
        },
        onQuit: {
            NSApp.terminate(nil)
        }
    )

    /// Creates and displays the clock panel and independent HUD panel according to persisted settings.
    public func start() {
        guard panel == nil else {
            if settings.isClockVisible {
                showClockWindow()
            }
            syncKeyHUDState()
            return
        }

        let initialClockFrame = computeInitialClockFrame()
        let floatingPanel = FloatingClockPanel(contentRect: initialClockFrame)
        floatingPanel.delegate = self
        floatingPanel.doubleClickExcludedBottomInset = 36
        floatingPanel.onDoubleClick = { [weak self] in
            self?.toggleStyle()
        }
        floatingPanel.onOptionMiddleClick = { [weak self] in
            self?.handleOptionMiddleClickOnClock()
        }
        floatingPanel.onDragMoved = { [weak self] in
            self?.syncAttachedHUDDuringClockDrag()
        }
        floatingPanel.onDragFinished = { [weak self] in
            self?.finishClockDrag()
        }

        let rootView = ClockRootView(
            settings: settings,
            keyMonitor: keyMonitor,
            focusTimer: focusTimer,
            audioMonitor: audioMonitor,
            actions: actions
        )
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = NSRect(origin: .zero, size: initialClockFrame.size)
        hosting.autoresizingMask = [.width, .height]
        Self.configureTransparentLayer(for: hosting)

        floatingPanel.contentView = hosting
        self.panel = floatingPanel
        self.hostingView = hosting

        setupKeyHUDPanel()
        applyWindowLevel()
        installEventObservers()

        focusTimer.onCompleted = { [weak self] minutes in
            guard let self else { return }
            self.keyMonitor.metrics.recordFocusSession(minutes: minutes)
            let deltaKeys = max(0, self.keyMonitor.metrics.todayKeystrokes - self.focusSessionStartKeystrokes)
            let deltaSecs = max(0, self.keyMonitor.metrics.todayActiveSeconds - self.focusSessionStartActiveSeconds)
            let avgKPM = deltaSecs > 0 ? Int(round((Double(deltaKeys) / Double(deltaSecs)) * 60.0)) : 0
            let report = FocusSessionCompletionReport(
                durationMinutes: minutes,
                keystrokesDuringSession: deltaKeys,
                averageKPM: avgKPM
            )
            NSSound(named: NSSound.Name("Glass"))?.play()
            self.presentFocusCompletionReport(report)
            self.syncKeyHUDState()
        }

        registerGlobalHotKeys()
        configureIdleStandByMonitor()

        configureGhostMode()

        keyMonitor.onDisplayStateChanged = { [weak self] in
            self?.syncKeyHUDState()
        }
        keyMonitor.onKeystrokeRecorded = { [weak self] kpm, todayTotal, isActive in
            guard let self else { return }
            let now = Date()
            if let burstMins = self.ergonomicBreakGuard.recordKeystroke(at: now, interval: self.settings.ergonomicBreakInterval) {
                self.easterEggs.presentCustom(
                    EasterEggEvent(
                        id: "break.guard.\(Int(now.timeIntervalSince1970))",
                        kind: .lateNight,
                        symbolName: "figure.cooldown",
                        title: L10n.tf("egg.breakGuard.title", burstMins),
                        subtitle: L10n.t("egg.breakGuard.subtitle")
                    ),
                    now: now
                )
            } else {
                self.easterEggs.evaluateTyping(
                    currentKPM: kpm,
                    todayKeystrokes: todayTotal,
                    isActivelyTyping: isActive,
                    enabled: self.settings.enableEasterEggs,
                    now: now
                )
            }
        }
        easterEggs.onVisibilityChanged = { [weak self] in
            self?.syncKeyHUDState()
        }
        startIconicTimeEasterEggTimer()
        syncKeyMonitorConfiguration()
        audioMonitor.configure(enabled: settings.enableAudioGlow)

        if settings.isClockVisible {
            showClockWindow()
        }

        scheduleInitialOnboardingIfNeeded()
    }

    private func scheduleInitialOnboardingIfNeeded() {
        if keyMonitor.isGlobalCaptureReady {
            if !settings.hasCompletedPermissionOnboarding {
                settings.hasCompletedPermissionOnboarding = true
            }
            return
        }

        guard !settings.hasCompletedPermissionOnboarding,
              (settings.enableKeyCastr || settings.showTypingMetrics) else {
            return
        }

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let self,
                  !self.settings.hasCompletedPermissionOnboarding,
                  !self.keyMonitor.isGlobalCaptureReady else { return }
            self.openPermissionOnboarding()
        }
    }

    public func openPermissionOnboarding() {
        keyMonitor.refreshPermissionStatus()
        if let onboardingWindow {
            onboardingWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 410, height: 446),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = PermissionOnboardingView(
            keyMonitor: keyMonitor,
            onRequestPermission: { [weak self] in
                guard let self else { return }
                self.nudgeOnboardingWindowAside()
                self.keyMonitor.requestAccessibilityPermission()
            },
            onOpenInputMonitoring: { [weak self] in
                guard let self else { return }
                self.nudgeOnboardingWindowAside()
                self.keyMonitor.openInputMonitoringSettings()
            },
            onSkipClockOnly: { [weak self] in
                guard let self else { return }
                self.settings.hasCompletedPermissionOnboarding = true
                self.settings.enableKeyCastr = false
                self.settings.showTypingMetrics = false
                self.syncKeyMonitorConfiguration()
                self.closePermissionOnboarding()
            },
            onFinish: { [weak self] in
                guard let self else { return }
                self.settings.hasCompletedPermissionOnboarding = true
                self.syncKeyMonitorConfiguration()
                self.closePermissionOnboarding()
            }
        )

        window.contentView = NSHostingView(rootView: view)
        window.center()

        self.onboardingWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func closePermissionOnboarding() {
        keyMonitor.setHighFrequencyPermissionPolling(false)
        onboardingWindow?.close()
        onboardingWindow = nil
        insightsWindow?.close()
        insightsWindow = nil
    }

    /// Slides the onboarding card gently to the right side of the screen so System Settings never covers it.
    private func nudgeOnboardingWindowAside() {
        guard let onboardingWindow else { return }
        let visible = (onboardingWindow.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let targetX = max(visible.minX + 24, visible.maxX - onboardingWindow.frame.width - 36)
        let targetY = visible.midY - onboardingWindow.frame.height * 0.5
        let targetFrame = CGRect(
            origin: CGPoint(x: round(targetX), y: round(targetY)),
            size: onboardingWindow.frame.size
        )
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.28
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            onboardingWindow.animator().setFrame(targetFrame, display: true)
        }
    }

    public func openTypingInsights() {
        if let insightsWindow {
            insightsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 920, height: 740),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("app.insights.title")
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 840, height: 640)
        window.contentView = NSHostingView(
            rootView: TypingInsightsView(
                settings: settings,
                metrics: keyMonitor.metrics,
                onSelectKeyboardLayout: { [weak self] layout in self?.selectKeyboardLayout(layout) },
                onOpenCustomKeymapEditor: { [weak self] in self?.openCustomKeymapEditor() },
                onRequestClearData: { [weak self] scope in self?.openClearDataConfirmation(scope: scope) },
                onExportJSON: { [weak self] in self?.exportFullJSON() },
                onExportCSV: { [weak self] in self?.exportDailyCSV() },
                onImportData: { [weak self] in self?.importBackupJSON() },
                onCopyReportCard: { [weak self] summary, title in
                    self?.copyReportCardPNG(summary: summary, dateTitle: title)
                },
                onSaveReportCard: { [weak self] summary, title in
                    self?.saveReportCardPNG(summary: summary, dateTitle: title)
                }
            )
        )
        window.center()

        self.insightsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func openSettings() {
        keyMonitor.refreshPermissionStatus()
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 404, height: 710),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("app.preferences.title")
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView = NSHostingView(
            rootView: ClockSettingsView(
                settings: settings,
                keyMonitor: keyMonitor,
                focusTimer: focusTimer,
                audioMonitor: audioMonitor,
                launchAtLogin: launchAtLogin,
                updateChecker: updateChecker,
                availableDisplays: { [weak self] in self?.connectedDisplays() ?? [] },
                actions: actions
            )
        )
        window.center()

        self.settingsWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func toggleVisibility() {
        setVisible(!settings.isClockVisible)
    }

    public func setVisible(_ visible: Bool) {
        settings.isClockVisible = visible
        if visible {
            if panel == nil {
                start()
            } else {
                showClockWindow()
            }
        } else {
            panel?.orderOut(nil)
        }
    }

    public func toggleStyle() {
        selectStyle(settings.style.toggled)
    }

    public func selectStyle(_ style: ClockStyle) {
        guard settings.style != style else { return }
        settings.style = style
        updateClockGeometry(animated: true)
    }

    public func toggleAlwaysOnTop() {
        settings.isAlwaysOnTop.toggle()
        applyWindowLevel()
    }

    public func dock(to corner: ScreenCorner, animated: Bool) {
        settings.dock(to: corner)
        updateClockGeometry(animated: animated)
    }

    public func dockHUD(to corner: ScreenCorner, animated: Bool) {
        settings.dockHUD(to: corner)
        updateHUDGeometry(animated: animated)
        syncKeyHUDState()
    }

    public func toggleHUDAttachToClock() {
        if settings.hudAttachedToClock {
            settings.hudAttachedToClock = false
            if let keyHUDPanel {
                settings.hudCorner = nil
                settings.hudCustomOrigin = keyHUDPanel.frame.origin
            }
        } else {
            settings.attachHUDToClock()
            updateHUDGeometry(animated: true)
        }
        syncKeyHUDState()
    }

    public func selectHUDClockAlignment(_ alignment: HUDClockAlignment) {
        settings.attachHUDToClock(alignment: alignment)
        updateHUDGeometry(animated: true)
        syncKeyHUDState()
    }

    public func selectSize(_ size: ClockSize) {
        selectScale(size.scaleValue, animated: true)
    }

    public func selectScale(_ scale: Double, animated: Bool = false) {
        let clamped = ClockSize.clampScale(scale)
        guard abs(settings.clockScale - clamped) > 0.001 else { return }
        settings.clockScale = clamped
        updateClockGeometry(animated: animated)
    }

    public func selectTheme(_ theme: ClockTheme) {
        settings.theme = theme
        panel?.invalidateShadow()
        keyHUDPanel?.invalidateShadow()
    }

    public func selectFontStyle(_ fontStyle: ClockFontStyle) {
        settings.clockFontStyle = fontStyle
    }

    public func toggle24HourFormat() {
        settings.uses24HourFormat.toggle()
    }

    public func toggleSeconds() {
        settings.showSeconds.toggle()
        if settings.style != .analog {
            updateClockGeometry(animated: true)
        }
    }

    public func toggleDate() {
        let hadMetadata = settings.hasMetadataLine
        settings.showDate.toggle()
        if settings.style != .analog && hadMetadata != settings.hasMetadataLine {
            updateClockGeometry(animated: true)
        }
    }

    public func toggleWeekday() {
        let hadMetadata = settings.hasMetadataLine
        settings.showWeekday.toggle()
        if settings.style != .analog && hadMetadata != settings.hasMetadataLine {
            updateClockGeometry(animated: true)
        }
    }

    public func toggleSmoothSecondHand() {
        settings.smoothSecondHand.toggle()
    }

    public func selectOpacity(_ opacity: Double) {
        settings.windowOpacity = min(max(opacity, 0.5), 1.0)
        ghostController.updateBaseOpacity(settings.windowOpacity)
    }

    public func toggleQuickFocusPicker() {
        if let quickFocusPanel, quickFocusPanel.isVisible {
            closeQuickFocusPicker()
            return
        }

        let pickerWidth: CGFloat = 286
        let pickerHeight: CGFloat = focusTimer.isActive ? 296 : 228
        let targetFrame = computeQuickFocusFrame(size: CGSize(width: pickerWidth, height: pickerHeight))

        let popup = QuickFocusPanel(contentRect: targetFrame)
        popup.level = .floating
        popup.onDismissRequested = { [weak self] in
            self?.closeQuickFocusPicker()
        }

        let view = QuickFocusPickerView(
            settings: settings,
            focusTimer: focusTimer,
            metrics: keyMonitor.metrics,
            onStart: { [weak self] minutes in self?.startFocusTimer(minutes: minutes) },
            onTogglePause: { [weak self] in self?.toggleFocusPause() },
            onExtend5: { [weak self] in self?.extendFocusTimer(minutes: 5) },
            onStop: { [weak self] in self?.stopFocusTimer() },
            onClose: { [weak self] in self?.closeQuickFocusPicker() }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: targetFrame.size)
        hosting.autoresizingMask = [.width, .height]
        Self.configureTransparentLayer(for: hosting)
        popup.contentView = hosting
        popup.setFrame(targetFrame, display: true)

        self.quickFocusPanel = popup
        popup.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func closeQuickFocusPicker() {
        quickFocusPanel?.orderOut(nil)
        quickFocusPanel?.close()
        quickFocusPanel = nil
    }

    private func computeQuickFocusFrame(size: CGSize) -> CGRect {
        let screen = activeClockScreen() ?? NSScreen.main ?? NSScreen.screens.first
        let visible = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        guard let clockFrame = panel?.frame, settings.isClockVisible else {
            return CGRect(
                x: round(visible.midX - size.width * 0.5),
                y: round(visible.midY - size.height * 0.5),
                width: size.width,
                height: size.height
            )
        }

        let gap: CGFloat = 10
        let placeBelow = clockFrame.midY >= visible.midY
        var y = placeBelow ? (clockFrame.minY - gap - size.height) : (clockFrame.maxY + gap)
        var x = clockFrame.midX >= visible.midX ? (clockFrame.maxX - size.width) : clockFrame.minX

        x = min(max(x, visible.minX + 12), max(visible.minX + 12, visible.maxX - 12 - size.width))
        y = min(max(y, visible.minY + 12), max(visible.minY + 12, visible.maxY - 12 - size.height))
        return CGRect(x: round(x), y: round(y), width: size.width, height: size.height)
    }

    public func startFocusTimer(minutes: Int) {
        closeFocusCompletionReport()
        focusSessionStartKeystrokes = keyMonitor.metrics.todayKeystrokes
        focusSessionStartActiveSeconds = keyMonitor.metrics.todayActiveSeconds
        focusTimer.start(minutes: minutes)
        if !settings.isClockVisible {
            setVisible(true)
        }
    }

    private func presentFocusCompletionReport(_ report: FocusSessionCompletionReport) {
        closeFocusCompletionReport()
        let size = CGSize(width: 296, height: 108)
        let targetFrame = computeQuickFocusFrame(size: size)

        let popup = FocusCompletionPanel(contentRect: targetFrame)
        popup.level = .floating
        let view = FocusCompletionView(
            settings: settings,
            report: report,
            onStartBreak5: { [weak self] in
                self?.closeFocusCompletionReport()
                self?.startFocusTimer(minutes: 5)
            },
            onDismiss: { [weak self] in
                self?.closeFocusCompletionReport()
            }
        )
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.autoresizingMask = [.width, .height]
        Self.configureTransparentLayer(for: hosting)
        popup.contentView = hosting
        popup.setFrame(targetFrame, display: true)
        popup.orderFrontRegardless()
        popup.invalidateShadow()

        self.focusCompletionPanel = popup
        focusCompletionDismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            guard !Task.isCancelled else { return }
            self?.closeFocusCompletionReport()
        }
    }

    public func closeFocusCompletionReport() {
        focusCompletionDismissTask?.cancel()
        focusCompletionDismissTask = nil
        focusCompletionPanel?.orderOut(nil)
        focusCompletionPanel?.close()
        focusCompletionPanel = nil
    }

    public func toggleFocusPause() {
        if focusTimer.phase == .paused {
            focusTimer.resume()
        } else if focusTimer.phase == .running {
            focusTimer.pause()
        }
    }

    public func extendFocusTimer(minutes: Int) {
        focusTimer.extend(minutes: minutes)
    }

    public func stopFocusTimer() {
        focusTimer.stop()
    }

    public func selectNightModePolicy(_ policy: NightModePolicy) {
        settings.nightModePolicy = policy
        panel?.invalidateShadow()
    }

    public func toggleAudioGlow() {
        settings.enableAudioGlow.toggle()
        audioMonitor.configure(enabled: settings.enableAudioGlow)
    }

    public func setAudioGlowEnabled(_ enabled: Bool) {
        guard settings.enableAudioGlow != enabled else { return }
        settings.enableAudioGlow = enabled
        audioMonitor.configure(enabled: enabled)
    }

    public func selectAudioGlowIntensity(_ intensity: AudioGlowIntensity) {
        settings.audioGlowIntensity = intensity
    }

    public func previewAudioGlow() {
        if !settings.isClockVisible {
            setVisible(true)
        }
        audioMonitor.triggerPreview()
    }

    public func toggleGhostMode() {
        settings.enableGhostMode.toggle()
        configureGhostMode()
    }

    private func configureGhostMode() {
        ghostController.configure(
            enabled: settings.enableGhostMode,
            panel: panel,
            hudPanel: keyHUDPanel,
            hudHitRectProvider: { [weak self] in
                self?.visibleHUDHitRect()
            },
            hudBaseIgnoresMouseEvents: { [weak self] in
                guard let self else { return true }
                return self.keyMonitor.isPrivacyPaused || !self.settings.showTypingMetrics
            },
            baseOpacity: settings.windowOpacity
        )
    }

    /// Computes the actual visible capsule rect inside `keyHUDPanel` so Ghost Mode triggers strictly
    /// when the cursor nears the visible KPM / KeyCastr / Easter Egg pills rather than empty transparent padding.
    private func visibleHUDHitRect() -> CGRect? {
        guard let keyHUDPanel, keyHUDPanel.isVisible else { return nil }
        let frame = keyHUDPanel.frame
        let notPaused = !keyMonitor.isPrivacyPaused
        let hasKeyPill = notPaused && settings.enableKeyCastr && keyMonitor.displayState.isVisible && !keyMonitor.displayState.text.isEmpty
        let hasEgg = settings.enableEasterEggs && easterEggs.isVisible
        let hasMetrics = notPaused && settings.showTypingMetrics

        // If an ephemeral key pill or Easter egg is currently visible, use the full HUD stack height
        if hasKeyPill || hasEgg {
            return frame
        }
        guard hasMetrics else { return nil }

        // Only the KPM/WPM capsule is visible (~176 × 34 pt) aligned inside `frame`
        let pillWidth = min(frame.width, 186)
        let pillHeight = min(frame.height, 36)
        let x: CGFloat = switch lastHUDHorizontalAlignment {
        case .leading: frame.minX
        case .trailing: frame.maxX - pillWidth
        default: frame.midX - pillWidth * 0.5
        }
        let y: CGFloat = lastHUDKeyOnTop ? frame.minY : (frame.maxY - pillHeight)
        return CGRect(x: x, y: y, width: pillWidth, height: pillHeight)
    }

    public func toggleLaunchAtLogin() {
        launchAtLogin.setEnabled(!launchAtLogin.isEnabled)
    }

    public func selectLanguage(_ language: AppLanguage) {
        settings.appLanguage = language
        settingsWindow?.title = L10n.t("app.preferences.title")
        insightsWindow?.title = L10n.t("app.insights.title")
    }

    public func selectKeyboardLayout(_ layout: KeyboardLayoutPreset) {
        settings.keyboardLayout = layout
    }

    public func saveCustomKeymap(_ config: CustomKeymapConfig) {
        settings.customKeymap = config
        settings.keyboardLayout = .custom
    }

    public func openCustomKeymapEditor() {
        if let customKeymapWindow {
            customKeymapWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 820, height: 470),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("keymap.editorTitle")
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.contentView = NSHostingView(
            rootView: CustomKeymapEditorView(
                settings: settings,
                onSave: { [weak self] config in
                    self?.saveCustomKeymap(config)
                },
                onClose: { [weak self] in
                    self?.customKeymapWindow?.close()
                    self?.customKeymapWindow = nil
                }
            )
        )
        window.center()
        self.customKeymapWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func openClearDataConfirmation(scope: ClearTypingDataScope) {
        clearDataWindow?.close()
        clearDataWindow = nil

        let impact = keyMonitor.metrics.estimateClearImpact(scope: scope)
        let height: CGFloat = scope == .allData ? 346 : 316
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 430, height: height),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = L10n.t("clearData.windowTitle")
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.contentView = NSHostingView(
            rootView: ClearDataConfirmationView(
                settings: settings,
                scope: scope,
                impact: impact,
                onBackupFirst: { [weak self] in
                    self?.exportFullJSON()
                },
                onConfirmClear: { [weak self] in
                    guard let self else { return }
                    switch scope {
                    case .last24Hours:
                        self.keyMonitor.metrics.clearLast24Hours()
                    case .allData:
                        self.keyMonitor.metrics.clearAllData()
                    }
                    self.clearDataWindow?.close()
                    self.clearDataWindow = nil
                    self.presentAlert(
                        title: L10n.t("clearData.doneTitle"),
                        message: scope == .last24Hours
                            ? L10n.t("clearData.done.last24h")
                            : L10n.t("clearData.done.all")
                    )
                },
                onCancel: { [weak self] in
                    self?.clearDataWindow?.close()
                    self?.clearDataWindow = nil
                }
            )
        )
        window.center()
        self.clearDataWindow = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func selectTimezone(_ preset: ClockTimezonePreset) {
        settings.timezonePreset = preset
        hourlyChimeDetector.reset()
    }

    public func selectSecondaryTimezone(_ preset: ClockTimezonePreset) {
        settings.secondaryTimezonePreset = preset
    }

    public func selectMenuBarDisplayMode(_ mode: MenuBarDisplayMode) {
        settings.menuBarDisplayMode = mode
    }

    public func selectStandByWidgetMode(_ mode: StandByWidgetMode) {
        settings.standByWidgetMode = mode
    }

    public func cycleStandByWidgetMode() {
        let all = StandByWidgetMode.allCases
        if let idx = all.firstIndex(of: settings.standByWidgetMode) {
            settings.standByWidgetMode = all[(idx + 1) % all.count]
        }
    }

    public func toggleStandByBurnInShift() {
        settings.enableStandByBurnInShift.toggle()
    }

    public func selectAutoStandByIdle(_ idle: AutoStandByIdleMinutes) {
        settings.autoStandByIdleMinutes = idle
        configureIdleStandByMonitor()
    }

    public func toggleAutoStandByACOnly() {
        settings.autoStandByRequiresACPower.toggle()
        configureIdleStandByMonitor()
    }

    public func selectErgonomicBreak(_ interval: ErgonomicBreakInterval) {
        settings.ergonomicBreakInterval = interval
        ergonomicBreakGuard.reset()
    }

    public func setCustomHotKey(_ action: GlobalHotKeyAction, binding: HotKeyBinding) {
        guard binding.isValidGlobalShortcut else { return }
        settings.customHotKeys[action.persistenceKey] = binding
        registerGlobalHotKeys()
    }

    public func resetCustomHotKeys() {
        settings.customHotKeys = [:]
        registerGlobalHotKeys()
    }

    public func copyURLSchemeExample() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString("ohmyclock://focus?minutes=25", forType: .string)
        easterEggs.presentCustom(
            EasterEggEvent(
                id: "url.copied.\(Int(Date().timeIntervalSince1970))",
                kind: .milestone,
                symbolName: "link",
                title: L10n.t("urlScheme.title"),
                subtitle: "ohmyclock://focus?minutes=25"
            )
        )
        syncKeyHUDState()
    }

    /// Executes an `ohmyclock://` automation URL invoked from Shortcuts, Raycast, Alfred, or Terminal.
    public func handleURL(_ url: URL) {
        guard let command = URLCommandRouter.parse(url) else { return }
        switch command {
        case .focusStart(let minutes):
            startFocusTimer(minutes: minutes)
        case .focusPause:
            if focusTimer.phase == .running { focusTimer.pause() }
        case .focusResume:
            if focusTimer.phase == .paused { focusTimer.resume() }
        case .focusStop:
            stopFocusTimer()
        case .focusTogglePicker:
            toggleQuickFocusPicker()
        case .standBy(let state):
            switch state {
            case .on:
                if fullscreenWindow == nil { toggleFullscreenStandBy() }
            case .off:
                if fullscreenWindow != nil { toggleFullscreenStandBy() }
            case .toggle:
                toggleFullscreenStandBy()
            }
        case .privacy(let state):
            switch state {
            case .on: keyMonitor.setPrivacyPaused(true)
            case .off: keyMonitor.setPrivacyPaused(false)
            case .toggle: keyMonitor.togglePrivacyPause()
            }
            syncKeyHUDState()
        case .audioGlow(let state):
            switch state {
            case .on: setAudioGlowEnabled(true)
            case .off: setAudioGlowEnabled(false)
            case .toggle: toggleAudioGlow()
            }
        case .clockVisibility(let state):
            switch state {
            case .on: setVisible(true)
            case .off: setVisible(false)
            case .toggle: toggleVisibility()
            }
        case .setStyle(let style):
            selectStyle(style)
        case .setTheme(let theme):
            selectTheme(theme)
        case .setFontStyle(let fontStyle):
            selectFontStyle(fontStyle)
        case .openInsights:
            openTypingInsights()
        case .openSettings:
            openSettings()
        }
    }

    private func registerGlobalHotKeys() {
        hotKeyService.register(overrides: settings.customHotKeys) { [weak self] action in
            guard let self else { return }
            switch action {
            case .toggleClock:
                self.toggleVisibility()
            case .toggleKeyCastr:
                self.toggleKeyCastr()
            case .toggleFullscreenStandBy:
                self.toggleFullscreenStandBy()
            case .toggleQuickFocus:
                self.toggleQuickFocusPicker()
            case .togglePrivacyPause:
                self.togglePrivacyPause()
            }
        }
    }

    private func configureIdleStandByMonitor() {
        idleStandByMonitor.configure(
            threshold: settings.autoStandByIdleMinutes,
            requiresACPower: settings.autoStandByRequiresACPower,
            isStandByOpen: { [weak self] in self?.fullscreenWindow != nil },
            onAutoEnter: { [weak self] in
                guard let self, self.fullscreenWindow == nil else { return }
                self.toggleFullscreenStandBy()
            },
            onAutoExit: { [weak self] in
                guard let self, self.fullscreenWindow != nil else { return }
                self.toggleFullscreenStandBy()
            }
        )
    }

    public func selectHourlyChime(_ mode: HourlyChimeMode) {
        settings.hourlyChimeMode = mode
        hourlyChimeDetector.reset()
        if mode != .off {
            triggerHourlyPulseFeedback(playSound: mode == .subtleSound)
        }
    }

    public func togglePrivacyPause() {
        keyMonitor.togglePrivacyPause()
        syncKeyHUDState()
    }

    public func connectedDisplays() -> [DisplayDescriptor] {
        NSScreen.screens.compactMap { screen in
            guard let id = Self.displayID(for: screen) else { return nil }
            return DisplayDescriptor(id: id, name: screen.localizedName)
        }
    }

    public func selectClockDisplay(_ displayID: UInt32?) {
        settings.preferredClockDisplayID = displayID
        if settings.dockedCorner == nil {
            settings.dock(to: .topRight)
        }
        updateClockGeometry(animated: true)
    }

    public func selectStandByDisplay(_ displayID: UInt32?) {
        settings.preferredStandByDisplayID = displayID
        if fullscreenWindow != nil {
            toggleFullscreenStandBy()
            toggleFullscreenStandBy()
        }
    }

    private static func displayID(for screen: NSScreen) -> UInt32? {
        guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return num.uint32Value
    }

    private func screen(for displayID: UInt32?) -> NSScreen? {
        guard let displayID else { return nil }
        return NSScreen.screens.first { Self.displayID(for: $0) == displayID }
    }

    private func triggerHourlyPulseFeedback(playSound: Bool) {
        hourlyPulseTask?.cancel()
        settings.isHourlyPulseActive = true
        if playSound {
            NSSound(named: NSSound.Name("Tink"))?.play()
        }
        hourlyPulseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            guard !Task.isCancelled else { return }
            self?.settings.isHourlyPulseActive = false
        }
    }

    public func toggleFullscreenStandBy() {
        if let fullscreenWindow {
            fullscreenWindow.orderOut(nil)
            fullscreenWindow.close()
            self.fullscreenWindow = nil
            sleepGuard.endPreventingSleep()
            idleStandByMonitor.notifyStandByClosedManually()
            return
        }

        let targetScreen = screen(for: settings.preferredStandByDisplayID)
            ?? activeClockScreen()
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let screenFrame = targetScreen?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        let window = FullscreenStandByWindow(
            contentRect: screenFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .screenSaver
        window.isOpaque = true
        window.backgroundColor = .black
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.onEscapePressed = { [weak self] in
            self?.toggleFullscreenStandBy()
        }
        window.onOptionMiddleClick = { [weak self] in
            self?.handleOptionMiddleClickOnClock()
        }
        window.contentView = NSHostingView(
            rootView: FullscreenStandByView(
                settings: settings,
                focusTimer: focusTimer,
                metrics: keyMonitor.metrics,
                audioMonitor: audioMonitor,
                onToggleStyle: { [weak self] in self?.toggleStyle() },
                onCycleWidgetMode: { [weak self] in self?.cycleStandByWidgetMode() },
                onExit: { [weak self] in self?.toggleFullscreenStandBy() }
            )
        )
        window.setFrame(screenFrame, display: true)

        self.fullscreenWindow = window
        sleepGuard.beginPreventingSleep()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func copyReportCardPNG(summary: TypingInsightsSummary, dateTitle: String) {
        guard let pngData = TypingReportCardRenderer.renderPNGData(
            summary: summary,
            dateTitle: dateTitle,
            customKeymap: settings.customKeymap
        ) else {
            return
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setData(pngData, forType: .png)
        easterEggs.presentCustom(
            EasterEggEvent(
                id: "report.copied.\(Int(Date().timeIntervalSince1970))",
                kind: .milestone,
                symbolName: "doc.on.clipboard.fill",
                title: L10n.t("action.shareReportCard"),
                subtitle: L10n.t("insights.report.copied")
            )
        )
        syncKeyHUDState()
    }

    public func saveReportCardPNG(summary: TypingInsightsSummary, dateTitle: String) {
        guard let pngData = TypingReportCardRenderer.renderPNGData(
            summary: summary,
            dateTitle: dateTitle,
            customKeymap: settings.customKeymap
        ) else {
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        let savePanel = NSSavePanel()
        savePanel.title = L10n.t("action.saveReportCard")
        savePanel.allowedContentTypes = [.png]
        savePanel.nameFieldStringValue = "ohmyclock-report-\(TypingStatsArchive.dateKey(for: Date())).png"
        savePanel.canCreateDirectories = true

        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            try pngData.write(to: url, options: .atomic)
            presentAlert(title: L10n.t("alert.saveSuccess.title"), message: L10n.tf("alert.saveReport.message", url.path))
        } catch {
            presentAlert(title: L10n.t("alert.saveFailed.title"), message: error.localizedDescription, style: .warning)
        }
    }

    public func toggleKeyCastr() {
        settings.enableKeyCastr.toggle()
        syncKeyMonitorConfiguration()
        updateHUDGeometry(animated: true)
        if settings.enableKeyCastr && !keyMonitor.isGlobalCaptureReady {
            openPermissionOnboarding()
        }
    }

    public func selectKeyCastrMode(_ mode: KeyCastrMode) {
        settings.keyCastrMode = mode
        syncKeyMonitorConfiguration()
    }

    public func toggleTypingMetrics() {
        settings.showTypingMetrics.toggle()
        syncKeyMonitorConfiguration()
        updateHUDGeometry(animated: true)
        if settings.showTypingMetrics && !keyMonitor.isGlobalCaptureReady {
            openPermissionOnboarding()
        }
    }

    public func toggleEasterEggs() {
        settings.enableEasterEggs.toggle()
        if !settings.enableEasterEggs {
            easterEggs.dismiss()
        }
        updateHUDGeometry(animated: true)
        syncKeyHUDState()
    }

    public func previewEasterEgg() {
        if !settings.enableEasterEggs {
            settings.enableEasterEggs = true
            updateHUDGeometry(animated: false)
        }
        easterEggs.triggerPreview()
        syncKeyHUDState()
    }

    private func startIconicTimeEasterEggTimer() {
        iconicTimeTimer?.invalidate()
        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let now = Date()
                let snapshot = TimeSnapshot(date: now, calendar: self.settings.timezonePreset.calendar)

                if self.hourlyChimeDetector.shouldTrigger(snapshot: snapshot, mode: self.settings.hourlyChimeMode) {
                    self.triggerHourlyPulseFeedback(playSound: self.settings.hourlyChimeMode == .subtleSound)
                    if self.settings.enableEasterEggs {
                        self.easterEggs.presentCustom(
                            EasterEggEvent(
                                id: "chime.\(snapshot.hour24)",
                                kind: .iconicTime,
                                symbolName: "bell.badge.fill",
                                title: L10n.tf("egg.hourlyChime.title", snapshot.hour24),
                                subtitle: L10n.t("egg.hourlyChime.subtitle")
                            ),
                            now: now
                        )
                    }
                }

                if self.settings.enableEasterEggs {
                    self.easterEggs.evaluateTime(
                        snapshot: snapshot,
                        isActivelyTyping: self.keyMonitor.metrics.isActivelyTyping,
                        enabled: true,
                        now: now
                    )
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        iconicTimeTimer = timer
    }

    // MARK: - Unified Storage, Import & Export

    public func openDataFolder() {
        try? settings.storagePaths.ensureDirectoryExists()
        settings.persist()
        keyMonitor.metrics.saveNow()
        NSWorkspace.shared.open(settings.storagePaths.baseDirectory)
    }

    public func exportFullJSON() {
        NSApp.activate(ignoringOtherApps: true)
        let savePanel = NSSavePanel()
        savePanel.title = L10n.t("alert.exportJSON.title")
        savePanel.allowedContentTypes = [.json]
        savePanel.nameFieldStringValue = "ohmyclock-backup-\(TypingStatsArchive.dateKey(for: Date())).json"
        savePanel.canCreateDirectories = true

        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            let data = try keyMonitor.metrics.exportBackupJSON(settings: settings.makeSnapshot())
            try data.write(to: url, options: .atomic)
            presentAlert(
                title: L10n.t("alert.exportJSON.successTitle"),
                message: L10n.tf("alert.exportJSON.successMessage", url.path)
            )
        } catch {
            presentAlert(
                title: L10n.t("alert.exportFailed.title"),
                message: error.localizedDescription,
                style: .warning
            )
        }
    }

    public func exportDailyCSV() {
        NSApp.activate(ignoringOtherApps: true)
        let savePanel = NSSavePanel()
        savePanel.title = L10n.t("alert.exportCSV.title")
        savePanel.allowedContentTypes = [.commaSeparatedText]
        savePanel.nameFieldStringValue = "ohmyclock-daily-\(TypingStatsArchive.dateKey(for: Date())).csv"
        savePanel.canCreateDirectories = true

        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            let data = keyMonitor.metrics.exportDailyCSVData()
            try data.write(to: url, options: .atomic)
            presentAlert(
                title: L10n.t("alert.exportCSV.successTitle"),
                message: L10n.tf("alert.exportCSV.successMessage", url.path)
            )
        } catch {
            presentAlert(
                title: L10n.t("alert.exportFailed.title"),
                message: error.localizedDescription,
                style: .warning
            )
        }
    }

    public func importBackupJSON() {
        NSApp.activate(ignoringOtherApps: true)
        let openPanel = NSOpenPanel()
        openPanel.title = L10n.t("alert.import.title")
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false

        guard openPanel.runModal() == .OK, let url = openPanel.url else { return }

        let modeAlert = NSAlert()
        modeAlert.messageText = L10n.t("alert.import.modeTitle")
        modeAlert.informativeText = L10n.t("alert.import.modeMessage")
        modeAlert.addButton(withTitle: L10n.t("alert.import.merge"))
        modeAlert.addButton(withTitle: L10n.t("alert.import.replace"))
        modeAlert.addButton(withTitle: L10n.t("action.cancel"))

        let response = modeAlert.runModal()
        let mode: DataImportMode
        switch response {
        case .alertFirstButtonReturn:
            mode = .merge
        case .alertSecondButtonReturn:
            mode = .replace
        default:
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let importedSettings = try keyMonitor.metrics.importBackupJSON(data, mode: mode)
            if mode == .replace, let importedSettings {
                settings.applySnapshot(importedSettings)
                applyWindowLevel()
                updateClockGeometry(animated: true)
                updateHUDGeometry(animated: true)
                syncKeyMonitorConfiguration()
                audioMonitor.configure(enabled: settings.enableAudioGlow)
                configureGhostMode()
            }
            let verb = mode == .merge ? L10n.t("alert.import.verbMerged") : L10n.t("alert.import.verbReplaced")
            presentAlert(
                title: L10n.t("alert.import.successTitle"),
                message: L10n.tf(
                    "alert.import.successMessage",
                    verb,
                    keyMonitor.metrics.lifetimeKeystrokes,
                    keyMonitor.metrics.lifetimeActiveDays
                )
            )
        } catch {
            presentAlert(
                title: L10n.t("alert.import.failedTitle"),
                message: L10n.tf("alert.import.failedMessage", error.localizedDescription),
                style: .warning
            )
        }
    }

    private func presentAlert(title: String, message: String, style: NSAlert.Style = .informational) {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: L10n.t("action.ok"))
        alert.runModal()
    }

    // MARK: - Standalone KeyCastr / Typing HUD Management

    private func syncKeyMonitorConfiguration() {
        keyMonitor.configure(
            keyCastrEnabled: settings.enableKeyCastr,
            keyCastrMode: settings.keyCastrMode,
            metricsEnabled: settings.showTypingMetrics
        )
        syncKeyHUDState()
    }

    private func setupKeyHUDPanel() {
        let initial = computeInitialHUDLayout()
        let hudFrame = initial.frame
        let hudPanel = KeystrokeHUDPanel(contentRect: hudFrame)
        hudPanel.delegate = self
        hudPanel.onDoubleClick = { [weak self] in
            self?.openTypingInsights()
        }
        hudPanel.onDragFinished = { [weak self] in
            self?.finishHUDDrag()
        }

        lastHUDHorizontalAlignment = initial.horizontalAlignment
        lastHUDKeyOnTop = initial.keyOnTop

        let hudView = KeystrokeHUDView(
            settings: settings,
            keyMonitor: keyMonitor,
            easterEggs: easterEggs,
            actions: actions,
            horizontalAlignment: initial.horizontalAlignment,
            showKeystrokeOnTop: initial.keyOnTop
        )
        let hosting = NSHostingView(rootView: hudView)
        hosting.frame = NSRect(origin: .zero, size: hudFrame.size)
        hosting.autoresizingMask = [.width, .height]
        Self.configureTransparentLayer(for: hosting)
        hudPanel.contentView = hosting

        self.keyHUDPanel = hudPanel
        self.keyHUDHostingView = hosting
    }

    private func computeInitialHUDLayout() -> (frame: CGRect, horizontalAlignment: HorizontalAlignment, keyOnTop: Bool) {
        let targetSize = settings.currentHUDWindowSize
        if settings.hudAttachedToClock, let clockPanel = panel {
            let screen = clockPanel.screen ?? activeClockScreen() ?? NSScreen.main ?? NSScreen.screens.first
            let visibleFrame = screen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            let layout = HUDClockAlignment.attachedHUDLayout(
                hudSize: targetSize,
                clockFrame: clockPanel.frame,
                in: visibleFrame,
                alignment: settings.hudClockAlignment
            )
            return (layout.frame, settings.hudClockAlignment.swiftUIAlignment, layout.placeAbove)
        }

        let visibleFrame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        let frame: CGRect
        if let corner = settings.hudCorner {
            frame = corner.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
        } else if let customOrigin = settings.hudCustomOrigin {
            let proposed = CGRect(origin: customOrigin, size: targetSize)
            let screen = NSScreen.screens.first { $0.frame.intersects(proposed) } ?? NSScreen.main ?? NSScreen.screens.first
            let bounds = screen?.visibleFrame ?? visibleFrame
            frame = ScreenCorner.resizedFrame(from: proposed, to: targetSize, clampedTo: bounds, margin: 12)
        } else {
            frame = ScreenCorner.bottomLeft.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
        }

        let (hAlign, keyOnTop) = hudContentAlignment(for: frame)
        return (frame, hAlign, keyOnTop)
    }

    private func updateHUDGeometry(animated: Bool) {
        guard let keyHUDPanel else { return }
        if settings.hudAttachedToClock, let panel {
            syncAttachedHUD(to: panel.frame, on: panel.screen ?? activeClockScreen(), animated: animated)
            return
        }

        let targetSize = settings.currentHUDWindowSize
        let visibleFrame = (keyHUDPanel.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        let targetFrame: CGRect
        if let corner = settings.hudCorner {
            targetFrame = corner.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
        } else {
            targetFrame = ScreenCorner.resizedFrame(
                from: keyHUDPanel.frame,
                to: targetSize,
                clampedTo: visibleFrame,
                margin: 12
            )
            settings.hudCustomOrigin = targetFrame.origin
        }

        let (hAlign, keyOnTop) = hudContentAlignment(for: targetFrame)
        updateHUDRootAlignment(horizontal: hAlign, keyOnTop: keyOnTop)
        setHUDFrame(targetFrame, animated: animated)
    }

    private func syncAttachedHUDDuringClockDrag() {
        guard settings.hudAttachedToClock, let panel else { return }
        let targetScreen = panel.screen
            ?? NSScreen.screens.first { $0.frame.intersects(panel.frame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        syncAttachedHUD(to: panel.frame, on: targetScreen, animated: false)
    }

    private func syncAttachedHUD(to clockFrame: CGRect, on targetScreen: NSScreen?, animated: Bool) {
        guard keyHUDPanel != nil else { return }
        let visibleFrame = (targetScreen ?? activeClockScreen() ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let targetSize = settings.currentHUDWindowSize
        let layout = HUDClockAlignment.attachedHUDLayout(
            hudSize: targetSize,
            clockFrame: clockFrame,
            in: visibleFrame,
            alignment: settings.hudClockAlignment
        )
        updateHUDRootAlignment(
            horizontal: settings.hudClockAlignment.swiftUIAlignment,
            keyOnTop: layout.placeAbove
        )
        setHUDFrame(layout.frame, animated: animated)
    }

    private func setHUDFrame(_ targetFrame: CGRect, animated: Bool) {
        guard let keyHUDPanel else { return }
        isProgrammaticHUDUpdate = true

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.20
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                keyHUDPanel.animator().setFrame(targetFrame, display: true)
            } completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self else { return }
                    self.isProgrammaticHUDUpdate = false
                    self.keyHUDPanel?.invalidateShadow()
                }
            }
        } else {
            keyHUDPanel.setFrame(targetFrame, display: true)
            isProgrammaticHUDUpdate = false
            keyHUDPanel.invalidateShadow()
        }
    }

    private func hudContentAlignment(for frame: CGRect) -> (HorizontalAlignment, Bool) {
        let visibleFrame = (keyHUDPanel?.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let hAlign: HorizontalAlignment = frame.midX >= visibleFrame.midX ? .trailing : .leading
        // Place ephemeral keystroke pill above KPM pill when on bottom half, below KPM pill when on top half
        let keyOnTop = frame.midY < visibleFrame.midY
        return (hAlign, keyOnTop)
    }

    private func updateHUDRootAlignment(for frame: CGRect) {
        let (hAlign, keyOnTop) = hudContentAlignment(for: frame)
        updateHUDRootAlignment(horizontal: hAlign, keyOnTop: keyOnTop)
    }

    private func updateHUDRootAlignment(horizontal hAlign: HorizontalAlignment, keyOnTop: Bool) {
        guard let keyHUDHostingView else { return }
        guard hAlign != lastHUDHorizontalAlignment || keyOnTop != lastHUDKeyOnTop else { return }
        lastHUDHorizontalAlignment = hAlign
        lastHUDKeyOnTop = keyOnTop
        keyHUDHostingView.rootView = KeystrokeHUDView(
            settings: settings,
            keyMonitor: keyMonitor,
            easterEggs: easterEggs,
            actions: actions,
            horizontalAlignment: hAlign,
            showKeystrokeOnTop: keyOnTop
        )
    }

    private func syncKeyHUDState() {
        guard let keyHUDPanel else { return }
        let notPaused = !keyMonitor.isPrivacyPaused
        let shouldShowMetrics = notPaused && settings.showTypingMetrics
        let shouldShowKeystroke = notPaused && settings.enableKeyCastr && keyMonitor.displayState.isVisible
        let shouldShowEasterEgg = settings.enableEasterEggs && easterEggs.isVisible

        if shouldShowMetrics || shouldShowKeystroke || shouldShowEasterEgg {
            // Draggable when KPM pill is shown (unless Ghost Mode is actively hiding it);
            // pure click-through when only ephemeral KeyCastr/EasterEgg is active.
            keyHUDPanel.ignoresMouseEvents = !shouldShowMetrics || ghostController.isHUDGhosting
            keyHUDPanel.level = settings.isAlwaysOnTop ? .floating : .normal
            keyHUDPanel.orderFrontRegardless()
            refreshHUDShadow()
        } else {
            // Completely remove window when no pill is visible so zero invisible chrome remains.
            keyHUDPanel.ignoresMouseEvents = true
            keyHUDPanel.orderOut(nil)
        }
    }

    private func refreshHUDShadow() {
        keyHUDPanel?.invalidateShadow()
        hudShadowRefreshTask?.cancel()
        hudShadowRefreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 60_000_000)
            guard !Task.isCancelled else { return }
            self?.keyHUDPanel?.invalidateShadow()
            try? await Task.sleep(nanoseconds: 220_000_000)
            guard !Task.isCancelled else { return }
            self?.keyHUDPanel?.invalidateShadow()
        }
    }

    // MARK: - Clock Window Lifecycle & Positioning

    private func showClockWindow() {
        guard let panel else { return }
        applyWindowLevel()
        panel.orderFrontRegardless()
        panel.invalidateShadow()
    }

    private func applyWindowLevel() {
        let level: NSWindow.Level = settings.isAlwaysOnTop ? .floating : .normal
        panel?.level = level
        keyHUDPanel?.level = level
    }

    private func activeClockScreen() -> NSScreen? {
        screen(for: settings.preferredClockDisplayID) ?? panel?.screen ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func computeInitialClockFrame() -> CGRect {
        let targetSize = settings.currentWindowSize
        let preferred = screen(for: settings.preferredClockDisplayID) ?? NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = preferred?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        if let corner = settings.dockedCorner {
            return corner.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
        }

        if let customOrigin = settings.customOrigin {
            let proposed = CGRect(origin: customOrigin, size: targetSize)
            let screen = NSScreen.screens.first { $0.frame.intersects(proposed) } ?? NSScreen.main ?? NSScreen.screens.first
            let bounds = screen?.visibleFrame ?? visibleFrame
            return ScreenCorner.resizedFrame(from: proposed, to: targetSize, clampedTo: bounds, margin: 12)
        }

        return ScreenCorner.topRight.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
    }

    private func updateClockGeometry(animated: Bool) {
        guard let panel else { return }
        let targetSize = settings.currentWindowSize
        let visibleFrame = activeClockScreen()?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        let targetFrame: CGRect
        if let corner = settings.dockedCorner {
            targetFrame = corner.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
        } else {
            targetFrame = ScreenCorner.resizedFrame(
                from: panel.frame,
                to: targetSize,
                clampedTo: visibleFrame,
                margin: 12
            )
            settings.customOrigin = targetFrame.origin
        }

        setClockFrame(targetFrame, animated: animated)
    }

    private func setClockFrame(_ targetFrame: CGRect, animated: Bool) {
        guard let panel else { return }
        isProgrammaticClockUpdate = true

        if animated {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                panel.animator().setFrame(targetFrame, display: true)
            } completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self else { return }
                    self.isProgrammaticClockUpdate = false
                    self.panel?.invalidateShadow()
                }
            }
        } else {
            panel.setFrame(targetFrame, display: true)
            isProgrammaticClockUpdate = false
            panel.invalidateShadow()
        }

        if settings.hudAttachedToClock {
            let targetScreen = NSScreen.screens.first { $0.frame.intersects(targetFrame) } ?? activeClockScreen()
            syncAttachedHUD(to: targetFrame, on: targetScreen, animated: animated)
        }
    }

    private static func configureTransparentLayer(for view: NSView) {
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.isOpaque = false
    }

    // MARK: - Independent Drag & Magnetic Corner Snapping

    private func installEventObservers() {
        screenParamsObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.updateClockGeometry(animated: true)
                self?.updateHUDGeometry(animated: true)
            }
        }

        // Fallback for inactive background middle-clicks strictly inside the floating clock bounds
        // (macOS does not always route `.otherMouseDown` directly to an inactive `.nonactivatingPanel`).
        inactiveClockMiddleClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .otherMouseDown) { [weak self] event in
            let button = event.buttonNumber
            let flags = event.modifierFlags
            let mouseLoc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                guard let self,
                      button == OptionMiddleClickTrigger.middleButtonNumber,
                      let panel = self.panel,
                      panel.isVisible,
                      panel.frame.contains(mouseLoc) else { return }
                let masked = flags.intersection([.command, .control, .shift, .option])
                let cgFlags = CGEventSource.flagsState(.combinedSessionState)
                let optionDown = masked.contains(.option) || cgFlags.contains(.maskAlternate)
                let otherModsDown = masked.contains(.command)
                    || masked.contains(.control)
                    || masked.contains(.shift)
                    || cgFlags.contains(.maskCommand)
                    || cgFlags.contains(.maskControl)
                    || cgFlags.contains(.maskShift)
                guard optionDown && !otherModsDown else { return }
                self.handleOptionMiddleClickOnClock()
            }
        }
    }

    private func handleOptionMiddleClickOnClock() {
        guard optionMiddleClickTrigger.shouldTrigger(
            buttonNumber: OptionMiddleClickTrigger.middleButtonNumber,
            optionPressed: true,
            otherModifiersPressed: false,
            timestamp: ProcessInfo.processInfo.systemUptime
        ) else {
            return
        }
        toggleFullscreenStandBy()
    }

    private func isOptionKeyBypassActive() -> Bool {
        NSEvent.modifierFlags.contains(.option)
            || CGEventSource.flagsState(.combinedSessionState).contains(.maskAlternate)
    }

    private func finishClockDrag() {
        guard let panel, !isProgrammaticClockUpdate else { return }
        let bypassSnap = isOptionKeyBypassActive()
        let targetScreen = panel.screen
            ?? NSScreen.screens.first { $0.frame.intersects(panel.frame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let visibleFrame = targetScreen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        if settings.preferredClockDisplayID != nil,
           let targetScreen,
           let droppedDisplayID = Self.displayID(for: targetScreen),
           droppedDisplayID != settings.preferredClockDisplayID {
            settings.preferredClockDisplayID = droppedDisplayID
        }

        if !bypassSnap,
           let snappedCorner = ScreenCorner.nearestSnapCorner(
            for: panel.frame,
            in: visibleFrame,
            margin: cornerMargin,
            snapThreshold: magneticSnapThreshold
        ) {
            settings.dock(to: snappedCorner)
            let snappedFrame = snappedCorner.frame(for: panel.frame.size, in: visibleFrame, margin: cornerMargin)
            setClockFrame(snappedFrame, animated: true)
        } else {
            let clampedFrame = ScreenCorner.resizedFrame(
                from: panel.frame,
                to: panel.frame.size,
                clampedTo: visibleFrame,
                margin: 8
            )
            settings.dockedCorner = nil
            settings.customOrigin = clampedFrame.origin
            setClockFrame(clampedFrame, animated: false)
        }
    }

    private func finishHUDDrag() {
        guard let keyHUDPanel, !isProgrammaticHUDUpdate else { return }
        let bypassSnap = isOptionKeyBypassActive()
        let hudFrame = keyHUDPanel.frame

        // Compute the visible KPM capsule's real screen anchor inside the HUD window
        let pillHeight: CGFloat = 34
        let pillYRange: ClosedRange<CGFloat> = lastHUDKeyOnTop
            ? (hudFrame.minY...(hudFrame.minY + pillHeight))
            : ((hudFrame.maxY - pillHeight)...hudFrame.maxY)
        let pillCenterX: CGFloat = switch lastHUDHorizontalAlignment {
        case .leading: hudFrame.minX + 82
        case .trailing: hudFrame.maxX - 82
        default: hudFrame.midX
        }

        // Magnetic MagSafe-style snap onto the clock panel when dropped near its top or bottom edge
        if !bypassSnap,
           let clockPanel = panel,
           settings.isClockVisible,
           let snappedAlignment = HUDClockAlignment.magneticSnapAlignment(
            pillCenterX: pillCenterX,
            pillYRange: pillYRange,
            clockFrame: clockPanel.frame
        ) {
            settings.attachHUDToClock(alignment: snappedAlignment)
            let clockScreen = clockPanel.screen
                ?? NSScreen.screens.first { $0.frame.intersects(clockPanel.frame) }
                ?? activeClockScreen()
            syncAttachedHUD(to: clockPanel.frame, on: clockScreen, animated: true)
            return
        }

        // User dragged the HUD away from the clock -> detach cleanly
        if settings.hudAttachedToClock {
            settings.hudAttachedToClock = false
        }

        let targetScreen = keyHUDPanel.screen
            ?? NSScreen.screens.first { $0.frame.intersects(hudFrame) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        let visibleFrame = targetScreen?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        if !bypassSnap,
           let snappedCorner = ScreenCorner.nearestSnapCorner(
            for: hudFrame,
            in: visibleFrame,
            margin: cornerMargin,
            snapThreshold: magneticSnapThreshold
        ) {
            settings.dockHUD(to: snappedCorner)
            let snappedFrame = snappedCorner.frame(for: hudFrame.size, in: visibleFrame, margin: cornerMargin)
            updateHUDRootAlignment(for: snappedFrame)
            setHUDFrame(snappedFrame, animated: true)
        } else {
            let clampedFrame = ScreenCorner.resizedFrame(
                from: hudFrame,
                to: hudFrame.size,
                clampedTo: visibleFrame,
                margin: 8
            )
            settings.hudCorner = nil
            settings.hudCustomOrigin = clampedFrame.origin
            updateHUDRootAlignment(for: clampedFrame)
            setHUDFrame(clampedFrame, animated: false)
        }
    }

    public func tearDown() {
        hudShadowRefreshTask?.cancel()
        hudShadowRefreshTask = nil
        hourlyPulseTask?.cancel()
        hourlyPulseTask = nil
        iconicTimeTimer?.invalidate()
        iconicTimeTimer = nil
        hotKeyService.unregister()
        ghostController.stop()
        idleStandByMonitor.stop()
        sleepGuard.endPreventingSleep()
        focusTimer.stop()
        audioMonitor.stop()
        easterEggs.dismiss()
        settings.persist()
        keyMonitor.stop()
        closeQuickFocusPicker()
        closeFocusCompletionReport()
        fullscreenWindow?.close()
        fullscreenWindow = nil
        customKeymapWindow?.close()
        customKeymapWindow = nil
        clearDataWindow?.close()
        clearDataWindow = nil
        if let screenParamsObserver {
            NotificationCenter.default.removeObserver(screenParamsObserver)
            self.screenParamsObserver = nil
        }
        if let inactiveClockMiddleClickMonitor {
            NSEvent.removeMonitor(inactiveClockMiddleClickMonitor)
            self.inactiveClockMiddleClickMonitor = nil
        }
        settingsWindow?.close()
        settingsWindow = nil
        onboardingWindow?.close()
        onboardingWindow = nil
        insightsWindow?.close()
        insightsWindow = nil
        keyHUDPanel?.orderOut(nil)
        keyHUDPanel?.close()
        keyHUDPanel = nil
        keyHUDHostingView = nil
        panel?.orderOut(nil)
        panel?.close()
        panel = nil
        hostingView = nil
    }
}
