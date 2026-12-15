import Foundation
import Observation

/// Lightweight, privacy-safe typing rate engine (KPM / WPM / Today count).
/// Only stores keystroke timestamps in memory — never persists or logs typed characters.
@MainActor
@Observable
public final class TypingMetricsEngine {
    /// Rolling window duration in seconds used to compute live KPM/WPM.
    public let windowSeconds: TimeInterval

    /// Minimum elapsed window used during warm-up so live speed responds promptly without wild spikes.
    public let minimumActiveWindowSeconds: TimeInterval

    /// Current rolling Keys Per Minute (typing RPM).
    public private(set) var currentKPM: Int = 0

    /// Current rolling Words Per Minute (`KPM / 5`).
    public private(set) var currentWPM: Int = 0

    /// Highest KPM recorded today.
    public private(set) var peakKPM: Int = 0

    /// Total keystrokes recorded today.
    public private(set) var todayKeystrokes: Int = 0

    /// Whether the user has typed within the last few seconds.
    public private(set) var isActivelyTyping: Bool = false

    private var timestamps: [Date] = []
    private var activeDayStart: Date

    public init(
        windowSeconds: TimeInterval = 60.0,
        minimumActiveWindowSeconds: TimeInterval = 5.0,
        now: Date = Date()
    ) {
        self.windowSeconds = windowSeconds
        self.minimumActiveWindowSeconds = minimumActiveWindowSeconds
        self.activeDayStart = Calendar.current.startOfDay(for: now)
    }

    /// Records a single keystroke timestamp and recomputes live metrics.
    public func recordKeystroke(at now: Date = Date()) {
        resetIfNewDay(now: now)
        timestamps.append(now)
        todayKeystrokes += 1
        refresh(at: now)
    }

    /// Prunes expired timestamps and updates live KPM/WPM (call periodically so metrics smoothly decay to 0 when idle).
    public func refresh(at now: Date = Date()) {
        resetIfNewDay(now: now)

        let cutoff = now.addingTimeInterval(-windowSeconds)
        if let firstValid = timestamps.firstIndex(where: { $0 >= cutoff }) {
            if firstValid > 0 {
                timestamps.removeFirst(firstValid)
            }
        } else {
            timestamps.removeAll(keepingCapacity: true)
        }

        guard let first = timestamps.first, let last = timestamps.last else {
            currentKPM = 0
            currentWPM = 0
            isActivelyTyping = false
            return
        }

        let idleSeconds = now.timeIntervalSince(last)
        isActivelyTyping = idleSeconds <= 4.0

        // If user has paused for >12 seconds, let live KPM softly show 0 for calm visual stillness
        if idleSeconds > 12.0 {
            currentKPM = 0
            currentWPM = 0
            return
        }

        let elapsed = max(minimumActiveWindowSeconds, min(windowSeconds, now.timeIntervalSince(first)))
        let rawKPM = (Double(timestamps.count) / elapsed) * 60.0
        let kpm = Int(round(rawKPM))
        currentKPM = kpm
        currentWPM = Int(round(rawKPM / 5.0))
        if kpm > peakKPM {
            peakKPM = kpm
        }
    }

    /// Resets today's counters and rolling buffer.
    public func reset(now: Date = Date()) {
        timestamps.removeAll(keepingCapacity: false)
        currentKPM = 0
        currentWPM = 0
        peakKPM = 0
        todayKeystrokes = 0
        isActivelyTyping = false
        activeDayStart = Calendar.current.startOfDay(for: now)
    }

    private func resetIfNewDay(now: Date) {
        let dayStart = Calendar.current.startOfDay(for: now)
        if dayStart != activeDayStart {
            activeDayStart = dayStart
            todayKeystrokes = 0
            peakKPM = 0
            timestamps.removeAll(keepingCapacity: true)
        }
    }
}
