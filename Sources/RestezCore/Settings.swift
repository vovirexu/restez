import Foundation

/// Everything the menu can change. Stored in user defaults so a relaunch
/// keeps your choices.
public final class Settings {
    public enum Key {
        public static let breakInterval = "breakIntervalMinutes"
        public static let breakLength = "breakLengthMinutes"
        public static let postureInterval = "postureIntervalMinutes"
        public static let paused = "paused"
        public static let bell = "bellEnabled"
        public static let allDesktops = "showOnAllDesktops"
        public static let startAtLogin = "startAtLogin"
        public static let loginAttempted = "loginAttempted"
    }

    public static let breakIntervals = [10, 15, 20]
    public static let breakLengths = [1, 2, 3, 4, 5]
    public static let postureIntervals = [3, 5, 10]

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.breakInterval: 20,
            Key.breakLength: 1,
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

    public var breakLengthMinutes: Int {
        get { clamp(defaults.integer(forKey: Key.breakLength), to: Self.breakLengths) }
        set { defaults.set(clamp(newValue, to: Self.breakLengths), forKey: Key.breakLength) }
    }

    public var postureIntervalMinutes: Int {
        get { clamp(defaults.integer(forKey: Key.postureInterval), to: Self.postureIntervals) }
        set { defaults.set(clamp(newValue, to: Self.postureIntervals), forKey: Key.postureInterval) }
    }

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
    public var breakLength: TimeInterval { TimeInterval(breakLengthMinutes) * 60 }
    public var postureInterval: TimeInterval { TimeInterval(postureIntervalMinutes) * 60 }

    /// Snaps a stored value onto the allowed ladder, so a stale or hand-edited
    /// default can never produce a 2 minute break.
    private func clamp(_ value: Int, to allowed: [Int]) -> Int {
        allowed.contains(value) ? value : (allowed.first ?? value)
    }
}
