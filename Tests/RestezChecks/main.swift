import Foundation
import RestezCore

// A check runner, not a test framework: this machine has command line tools
// only, so XCTest is not available. Same assertions, plain exit code.

var failures = 0
var checks = 0

func check(_ passed: Bool, _ what: String, line: Int = #line) {
    checks += 1
    if !passed {
        failures += 1
        print("FAIL line \(line): \(what)")
    }
}

func checkEqual(_ a: Double, _ b: Double, _ what: String, line: Int = #line) {
    check(abs(a - b) < 0.001, "\(what) — got \(a), expected \(b)", line: line)
}

func checkEqual<T: Equatable>(_ a: T, _ b: T, _ what: String, line: Int = #line) {
    check(a == b, "\(what) — got \(a), expected \(b)", line: line)
}

// MARK: - Countdown

do {
    var c = Countdown(interval: 60)
    c.start(at: 0)
    c.tick(at: 10)
    checkEqual(c.remaining, 50, "ticks down while running")
}

do {
    var c = Countdown(interval: 5)
    c.start(at: 0)
    c.tick(at: 99)
    checkEqual(c.remaining, 0, "stops at zero")
    check(c.isFinished, "reports finished")
}

do {
    var c = Countdown(interval: 60)
    c.start(at: 0)
    c.tick(at: 20)
    c.pause()
    c.tick(at: 9_000)
    checkEqual(c.remaining, 40, "paused time does not count")
    c.resume(at: 9_000)
    c.tick(at: 9_010)
    checkEqual(c.remaining, 30, "resumes where it stopped")
}

do {
    var c = Countdown(interval: 1)
    c.pause()
    c.tick(at: 10_000)
    checkEqual(c.remaining, 1, "a paused countdown never fires")
}

do {
    var c = Countdown(interval: 60)
    c.start(at: 100)
    c.tick(at: 50)
    checkEqual(c.remaining, 60, "backwards clock is ignored")
}

do {
    var c = Countdown(interval: 1)
    c.start(at: 0)
    c.tick(at: 5)
    c.resume(at: 10)
    check(!c.isRunning, "an empty countdown does not resume")
}

do {
    var c = Countdown(interval: 60)
    c.start(at: 0)
    c.tick(at: 59)
    c.reset(to: 20)
    checkEqual(c.remaining, 20, "reset restores the interval")
    check(!c.isRunning, "reset stops the clock")
}

// MARK: - Wording

checkEqual(ClockText.minutesLeft(20 * 60), "20", "20 minutes reads 20")
checkEqual(ClockText.minutesLeft(19 * 60 + 1), "20", "rounds up so it never reads 19 early")
checkEqual(ClockText.minutesLeft(19 * 60), "19", "exact minute reads 19")
checkEqual(ClockText.minutesLeft(0.2), "1", "last second still reads 1")
checkEqual(ClockText.minutesLeft(0), "0", "zero reads 0")

checkEqual(ClockText.countdown(47), "0:47", "countdown format")
checkEqual(ClockText.countdown(60), "1:00", "full minute countdown format")
checkEqual(ClockText.countdown(0), "0:00", "zero countdown format")

checkEqual(ClockText.length(1), "1 minute", "singular minute")
checkEqual(ClockText.length(5), "5 minutes", "plural minutes")
checkEqual(ClockText.length(seconds: 30), "30 seconds", "short break reads in seconds")
checkEqual(ClockText.length(seconds: 60), "1 minute", "a full minute still reads as a minute")
checkEqual(ClockText.length(seconds: 180), "3 minutes", "three minute break")

// MARK: - Rotation

do {
    var rotator = Rotator(["a", "b", "c", "d"])
    var previous: String?
    var repeats = 0
    for _ in 0..<200 {
        let next = rotator.next()
        if next == previous { repeats += 1 }
        previous = next
    }
    checkEqual(repeats, 0, "no line repeats back to back")
}

do {
    var rotator = Rotator(["only"])
    checkEqual(rotator.next(), "only", "single line pool")
    checkEqual(rotator.next(), "only", "single line pool repeats by necessity")
}

