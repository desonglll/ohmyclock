import AppKit
import SwiftUI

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

    private var panel: FloatingClockPanel?
    private var hostingView: NSHostingView<ClockRootView>?
    private var keyHUDPanel: KeystrokeHUDPanel?
    private var keyHUDHostingView: NSHostingView<KeystrokeHUDView>?
    private var settingsWindow: NSWindow?

    private var isProgrammaticClockUpdate = false
    private var isProgrammaticHUDUpdate = false
    private var hasPendingClockDrag = false
    private var hasPendingHUDDrag = false
    private var hudShadowRefreshTask: Task<Void, Never>?
    private var mouseUpMonitor: Any?
    private var screenParamsObserver: NSObjectProtocol?

    public let cornerMargin: CGFloat = 20
    public let magneticSnapThreshold: CGFloat = 64

    public init(
        settings: ClockSettings,
        keyMonitor: KeyMonitorService = KeyMonitorService()
    ) {
        self.settings = settings
        self.keyMonitor = keyMonitor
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
        onResetTypingMetrics: { [weak self] in
            self?.keyMonitor.metrics.reset()
        },
        onRequestAccessibility: { [weak self] in
            self?.keyMonitor.requestAccessibilityPermission()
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
        syncKeyMonitorConfiguration()

        if settings.isClockVisible {
            showClockWindow()
        }
    }

    public func openSettings() {
        keyMonitor.refreshPermissionStatus()
        if let settingsWindow {
            settingsWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 364, height: 640),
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
    }

    public func selectKeyCastrMode(_ mode: KeyCastrMode) {
        settings.keyCastrMode = mode
        syncKeyMonitorConfiguration()
    }

    public func toggleTypingMetrics() {
        settings.showTypingMetrics.toggle()
        syncKeyMonitorConfiguration()
        updateHUDGeometry(animated: true)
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
            actions: actions,
            horizontalAlignment: hAlign,
            showKeystrokeOnTop: keyOnTop
        )
    }

    private func syncKeyHUDState() {
        guard let keyHUDPanel else { return }
        let shouldShowMetrics = settings.showTypingMetrics
        let shouldShowKeystroke = settings.enableKeyCastr && keyMonitor.displayState.isVisible

        if shouldShowMetrics || shouldShowKeystroke {
            // Draggable when KPM pill is shown; pure click-through when only ephemeral KeyCastr is active.
            keyHUDPanel.ignoresMouseEvents = !shouldShowMetrics
            keyHUDPanel.level = settings.isAlwaysOnTop ? .floating : .normal
            keyHUDPanel.orderFrontRegardless()
            refreshHUDShadow()
        } else {
            // Completely remove window when neither pill is visible so zero invisible chrome remains.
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
