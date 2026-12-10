import Foundation

/// Everything the menu can change. Stored in user defaults so a relaunch
/// keeps your choices.
public final class Settings {
    public enum Key {
        public static let breakInterval = "breakIntervalMinutes"
        public static let breakLength = "breakLengthSeconds"
        /// Only read once, to carry a choice made before 30 second breaks.
        public static let legacyBreakLength = "breakLengthMinutes"
        public static let breakLengthMigrated = "breakLengthMigrated"
        public static let postureInterval = "postureIntervalMinutes"
        public static let paused = "paused"
        public static let bell = "bellEnabled"
        public static let allDesktops = "showOnAllDesktops"
        public static let startAtLogin = "startAtLogin"
        public static let loginAttempted = "loginAttempted"
    }

    public static let breakIntervals = [10, 15, 20]
    /// Seconds, so the 30 second break sits on the same ladder.
    public static let breakLengths = [30, 60, 120, 180]
    /// Zero means posture reminders are off.
    public static let postureIntervals = [0, 3, 5, 10]

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        migrateLegacyBreakLength()
        defaults.register(defaults: [
            Key.breakInterval: 20,
            Key.breakLength: 60,
            Key.postureInterval: 5,
            Key.paused: false,
            Key.bell: true,
            Key.allDesktops: true,
            Key.startAtLogin: true
        ])
    }

    public var breakIntervalMinutes: Int {
        get { clamp(defaults.integer(forKey: Key.breakInterval), to: Self.breakIntervals) }
        set { defaults.set(clamp(newValue, to: Self.breakIntervals), forKey: Key.breakInterval) }
    }

    public var breakLengthSeconds: Int {
        get { clamp(defaults.integer(forKey: Key.breakLength), to: Self.breakLengths) }
        set { defaults.set(clamp(newValue, to: Self.breakLengths), forKey: Key.breakLength) }
    }

    public var postureIntervalMinutes: Int {
        get { clamp(defaults.integer(forKey: Key.postureInterval), to: Self.postureIntervals) }
        set { defaults.set(clamp(newValue, to: Self.postureIntervals), forKey: Key.postureInterval) }
    }

    public var postureEnabled: Bool { postureIntervalMinutes > 0 }

    public var paused: Bool {
        get { defaults.bool(forKey: Key.paused) }
        set { defaults.set(newValue, forKey: Key.paused) }
    }

    public var bellEnabled: Bool {
        get { defaults.bool(forKey: Key.bell) }
        set { defaults.set(newValue, forKey: Key.bell) }
    }

    /// True: reminders appear on every desktop. False: only on the one you are
    /// on when they arrive.
    public var showOnAllDesktops: Bool {
        get { defaults.bool(forKey: Key.allDesktops) }
        set { defaults.set(newValue, forKey: Key.allDesktops) }
    }

    public var startAtLogin: Bool {
        get { defaults.bool(forKey: Key.startAtLogin) }
        set { defaults.set(newValue, forKey: Key.startAtLogin) }
    }

    /// True once the app has tried to arm the login item. After that, a login
    /// item you removed by hand stays removed instead of coming back.
    public var loginAttempted: Bool {
        get { defaults.bool(forKey: Key.loginAttempted) }
        set { defaults.set(newValue, forKey: Key.loginAttempted) }
    }

    public var breakInterval: TimeInterval { TimeInterval(breakIntervalMinutes) * 60 }
    public var breakLength: TimeInterval { TimeInterval(breakLengthSeconds) }
    public var postureInterval: TimeInterval { TimeInterval(postureIntervalMinutes) * 60 }

    /// The ladder used to hold whole minutes. Carry an old choice onto the new
    /// one: 4 and 5 minute breaks become the longest option, 3 minutes. The
    /// marker keeps a fresh install from ever writing a value here.
    private func migrateLegacyBreakLength() {
        guard defaults.object(forKey: Key.breakLengthMigrated) == nil else { return }
        if let minutes = defaults.object(forKey: Key.legacyBreakLength) as? Int {
            let seconds: Int
            switch minutes {
            case ...1: seconds = 60
            case 2: seconds = 120
            default: seconds = 180
            }
            defaults.set(seconds, forKey: Key.breakLength)
        }
        defaults.set(true, forKey: Key.breakLengthMigrated)
    }

    /// Snaps a stored value onto the allowed ladder, so a stale or hand-edited
    /// default can never produce an option the menu cannot show.
    private func clamp(_ value: Int, to allowed: [Int]) -> Int {
        allowed.contains(value) ? value : (allowed.first ?? value)
    }
}
