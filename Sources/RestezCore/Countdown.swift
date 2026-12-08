import Foundation

/// A countdown that only advances when it is running.
///
/// Time is measured as deltas of the caller's monotonic clock, so a slow
/// tick or a suspended process never drifts the deadline the way
/// "subtract one second per second" would.
public struct Countdown: Equatable {
    public private(set) var remaining: TimeInterval
    private var lastStamp: TimeInterval?

    public init(interval: TimeInterval) {
        self.remaining = max(0, interval)
    }

    public var isRunning: Bool { lastStamp != nil }
    public var isFinished: Bool { remaining <= 0 }

    /// Restart the countdown at a fresh interval. Stops the clock; call
    /// `start(at:)` or `tick(at:)` with a stamp to run it again.
    public mutating func reset(to interval: TimeInterval) {
        remaining = max(0, interval)
        lastStamp = nil
    }

    /// Begin running from `now`.
    public mutating func start(at now: TimeInterval) {
        lastStamp = now
    }

    /// Freeze, keeping whatever is left.
    public mutating func pause() {
        lastStamp = nil
    }

    /// Continue from what is left.
    public mutating func resume(at now: TimeInterval) {
        guard remaining > 0 else { return }
        lastStamp = now
    }

    /// Advance to `now`. Does nothing while paused. A stamp that goes
    /// backwards is treated as no time passing.
    public mutating func tick(at now: TimeInterval) {
        guard let last = lastStamp else { return }
        lastStamp = now
        let delta = now - last
        guard delta > 0 else { return }
        remaining = max(0, remaining - delta)
        if remaining == 0 {
            lastStamp = nil
        }
    }
}
