import AppKit
import CoreGraphics
import Foundation

/// Pure geometry helper for Ghost Mode cursor proximity detection.
public enum GhostProximityMath {
    /// Returns true when `cursorLocation` lies inside `windowFrame` expanded by `halo` points,
    /// the user is NOT holding the Option (`⌥`) override key, and no mouse button is currently pressed (dragging).
    public static func shouldGhost(
        cursorLocation: CGPoint,
        windowFrame: CGRect,
        halo: CGFloat = 14,
        isOptionKeyPressed: Bool,
        isMouseButtonPressed: Bool = false
    ) -> Bool {
        if isOptionKeyPressed || isMouseButtonPressed {
            return false
        }
        return windowFrame.insetBy(dx: -halo, dy: -halo).contains(cursorLocation)
    }
}

/// Manages Ghost Proximity Mode for the floating clock panel:
/// smoothly fades the clock and enables click-through whenever the cursor approaches it,
/// while holding `⌥ Option` (or actively dragging) cleanly locks Ghost Mode off — even without Accessibility permission.
@MainActor
public final class GhostModeController {
    public private(set) var isGhosting: Bool = false

    private var enabled: Bool = false
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalFlagsMonitor: Any?
    private var localFlagsMonitor: Any?
    /// Lightweight active-only timer running ONLY while `isGhosting == true` so holding `⌥ Option`
    /// unlocks Ghost Mode within 75ms even on Macs without Accessibility permission.
    private var ghostWatchTimer: Timer?
    private weak var targetPanel: NSPanel?
    private var baseOpacity: CGFloat = 1.0

    public init() {}

    public func configure(enabled: Bool, panel: NSPanel?, baseOpacity: Double) {
        self.enabled = enabled
        self.targetPanel = panel
        self.baseOpacity = CGFloat(min(max(baseOpacity, 0.5), 1.0))

        if enabled {
            installMonitorsIfNeeded()
            evaluateCurrentCursor()
        } else {
            stop()
            restorePanel()
        }
    }

    public func updateBaseOpacity(_ opacity: Double) {
        self.baseOpacity = CGFloat(min(max(opacity, 0.5), 1.0))
        if !isGhosting {
            targetPanel?.alphaValue = self.baseOpacity
        }
    }

    public func stop() {
        stopGhostWatchTimer()
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        if let globalFlagsMonitor {
            NSEvent.removeMonitor(globalFlagsMonitor)
            self.globalFlagsMonitor = nil
        }
        if let localFlagsMonitor {
            NSEvent.removeMonitor(localFlagsMonitor)
            self.localFlagsMonitor = nil
        }
    }

    private func installMonitorsIfNeeded() {
        if globalMouseMonitor == nil {
            globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseUp]) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.evaluateCurrentCursor()
                }
            }
        }
        if localMouseMonitor == nil {
            localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseUp]) { [weak self] event in
                Task { @MainActor [weak self] in
                    self?.evaluateCurrentCursor()
                }
                return event
            }
        }
        if globalFlagsMonitor == nil {
            globalFlagsMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.flagsChanged]) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.evaluateCurrentCursor()
                }
            }
        }
        if localFlagsMonitor == nil {
            localFlagsMonitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged]) { [weak self] event in
                Task { @MainActor [weak self] in
                    self?.evaluateCurrentCursor()
                }
                return event
            }
        }
    }

    private func startGhostWatchTimer() {
        guard ghostWatchTimer == nil else { return }
        let timer = Timer(timeInterval: 0.075, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluateCurrentCursor()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        ghostWatchTimer = timer
    }

    private func stopGhostWatchTimer() {
        ghostWatchTimer?.invalidate()
        ghostWatchTimer = nil
    }

    private func evaluateCurrentCursor() {
        guard enabled, let panel = targetPanel, panel.isVisible else {
            restorePanel()
            return
        }

        let cursor = NSEvent.mouseLocation
        let optionPressed = NSEvent.modifierFlags.contains(.option)
            || CGEventSource.flagsState(.combinedSessionState).contains(.maskAlternate)
        let mousePressed = NSEvent.pressedMouseButtons != 0

        let shouldGhostNow = GhostProximityMath.shouldGhost(
            cursorLocation: cursor,
            windowFrame: panel.frame,
            halo: 14,
            isOptionKeyPressed: optionPressed,
            isMouseButtonPressed: mousePressed
        )

        guard shouldGhostNow != isGhosting else { return }
        isGhosting = shouldGhostNow
        panel.ignoresMouseEvents = shouldGhostNow

        if shouldGhostNow {
            startGhostWatchTimer()
        } else {
            stopGhostWatchTimer()
        }

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.16
            panel.animator().alphaValue = shouldGhostNow ? 0.16 : baseOpacity
        }
    }

    private func restorePanel() {
        stopGhostWatchTimer()
        isGhosting = false
        guard let panel = targetPanel else { return }
        panel.ignoresMouseEvents = false
        panel.alphaValue = baseOpacity
    }
}
