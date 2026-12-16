import AppKit
import ApplicationServices
import Carbon.HIToolbox
import CoreGraphics
import Foundation
import Observation

/// Holds the current ephemeral keystroke pill state for the minimal KeyCastr HUD.
@MainActor
@Observable
public final class KeystrokeDisplayState {
    public private(set) var text: String = ""
    public private(set) var repeatCount: Int = 1
    public private(set) var isShortcut: Bool = false
    public private(set) var isVisible: Bool = false
    public private(set) var revision: UInt64 = 0

    private var lastWasPrintable: Bool = false
    private var lastEventTime: Date = .distantPast
    private let maxBufferedChars: Int = 14

    public init() {}

    public func push(_ keystroke: FormattedKeystroke, at now: Date = Date()) {
        let elapsed = now.timeIntervalSince(lastEventTime)
        lastEventTime = now
        revision &+= 1

        if keystroke.isPrintableText && lastWasPrintable && elapsed < 0.85 && !text.isEmpty {
            // Merge rapid plain typing cleanly into one short readable token instead of flashing single letters
            var combined = text + keystroke.label
            if combined.count > maxBufferedChars {
                combined = String(combined.suffix(maxBufferedChars))
            }
            text = combined
            repeatCount = 1
            isShortcut = false
        } else if !keystroke.isPrintableText && keystroke.label == text && elapsed < 0.9 && isVisible {
            // Collapse repeated identical shortcuts/special keys into a subtle ×N counter
            repeatCount = min(repeatCount + 1, 99)
            isShortcut = keystroke.isShortcut
        } else {
            text = keystroke.label
            repeatCount = 1
            isShortcut = keystroke.isShortcut
        }

        lastWasPrintable = keystroke.isPrintableText
        isVisible = true
    }

    public func hide() {
        isVisible = false
        repeatCount = 1
        lastWasPrintable = false
    }
}

/// Bridge box owned by `KeyMonitorService` for the C `CGEventTapCallBack` on the main RunLoop.
private final class EventTapBridge: @unchecked Sendable {
    var eventTap: CFMachPort?
    var onKeyDown: (@MainActor (KeyEventInput) -> Void)?
}

private func ohMyClockEventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    guard let userInfo else {
        return Unmanaged.passUnretained(event)
    }

    let bridge = Unmanaged<EventTapBridge>.fromOpaque(userInfo).takeUnretainedValue()

    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = bridge.eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        return Unmanaged.passUnretained(event)
    }

    if type == .keyDown, let nsEvent = NSEvent(cgEvent: event) {
        let input = KeyEventInput(nsEvent: nsEvent)
        if let handler = bridge.onKeyDown {
            MainActor.assumeIsolated {
                handler(input)
            }
        }
    }

    return Unmanaged.passUnretained(event)
}

/// Native macOS global keyboard monitor built on `CGEventTap` (same native mechanism as KeyCastr)
/// with Accessibility + Input Monitoring verification and `IsSecureEventInputEnabled()` password protection.
@MainActor
@Observable
public final class KeyMonitorService {
    public let metrics: TypingMetricsEngine
    public let displayState: KeystrokeDisplayState

    /// True when macOS Accessibility or Input Monitoring has allowed an active global CGEventTap.
    public private(set) var isAccessibilityGranted: Bool = false
    public private(set) var isInputMonitoringGranted: Bool = false
    public private(set) var isEventTapActive: Bool = false
    public private(set) var isMonitoring: Bool = false
    /// One-click runtime Privacy Pause (suspends KeyCastr & typing recording during meetings/screen sharing).
    public private(set) var isPrivacyPaused: Bool = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapBridge: EventTapBridge?
    private var localMonitor: Any?
    private var fadeTask: Task<Void, Never>?
    private var pollTimer: Timer?
    private var fastPollTimer: Timer?

    private var keyCastrEnabled: Bool = false
    private var keyCastrMode: KeyCastrMode = .shortcutsOnly
    private var metricsEnabled: Bool = false

    public var onDisplayStateChanged: (() -> Void)?
    public var onKeystrokeRecorded: ((Int, Int, Bool) -> Void)?

    /// Overall global capture readiness: true as soon as our native CGEventTap is live.
    public var isGlobalCaptureReady: Bool {
        isEventTapActive
    }

    public init(
        metrics: TypingMetricsEngine = TypingMetricsEngine(),
        displayState: KeystrokeDisplayState = KeystrokeDisplayState()
    ) {
        self.metrics = metrics
        self.displayState = displayState
        self.isAccessibilityGranted = Self.checkAccessibilityTrusted(prompt: false)
        self.isInputMonitoringGranted = CGPreflightListenEventAccess()
    }

    /// Checks whether macOS Accessibility permission has been granted.
    public static func checkAccessibilityTrusted(prompt: Bool) -> Bool {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let options = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Requests macOS Accessibility & Input Monitoring permissions and opens the matching System Settings pane.
    public func requestAccessibilityPermission() {
        let axTrusted = Self.checkAccessibilityTrusted(prompt: true)
        let listenGranted = CGPreflightListenEventAccess() || CGRequestListenEventAccess()

        isAccessibilityGranted = axTrusted
        isInputMonitoringGranted = listenGranted

        if !axTrusted {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
                NSWorkspace.shared.open(url)
            }
        } else if !listenGranted {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
                NSWorkspace.shared.open(url)
            }
        }

