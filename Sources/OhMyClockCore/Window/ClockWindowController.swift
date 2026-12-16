import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Borderless, non-activating floating panel that stays above other windows without stealing focus.
@MainActor
public final class FloatingClockPanel: NSPanel {
    public init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isFloatingPanel = true
        becomesKeyOnlyIfNeeded = true
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        isMovableByWindowBackground = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    }

    public override var canBecomeKey: Bool { false }
    public override var canBecomeMain: Bool { false }
}

/// Manages two completely independent floating panels:
/// 1. The pure focused StandBy clock panel.
/// 2. The standalone KeyCastr + Typing Metrics (KPM / WPM) floating HUD panel.
@MainActor
public final class ClockWindowController: NSObject, NSWindowDelegate {
    public let settings: ClockSettings
    public let keyMonitor: KeyMonitorService
    public let easterEggs: EasterEggEngine

    private var panel: FloatingClockPanel?
    private var hostingView: NSHostingView<ClockRootView>?
    private var keyHUDPanel: KeystrokeHUDPanel?
    private var keyHUDHostingView: NSHostingView<KeystrokeHUDView>?
    private var settingsWindow: NSWindow?
    private var onboardingWindow: NSWindow?
    private var insightsWindow: NSWindow?

    private var isProgrammaticClockUpdate = false
    private var isProgrammaticHUDUpdate = false
    private var hasPendingClockDrag = false
    private var hasPendingHUDDrag = false
    private var hudShadowRefreshTask: Task<Void, Never>?
    private var iconicTimeTimer: Timer?
    private var mouseUpMonitor: Any?
    private var screenParamsObserver: NSObjectProtocol?

