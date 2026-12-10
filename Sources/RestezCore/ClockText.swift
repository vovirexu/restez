import Foundation

/// How the app writes time. Kept pure so the wording is testable.
public enum ClockText {
    /// Menu bar number: whole minutes still to go, rounded up so it only
    /// reads 0 once you are actually on a break.
    public static func minutesLeft(_ seconds: TimeInterval) -> String {
        let minutes = Int(ceil(max(0, seconds) / 60))
        return String(minutes)
    }

    /// Card countdown, e.g. 0:47.
    public static func countdown(_ seconds: TimeInterval) -> String {
        let whole = Int(ceil(max(0, seconds)))
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }

    /// Menu header, e.g. 17:42.
    public static func precise(_ seconds: TimeInterval) -> String {
        let whole = Int(ceil(max(0, seconds)))
        return String(format: "%d:%02d", whole / 60, whole % 60)
    }

    /// "1 minute" / "3 minutes".
    public static func length(_ minutes: Int) -> String {
        minutes == 1 ? "1 minute" : "\(minutes) minutes"
    }

    /// "30 seconds" / "1 minute". Keeps the short break readable in a menu.
    public static func length(seconds: Int) -> String {
        seconds < 60 ? "\(seconds) seconds" : length(seconds / 60)
    }
}