        reconcileMonitoring()
    }

    /// Opens the macOS Input Monitoring privacy settings directly.
    public func openInputMonitoringSettings() {
        _ = CGRequestListenEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
        refreshPermissionStatus()
    }

    /// Enables snappy 0.45s permission detection while the guided onboarding card is open.
    public func setHighFrequencyPermissionPolling(_ enabled: Bool) {
        fastPollTimer?.invalidate()
        fastPollTimer = nil
        guard enabled else { return }

        let timer = Timer(timeInterval: 0.45, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshPermissionStatus()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        fastPollTimer = timer
    }

    /// Re-checks Accessibility and Input Monitoring trust and attaches the CGEventTap as soon as permitted.
    public func refreshPermissionStatus() {
        isAccessibilityGranted = Self.checkAccessibilityTrusted(prompt: false)
        isInputMonitoringGranted = CGPreflightListenEventAccess()

        let shouldMonitor = keyCastrEnabled || metricsEnabled
        if shouldMonitor && eventTap == nil {
            installEventTapIfPossible()
        } else if let eventTap {
            isEventTapActive = CGEvent.tapIsEnabled(tap: eventTap)
        }
    }

    /// Updates feature configuration and starts/stops native monitors accordingly.
    public func configure(
        keyCastrEnabled: Bool,
        keyCastrMode: KeyCastrMode,
        metricsEnabled: Bool
    ) {
        self.keyCastrEnabled = keyCastrEnabled
        self.keyCastrMode = keyCastrMode
        self.metricsEnabled = metricsEnabled

        if !keyCastrEnabled {
            fadeTask?.cancel()
            displayState.hide()
            onDisplayStateChanged?()
        }

        reconcileMonitoring()
    }

    public func stop() {
        stopMonitors()
        fadeTask?.cancel()
        fadeTask = nil
        displayState.hide()
        metrics.saveNow()
    }

    // MARK: - Monitor Lifecycle

    private func reconcileMonitoring() {
        let shouldMonitor = keyCastrEnabled || metricsEnabled
        isAccessibilityGranted = Self.checkAccessibilityTrusted(prompt: false)
        isInputMonitoringGranted = CGPreflightListenEventAccess()

        if shouldMonitor {
            startMonitorsIfNeeded()
        } else {
            stopMonitors()
        }
    }

    private func startMonitorsIfNeeded() {
        if eventTap == nil {
            installEventTapIfPossible()
        }

        // Fallback local monitor captures keystrokes inside ohmyclock windows when global tap isn't active yet
        if localMonitor == nil {
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                let input = KeyEventInput(nsEvent: event)
                Task { @MainActor [weak self] in
                    guard let self, !self.isEventTapActive else { return }
                    self.handleKeyDown(input)
                }
                return event
            }
        }

        if pollTimer == nil {
            let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.refreshPermissionStatus()
                    if self.metricsEnabled {
                        self.metrics.refresh()
                    }
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            pollTimer = timer
        }

        isMonitoring = true
    }

    private func installEventTapIfPossible() {
        let bridge = EventTapBridge()
        bridge.onKeyDown = { [weak self] input in
            self?.handleKeyDown(input)
        }

        let eventMask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        let userInfo = Unmanaged.passUnretained(bridge).toOpaque()

        // Try `.defaultTap` first (authorized by Accessibility alone on macOS 14–26),
        // then fall back to `.listenOnly` (authorized by Input Monitoring).
        let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: ohMyClockEventTapCallback,
            userInfo: userInfo
        ) ?? CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: ohMyClockEventTapCallback,
            userInfo: userInfo
        )

        guard let tap else {
            isEventTapActive = false
            return
        }

        bridge.eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.tapBridge = bridge
        self.eventTap = tap
        self.runLoopSource = source
        self.isEventTapActive = true
    }

    private func stopMonitors() {
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            self.runLoopSource = nil
        }
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
            CFMachPortInvalidate(eventTap)
            self.eventTap = nil
        }
        tapBridge = nil
        isEventTapActive = false

        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        pollTimer?.invalidate()
        pollTimer = nil
        fastPollTimer?.invalidate()
        fastPollTimer = nil
        isMonitoring = false
    }

    public func setPrivacyPaused(_ paused: Bool) {
        guard isPrivacyPaused != paused else { return }
        isPrivacyPaused = paused
        if paused {
            fadeTask?.cancel()
            displayState.hide()
            metrics.saveNow()
        }
        onDisplayStateChanged?()
    }

    public func togglePrivacyPause() {
        setPrivacyPaused(!isPrivacyPaused)
    }

    private func handleKeyDown(_ input: KeyEventInput) {
        // Privacy guard: never inspect or visualize keystrokes during Privacy Pause or macOS Secure Input (password fields).
        if isPrivacyPaused || IsSecureEventInputEnabled() {
            return
        }

        let now = Date()

        if metricsEnabled && !input.isRepeat {
            let frontApp = NSWorkspace.shared.frontmostApplication
            let analyticsEvent = KeystrokeAnalyticsEvent.from(
                input: input,
                timestamp: now,
                appBundleID: frontApp?.bundleIdentifier,
                appName: frontApp?.localizedName
            )
            metrics.record(analyticsEvent)
            onKeystrokeRecorded?(metrics.currentKPM, metrics.todayKeystrokes, metrics.isActivelyTyping)
        }

        if keyCastrEnabled, let formatted = KeystrokeFormatter.format(input, mode: keyCastrMode) {
            displayState.push(formatted, at: now)
            onDisplayStateChanged?()
            scheduleFadeOut()
        }
    }

    private func scheduleFadeOut() {
        fadeTask?.cancel()
        fadeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_450_000_000)
            guard !Task.isCancelled, let self else { return }
            self.displayState.hide()
            self.onDisplayStateChanged?()
        }
    }
}
