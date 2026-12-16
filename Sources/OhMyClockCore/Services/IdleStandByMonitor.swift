import CoreGraphics
import Foundation
import IOKit.ps

/// Monitors macOS HID idle time (`CGEventSource`) and AC power status (`IOKit.ps`)
/// to optionally auto-launch Fullscreen StandBy on idle and dismiss immediately on user activity.
@MainActor
public final class IdleStandByMonitor {
    private var pollTimer: Timer?
    private var threshold: AutoStandByIdleMinutes = .off
    private var requiresACPower: Bool = true
    private var isStandByTriggeredByIdle: Bool = false

    private var isStandByCurrentlyOpen: (() -> Bool)?
    private var onAutoEnterStandBy: (() -> Void)?
    private var onAutoExitStandBy: (() -> Void)?

    public init() {}

    public func configure(
        threshold: AutoStandByIdleMinutes,
        requiresACPower: Bool,
        isStandByOpen: @escaping () -> Bool,
        onAutoEnter: @escaping () -> Void,
        onAutoExit: @escaping () -> Void
    ) {
        self.threshold = threshold
        self.requiresACPower = requiresACPower
        self.isStandByCurrentlyOpen = isStandByOpen
        self.onAutoEnterStandBy = onAutoEnter
        self.onAutoExitStandBy = onAutoExit

        pollTimer?.invalidate()
        pollTimer = nil

        guard threshold != .off else {
            isStandByTriggeredByIdle = false
            return
        }

        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluateIdleState()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    public func notifyStandByClosedManually() {
        isStandByTriggeredByIdle = false
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        isStandByTriggeredByIdle = false
    }

    private func evaluateIdleState() {
        guard threshold != .off else { return }
        let anyInput = CGEventType(rawValue: ~0) ?? .null
        let idleSeconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        let standByOpen = isStandByCurrentlyOpen?() ?? false

        if isStandByTriggeredByIdle {
            if !standByOpen {
                isStandByTriggeredByIdle = false
                return
            }
            // User moved mouse or pressed a key -> immediately wake back to desktop
            if idleSeconds < 1.5 {
                isStandByTriggeredByIdle = false
                onAutoExitStandBy?()
            }
            return
        }

        guard !standByOpen else { return }
        if requiresACPower && !Self.isConnectedToACPower() {
            return
        }
        if idleSeconds >= threshold.idleThresholdSeconds {
            isStandByTriggeredByIdle = true
            onAutoEnterStandBy?()
        }
    }

    /// Queries macOS IOKit power sources to determine whether the Mac is on AC power (desktop Macs always return `true`).
    public static func isConnectedToACPower() -> Bool {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() else {
            return true
        }
        guard let providingType = IOPSGetProvidingPowerSourceType(blob)?.takeUnretainedValue() as String? else {
            return true
        }
        return providingType == kIOPSACPowerValue
    }
}
