import AppKit
import ApplicationServices
import Carbon.HIToolbox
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

/// Native macOS global + local keyboard monitor with Accessibility permission management and Secure Input protection.
@MainActor
@Observable
public final class KeyMonitorService {
    public let metrics: TypingMetricsEngine
    public let displayState: KeystrokeDisplayState

    public private(set) var isAccessibilityGranted: Bool = false
    public private(set) var isMonitoring: Bool = false

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var fadeTask: Task<Void, Never>?
    private var decayTimer: Timer?

    private var keyCastrEnabled: Bool = false
    private var keyCastrMode: KeyCastrMode = .shortcutsOnly
    private var metricsEnabled: Bool = false

    public var onDisplayStateChanged: (() -> Void)?

    public init(
        metrics: TypingMetricsEngine = TypingMetricsEngine(),
        displayState: KeystrokeDisplayState = KeystrokeDisplayState()
    ) {
        self.metrics = metrics
        self.displayState = displayState
        self.isAccessibilityGranted = Self.checkAccessibilityTrusted(prompt: false)
    }

    /// Checks whether macOS Accessibility permission has been granted.
    public static func checkAccessibilityTrusted(prompt: Bool) -> Bool {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let options = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    /// Prompts macOS Accessibility permission dialog and opens System Settings if needed.
    public func requestAccessibilityPermission() {
        let trusted = Self.checkAccessibilityTrusted(prompt: true)
        isAccessibilityGranted = trusted
        if !trusted,
           let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
        reconcileMonitoring()
    }

    /// Re-checks Accessibility trust state (e.g. after the user enables it in System Settings).
    public func refreshPermissionStatus() {
        let trusted = Self.checkAccessibilityTrusted(prompt: false)
        if trusted != isAccessibilityGranted {
            isAccessibilityGranted = trusted
            if trusted && (keyCastrEnabled || metricsEnabled) {
                // Re-register global monitor so macOS immediately begins delivering key events.
                if let globalMonitor {
                    NSEvent.removeMonitor(globalMonitor)
                    self.globalMonitor = nil
                }
            }
            reconcileMonitoring()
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
    }

    // MARK: - Monitor Lifecycle

    private func reconcileMonitoring() {
        let shouldMonitor = keyCastrEnabled || metricsEnabled
        isAccessibilityGranted = Self.checkAccessibilityTrusted(prompt: false)

        if shouldMonitor {
            startMonitorsIfNeeded()
        } else {
            stopMonitors()
        }
    }

    private func startMonitorsIfNeeded() {
        if globalMonitor == nil {
            globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                let input = KeyEventInput(nsEvent: event)
                Task { @MainActor [weak self] in
                    self?.handleKeyDown(input)
                }
            }
        }

        if localMonitor == nil {
            localMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                let input = KeyEventInput(nsEvent: event)
                Task { @MainActor [weak self] in
                    self?.handleKeyDown(input)
                }
                return event
            }
        }

        if decayTimer == nil {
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
            decayTimer = timer
        }

        isMonitoring = true
    }

    private func stopMonitors() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
        decayTimer?.invalidate()
        decayTimer = nil
        isMonitoring = false
    }

    private func handleKeyDown(_ input: KeyEventInput) {
        // Privacy guard: never inspect or visualize keystrokes during macOS Secure Input (password fields).
        if IsSecureEventInputEnabled() {
            return
        }

        let now = Date()

        if metricsEnabled && !input.isRepeat {
            metrics.recordKeystroke(at: now)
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