    public let cornerMargin: CGFloat = 20
    public let magneticSnapThreshold: CGFloat = 64

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService = KeyMonitorService(),
        easterEggs: EasterEggEngine = EasterEggEngine()
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
        self.easterEggs = easterEggs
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
        onSelectSize: { [weak self] size in
            self?.selectSize(size)
        },
        onSelectScale: { [weak self] scale in
            self?.selectScale(scale)
        },
        onSelectTheme: { [weak self] theme in
            self?.selectTheme(theme)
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
            self?.keyMonitor.metrics.reset()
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

        let rootView = ClockRootView(settings: settings, keyMonitor: keyMonitor, actions: actions)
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

        keyMonitor.onDisplayStateChanged = { [weak self] in
            self?.syncKeyHUDState()
        }
        keyMonitor.onKeystrokeRecorded = { [weak self] kpm, todayTotal, isActive in
            guard let self else { return }
            self.easterEggs.evaluateTyping(
                currentKPM: kpm,
                todayKeystrokes: todayTotal,
                isActivelyTyping: isActive,
                enabled: self.settings.enableEasterEggs
            )
        }
        easterEggs.onVisibilityChanged = { [weak self] in
            self?.syncKeyHUDState()
        }
        startIconicTimeEasterEggTimer()
        syncKeyMonitorConfiguration()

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
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 720),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "ohmyclock · 打字数据洞察"
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: 840, height: 620)
        window.contentView = NSHostingView(
            rootView: TypingInsightsView(
                metrics: keyMonitor.metrics,
                onExportJSON: { [weak self] in self?.exportFullJSON() },
                onExportCSV: { [weak self] in self?.exportDailyCSV() },
                onImportData: { [weak self] in self?.importBackupJSON() }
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
            contentRect: NSRect(x: 0, y: 0, width: 374, height: 650),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "ohmyclock 偏好设置"
        window.isReleasedWhenClosed = false
        window.level = .floating
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentView = NSHostingView(
            rootView: ClockSettingsView(settings: settings, keyMonitor: keyMonitor, actions: actions)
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

    public func toggle24HourFormat() {
        settings.uses24HourFormat.toggle()
    }

    public func toggleSeconds() {
        settings.showSeconds.toggle()
        if settings.style == .digital {
            updateClockGeometry(animated: true)
        }
    }

    public func toggleDate() {
        let hadMetadata = settings.hasMetadataLine
        settings.showDate.toggle()
        if settings.style == .digital && hadMetadata != settings.hasMetadataLine {
            updateClockGeometry(animated: true)
        }
    }

    public func toggleWeekday() {
        let hadMetadata = settings.hasMetadataLine
        settings.showWeekday.toggle()
        if settings.style == .digital && hadMetadata != settings.hasMetadataLine {
            updateClockGeometry(animated: true)
        }
    }

    public func toggleSmoothSecondHand() {
        settings.smoothSecondHand.toggle()
    }

    public func selectOpacity(_ opacity: Double) {
        settings.windowOpacity = min(max(opacity, 0.5), 1.0)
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
        let timer = Timer(timeInterval: 15.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.settings.enableEasterEggs else { return }
                let now = Date()
                self.easterEggs.evaluateTime(
                    snapshot: TimeSnapshot(date: now),
                    isActivelyTyping: self.keyMonitor.metrics.isActivelyTyping,
                    enabled: true,
                    now: now
                )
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
        savePanel.title = "导出 ohmyclock 完整数据（JSON）"
        savePanel.allowedContentTypes = [.json]
        savePanel.nameFieldStringValue = "ohmyclock-backup-\(TypingStatsArchive.dateKey(for: Date())).json"
        savePanel.canCreateDirectories = true

        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            let data = try keyMonitor.metrics.exportBackupJSON(settings: settings.makeSnapshot())
            try data.write(to: url, options: .atomic)
            presentAlert(
                title: "导出成功",
                message: "已导出完整打字统计与偏好设置至：\n\(url.path)"
            )
        } catch {
            presentAlert(
                title: "导出失败",
                message: error.localizedDescription,
                style: .warning
            )
        }
    }

    public func exportDailyCSV() {
        NSApp.activate(ignoringOtherApps: true)
        let savePanel = NSSavePanel()
        savePanel.title = "导出每日打字汇总（CSV）"
        savePanel.allowedContentTypes = [.commaSeparatedText]
        savePanel.nameFieldStringValue = "ohmyclock-daily-\(TypingStatsArchive.dateKey(for: Date())).csv"
        savePanel.canCreateDirectories = true

        guard savePanel.runModal() == .OK, let url = savePanel.url else { return }
        do {
            let data = keyMonitor.metrics.exportDailyCSVData()
            try data.write(to: url, options: .atomic)
            presentAlert(
                title: "CSV 导出成功",
                message: "已导出每日打字汇总表格至：\n\(url.path)"
            )
        } catch {
            presentAlert(
                title: "导出失败",
                message: error.localizedDescription,
                style: .warning
            )
        }
    }

    public func importBackupJSON() {
        NSApp.activate(ignoringOtherApps: true)
        let openPanel = NSOpenPanel()
        openPanel.title = "导入 ohmyclock 数据（JSON）"
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false

        guard openPanel.runModal() == .OK, let url = openPanel.url else { return }

        let modeAlert = NSAlert()
        modeAlert.messageText = "选择导入方式"
        modeAlert.informativeText = "「合并导入」会将导入文件中的历史记录与本机现有打字数据累加合并；「覆盖导入」会用备份文件完全替换本机数据。"
        modeAlert.addButton(withTitle: "合并导入（推荐）")
        modeAlert.addButton(withTitle: "覆盖导入")
        modeAlert.addButton(withTitle: "取消")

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
            }
            presentAlert(
                title: "导入成功",
                message: "已\(mode == .merge ? "合并" : "覆盖")导入打字数据。当前累计 \(keyMonitor.metrics.lifetimeKeystrokes) 次击键，共 \(keyMonitor.metrics.lifetimeActiveDays) 个活跃日。"
            )
        } catch {
            presentAlert(
                title: "导入失败",
                message: "无法解析该 JSON 文件：\(error.localizedDescription)",
                style: .warning
            )
        }
    }

    private func presentAlert(title: String, message: String, style: NSAlert.Style = .informational) {
        let alert = NSAlert()
        alert.alertStyle = style
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "好")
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
        let hudFrame = computeInitialHUDFrame()
        let hudPanel = KeystrokeHUDPanel(contentRect: hudFrame)
        hudPanel.delegate = self

        let (hAlign, keyOnTop) = hudContentAlignment(for: hudFrame)
        let hudView = KeystrokeHUDView(
            settings: settings,
            keyMonitor: keyMonitor,
            easterEggs: easterEggs,
            actions: actions,
            horizontalAlignment: hAlign,
            showKeystrokeOnTop: keyOnTop
        )
        let hosting = NSHostingView(rootView: hudView)
        hosting.frame = NSRect(origin: .zero, size: hudFrame.size)
        hosting.autoresizingMask = [.width, .height]
        Self.configureTransparentLayer(for: hosting)
        hudPanel.contentView = hosting

        self.keyHUDPanel = hudPanel
        self.keyHUDHostingView = hosting
    }

    private func computeInitialHUDFrame() -> CGRect {
        let targetSize = settings.currentHUDWindowSize
        let visibleFrame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

        if let corner = settings.hudCorner {
            return corner.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
        }

        if let customOrigin = settings.hudCustomOrigin {
            let proposed = CGRect(origin: customOrigin, size: targetSize)
            let screen = NSScreen.screens.first { $0.frame.intersects(proposed) } ?? NSScreen.main ?? NSScreen.screens.first
            let bounds = screen?.visibleFrame ?? visibleFrame
            return ScreenCorner.resizedFrame(from: proposed, to: targetSize, clampedTo: bounds, margin: 12)
        }

        return ScreenCorner.bottomLeft.frame(for: targetSize, in: visibleFrame, margin: cornerMargin)
    }

    private func updateHUDGeometry(animated: Bool) {
        guard let keyHUDPanel else { return }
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

        updateHUDRootAlignment(for: targetFrame)
        setHUDFrame(targetFrame, animated: animated)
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
        guard let keyHUDHostingView else { return }
        let (hAlign, keyOnTop) = hudContentAlignment(for: frame)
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
        let shouldShowMetrics = settings.showTypingMetrics
        let shouldShowKeystroke = settings.enableKeyCastr && keyMonitor.displayState.isVisible
        let shouldShowEasterEgg = settings.enableEasterEggs && easterEggs.isVisible

        if shouldShowMetrics || shouldShowKeystroke || shouldShowEasterEgg {
            // Draggable when KPM pill is shown; pure click-through when only ephemeral KeyCastr/EasterEgg is active.
            keyHUDPanel.ignoresMouseEvents = !shouldShowMetrics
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
        panel?.screen ?? NSScreen.main ?? NSScreen.screens.first
    }

    private func computeInitialClockFrame() -> CGRect {
        let targetSize = settings.currentWindowSize
        let visibleFrame = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? CGRect(x: 0, y: 0, width: 1440, height: 900)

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
    }

    private static func configureTransparentLayer(for view: NSView) {
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.isOpaque = false
    }

    // MARK: - Independent Drag & Magnetic Corner Snapping

    private func installEventObservers() {
        mouseUpMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleDragFinishedIfNeeded()
            }
            return event
        }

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
    }

    public func windowDidMove(_ notification: Notification) {
        guard let movedWindow = notification.object as? NSWindow else { return }
        if movedWindow === panel {
            guard !isProgrammaticClockUpdate else { return }
            hasPendingClockDrag = true
        } else if movedWindow === keyHUDPanel {
            guard !isProgrammaticHUDUpdate else { return }
            hasPendingHUDDrag = true
        }
    }

    private func handleDragFinishedIfNeeded() {
        if hasPendingClockDrag, let panel {
            hasPendingClockDrag = false
            let visibleFrame = activeClockScreen()?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            if let snappedCorner = ScreenCorner.nearestSnapCorner(
                for: panel.frame,
                in: visibleFrame,
                margin: cornerMargin,
                snapThreshold: magneticSnapThreshold
            ) {
                settings.dock(to: snappedCorner)
                let snappedFrame = snappedCorner.frame(for: panel.frame.size, in: visibleFrame, margin: cornerMargin)
                setClockFrame(snappedFrame, animated: true)
            } else {
                settings.dockedCorner = nil
                settings.customOrigin = panel.frame.origin
            }
        }

        if hasPendingHUDDrag, let keyHUDPanel {
            hasPendingHUDDrag = false
            let visibleFrame = (keyHUDPanel.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
                ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
            if let snappedCorner = ScreenCorner.nearestSnapCorner(
                for: keyHUDPanel.frame,
                in: visibleFrame,
                margin: cornerMargin,
                snapThreshold: magneticSnapThreshold
            ) {
                settings.dockHUD(to: snappedCorner)
                let snappedFrame = snappedCorner.frame(for: keyHUDPanel.frame.size, in: visibleFrame, margin: cornerMargin)
                updateHUDRootAlignment(for: snappedFrame)
                setHUDFrame(snappedFrame, animated: true)
            } else {
                settings.hudCorner = nil
                settings.hudCustomOrigin = keyHUDPanel.frame.origin
                updateHUDRootAlignment(for: keyHUDPanel.frame)
            }
        }
    }

    public func tearDown() {
        hudShadowRefreshTask?.cancel()
        hudShadowRefreshTask = nil
        iconicTimeTimer?.invalidate()
        iconicTimeTimer = nil
        easterEggs.dismiss()
        settings.persist()
        keyMonitor.stop()
        if let mouseUpMonitor {
            NSEvent.removeMonitor(mouseUpMonitor)
            self.mouseUpMonitor = nil
        }
        if let screenParamsObserver {
            NotificationCenter.default.removeObserver(screenParamsObserver)
            self.screenParamsObserver = nil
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