do {
    var rotator = Rotator(["a", "b", "c", "d", "e"])
    var seen = Set<String>()
    for _ in 0..<5 { seen.insert(rotator.next()) }
    checkEqual(seen.count, 5, "every line shows up in one round")
}

// MARK: - Settings

let suiteName = "app.restez.checks"
UserDefaults.standard.removePersistentDomain(forName: suiteName)
let defaults = UserDefaults(suiteName: suiteName)!

do {
    let settings = Settings(defaults: defaults)
    checkEqual(settings.breakIntervalMinutes, 20, "default break interval")
    checkEqual(settings.breakLengthSeconds, 60, "default break length")
    checkEqual(settings.postureIntervalMinutes, 5, "default posture interval")
    check(settings.postureEnabled, "posture checks on by default")
    check(!settings.paused, "not paused by default")
    check(settings.bellEnabled, "bell on by default")
    check(settings.showOnAllDesktops, "reminders on all desktops by default")
    check(settings.startAtLogin, "starts at login by default")
    check(!settings.loginAttempted, "login is not attempted before launch")
}

do {
    let first = Settings(defaults: defaults)
    first.breakIntervalMinutes = 10
    first.breakLengthSeconds = 120
    first.postureIntervalMinutes = 0
    first.paused = true
    first.bellEnabled = false
    first.showOnAllDesktops = false

    let second = Settings(defaults: defaults)
    checkEqual(second.breakIntervalMinutes, 10, "interval survives a relaunch")
    checkEqual(second.breakLengthSeconds, 120, "length survives a relaunch")
    checkEqual(second.postureIntervalMinutes, 0, "posture off survives a relaunch")
    check(!second.postureEnabled, "posture stays off after a relaunch")
    check(second.paused, "pause survives a relaunch")
    check(!second.bellEnabled, "bell choice survives a relaunch")
    check(!second.showOnAllDesktops, "desktop choice survives a relaunch")
}

do {
    defaults.set(7, forKey: Settings.Key.breakInterval)
    defaults.set(0, forKey: Settings.Key.breakLength)
    let settings = Settings(defaults: defaults)
    check(Settings.breakIntervals.contains(settings.breakIntervalMinutes), "off-ladder interval snaps")
    check(Settings.breakLengths.contains(settings.breakLengthSeconds), "off-ladder length snaps")
}

do {
    let fresh = UserDefaults(suiteName: "app.restez.checks.migrate")!
    fresh.removePersistentDomain(forName: "app.restez.checks.migrate")
    fresh.set(4, forKey: Settings.Key.legacyBreakLength)
    let settings = Settings(defaults: fresh)
    checkEqual(settings.breakLengthSeconds, 180, "an old 4 minute break becomes 3 minutes")
    fresh.removePersistentDomain(forName: "app.restez.checks.migrate")
}

do {
    UserDefaults.standard.removePersistentDomain(forName: suiteName)
    let settings = Settings(defaults: UserDefaults(suiteName: suiteName)!)
    checkEqual(settings.breakInterval, 20 * 60, "interval in seconds")
    checkEqual(settings.breakLength, 60, "length in seconds")
    checkEqual(settings.postureInterval, 5 * 60, "posture in seconds")
}

UserDefaults.standard.removePersistentDomain(forName: suiteName)

// MARK: - Versions

do {
    check(VersionText.isNewer("1.2.0", than: "1.1.9"), "newer minor wins")
    check(VersionText.isNewer("v2.0", than: "1.9.9"), "leading v is ignored")
    check(!VersionText.isNewer("1.0", than: "1.0.0"), "trailing zeros do not make it newer")
    check(VersionText.same("v1.0", "1.0.0"), "same version with a tag prefix")
    check(VersionText.isNewer("1.10.0", than: "1.9.0"), "double digits compare as numbers")
    check(!VersionText.isNewer("1.0.0", than: "1.0.1"), "older loses")
    check(!VersionText.isNewer("v1.0.0", than: "1.0.0"), "equal is not newer")
    check(VersionText.isNewer("1.1", than: "notanumber"), "garbage reads as zero")
}

print("\(checks) checks, \(failures) failures")
exit(failures == 0 ? 0 : 1)
