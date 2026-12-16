import Foundation
import Observation

public enum FocusTimerPhase: String, Equatable, Sendable {
    case idle
    case running
    case paused
    case completed
}

/// Drift-free StandBy Pomodoro / Focus Timer anchored to absolute `targetEndDate`
/// so sleep/wake or timer jitter never drifts the countdown.
@MainActor
@Observable
public final class FocusTimerEngine {
    public private(set) var phase: FocusTimerPhase = .idle
    public private(set) var totalDurationSeconds: TimeInterval = 25 * 60
    public private(set) var remainingSeconds: TimeInterval = 0

    public var onCompleted: ((Int) -> Void)?

    private var targetEndDate: Date?
    private var tickTimer: Timer?

    public init() {}

    public var isActive: Bool {
        phase == .running || phase == .paused
    }

    /// Progress fraction in `0.0...1.0` (`0` = just started, `1` = completed).
    public var progress: Double {
        guard totalDurationSeconds > 0 else { return 0 }
        let elapsed = max(0, totalDurationSeconds - remainingSeconds)
        return min(max(elapsed / totalDurationSeconds, 0.0), 1.0)
    }

    public var formattedRemaining: String {
        let clamped = max(0, Int(ceil(remainingSeconds)))
        let minutes = clamped / 60
        let seconds = clamped % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    public var totalMinutes: Int {
        max(1, Int(round(totalDurationSeconds / 60.0)))
    }

    public func start(minutes: Int, now: Date = Date()) {
        let duration = TimeInterval(max(1, minutes) * 60)
        start(durationSeconds: duration, now: now)
    }

    public func start(durationSeconds: TimeInterval, now: Date = Date()) {
        let clamped = max(1, durationSeconds)
        totalDurationSeconds = clamped
        remainingSeconds = clamped
        targetEndDate = now.addingTimeInterval(clamped)
        phase = .running
        startTickTimer()
    }

    public func pause(now: Date = Date()) {
        guard phase == .running else { return }
        sync(at: now)
        guard phase == .running else { return }
        targetEndDate = nil
        phase = .paused
        stopTickTimer()
    }

    public func resume(now: Date = Date()) {
        guard phase == .paused else { return }
        targetEndDate = now.addingTimeInterval(remainingSeconds)
        phase = .running
        startTickTimer()
    }

    public func extend(minutes: Int, now: Date = Date()) {
        guard isActive else { return }
        let extra = TimeInterval(max(1, minutes) * 60)
        totalDurationSeconds += extra
        remainingSeconds += extra
        if phase == .running {
            targetEndDate = now.addingTimeInterval(remainingSeconds)
        }
    }

    public func stop() {
        stopTickTimer()
        targetEndDate = nil
        remainingSeconds = 0
        phase = .idle
    }

    /// Deterministic clock synchronization (called by internal 0.5s timer and unit tests).
    public func sync(at now: Date = Date()) {
        guard phase == .running, let endDate = targetEndDate else { return }
        let left = endDate.timeIntervalSince(now)
        if left <= 0 {
            remainingSeconds = 0
            targetEndDate = nil
            phase = .completed
            stopTickTimer()
            onCompleted?(totalMinutes)
        } else {
            remainingSeconds = left
        }
    }

    private func startTickTimer() {
        stopTickTimer()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.sync()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        tickTimer = timer
    }

    private func stopTickTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }
}
