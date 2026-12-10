import AppKit
import RestezCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum Mode {
        case idle       // counting down to the next break
        case resting    // card is up, break minute running
        case done       // break minute over, waiting for the click
    }

    private let settings = Settings()
    private let updater = Updater()
    private var status: StatusItemController!
    private var updateTimer: Timer?
    private var breakWindow: BreakWindow!
    private var postureWindow: PostureWindow!

    private var untilBreak = Countdown(interval: 20 * 60)
    private var breakTime = Countdown(interval: 60)
    private var untilPosture = Countdown(interval: 5 * 60)
    private var breakRotator = Rotator(Lines.breakTips)
    private var postureRotator = Rotator(Lines.posture)

    private var wake: Timer?
    private var activity: NSObjectProtocol?
    private var mode: Mode = .idle
    private var suspended = false
    private var postureVisible = false
    private var breakTotal: TimeInterval = 60

    private var appliedBreakInterval: TimeInterval = 0
    private var appliedPostureInterval: TimeInterval = 0
    private var demoShort = false
    private var demoPosture = false

    private var postureInterval: TimeInterval {
        demoPosture ? 6 : settings.postureInterval
    }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        // A lock held for the life of the process, not a count of running
        // copies: two copies starting in the same instant can both see one
        // another and both stay.
        guard SingleInstance.claim() else {
            NSApp.terminate(nil)
            return
        }

        observeWorkspace()

        status = StatusItemController(settings: settings)
        status.onPauseToggle = { [weak self] in self?.pauseChanged() }
        status.onBreakNow = { [weak self] in self?.beginBreak() }
        status.onSettingsChanged = { [weak self] in self?.applySettings() }
        status.onLoginChanged = { [weak self] enabled in
            if enabled {
                LoginItem.enableIfNeeded()
                // Neither path took: say so instead of leaving the tick on.
                if !LoginItem.isEnabled {
                    self?.settings.startAtLogin = false
                }
            } else {
                LoginItem.disable()
            }
        }

        breakWindow = BreakWindow()
        postureWindow = PostureWindow()
        postureWindow.onDismiss = { [weak self] in self?.postureDismissed() }
        applySpaceOption()

        appliedBreakInterval = settings.breakInterval
        appliedPostureInterval = settings.postureInterval
        untilBreak.reset(to: settings.breakInterval)
        untilPosture.reset(to: settings.postureInterval)

        if !settings.paused {
            untilBreak.start(at: now())
            if settings.postureEnabled {
                untilPosture.start(at: now())
            }
        }

        // Arm the login item once, for an installed copy. After that, a missing
        // item means you removed it, and it stays removed.
        if settings.startAtLogin {
            if LoginItem.isEnabled {
                // Repair a path left behind by a copy that has since moved,
                // and remember it was armed, so a later removal sticks.
                LoginItem.enableIfNeeded()
                settings.loginAttempted = true
            } else if settings.loginAttempted {
                settings.startAtLogin = false
            } else {
                LoginItem.enableIfNeeded()
                settings.loginAttempted = LoginItem.isEnabled
            }
        }

        let demo = ProcessInfo.processInfo.environment
        if demo["RESTEZ_DEMO_BREAK"] == "1" {
            demoShort = true
            untilBreak.reset(to: 8)
            untilBreak.start(at: now())
        }
        if demo["RESTEZ_DEMO_POSTURE"] == "1" {
            demoPosture = true
            untilPosture.reset(to: 6)
            untilPosture.start(at: now())
        }

        scheduleNextWake()
        refreshStatus()

        status.onUpdateRequested = { [weak self] in self?.updater.act() }
        updater.onChange = { [weak self] in self?.refreshUpdateRow() }
        refreshUpdateRow()
        startUpdateChecks()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: Updates

    private func startUpdateChecks() {
        // Let the app settle, then look once and every six hours after.
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
            guard let self else { return }
            self.updater.check()

            let timer = Timer(timeInterval: 6 * 60 * 60, repeats: true) { [weak self] _ in
                self?.updater.check()
            }
            timer.tolerance = 10 * 60
            RunLoop.main.add(timer, forMode: .common)
            self.updateTimer = timer
        }
    }

    private func refreshUpdateRow() {
        status.setUpdate(
            title: updater.menuTitle,
            enabled: updater.canAct,
            tooltip: updater.menuTooltip,
            muted: updater.isUpToDate
        )
    }

    // MARK: Heartbeat

    /// One timer, armed for the next moment something actually changes: a break
    /// due, a break over, a posture pill, or the minute number in the menu bar.
    /// Nothing runs in between, and a late wake still reads the right time
    /// because every countdown is measured from the clock.
    private func scheduleNextWake() {
        wake?.invalidate()
        wake = nil
        holdActivity(false)

        guard let delay = nextWakeDelay() else { return }

        let timer = Timer(fire: Date(timeIntervalSinceNow: delay), interval: 0, repeats: false) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = min(0.25, delay * 0.02)
        RunLoop.main.add(timer, forMode: .common)
        wake = timer
        holdActivity(true)
    }

    private func nextWakeDelay() -> TimeInterval? {
        switch mode {
        case .idle:
            guard !settings.paused, !suspended else { return nil }
            var delays: [TimeInterval] = []
            if let due = nextWake(for: untilBreak, labelEvery: 60) {
                delays.append(due)
            }
            if !postureVisible, let due = nextWake(for: untilPosture, labelEvery: .infinity) {
                delays.append(due)
            }
            return delays.min()
        case .resting:
            // A break you started by hand runs even while reminders are paused.
            guard !suspended else { return nil }
            return nextWake(for: breakTime, labelEvery: 1)
        case .done:
            // Demo only: the done card closes itself so a break keeps coming
            // back for testing without a click.
            return demoShort ? 4 : nil
        }
    }

    /// The sooner of "this countdown finishes" and "the number it feeds
    /// changes". A period of infinity means only the finish matters.
    private func nextWake(for countdown: Countdown, labelEvery period: TimeInterval) -> TimeInterval? {
        guard countdown.isRunning, countdown.remaining > 0 else { return nil }
        let remaining = countdown.remaining
        let toBoundary = remaining.truncatingRemainder(dividingBy: period)
        let toLabel = toBoundary > 0 ? toBoundary : min(period, remaining)
        return min(remaining, toLabel)
    }

    /// While a wake is pending, ask not to be napped, or the menu bar number
    /// and the break itself arrive late. This claims no CPU and allows sleep.
    private func holdActivity(_ on: Bool) {
        if on {
            guard activity == nil else { return }
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep,
                reason: "restez is waiting to remind you"
            )
        } else if let activity {
            ProcessInfo.processInfo.endActivity(activity)
            self.activity = nil
        }
    }

    private func tick() {
        wake = nil
        let stamp = now()

        switch mode {
        case .idle:
            untilBreak.tick(at: stamp)
            untilPosture.tick(at: stamp)
            if untilBreak.isFinished {
                // A paused app must not open a break by itself.
                if !settings.paused && !suspended {
                    beginBreak()
                }
            } else if untilPosture.isFinished && !postureVisible {
                showPosture()
            }
        case .resting:
            breakTime.tick(at: stamp)
            if breakTime.isFinished {
                mode = .done
                breakWindow.showDone(nextBreakMinutes: settings.breakIntervalMinutes)
                playEndChime()
            } else {
                breakWindow.update(remaining: breakTime.remaining, total: breakTotal)
            }
        case .done:
            // Reached only by the demo timer armed in nextWakeDelay().
            if demoShort {
                endBreak()
            }
        }

        refreshStatus()
        scheduleNextWake()
    }

    private func refreshStatus() {
        let text: String
        if settings.paused {
            text = "–"
        } else if mode == .idle {
            text = ClockText.minutesLeft(untilBreak.remaining)
        } else {
            text = "0"
        }
        status.setMinutes(text, paused: settings.paused)

        let icon: StatusItemController.Icon
        if mode != .idle {
            icon = .breakTime
        } else if postureVisible {
            icon = .posture
        } else {
            icon = .idle
        }
        status.setIcon(icon)
    }

    // MARK: Break

    private func beginBreak() {
        guard mode == .idle else { return }

        postureWindow.dismissImmediately()
        postureVisible = false

        let length = demoShort ? 5 : settings.breakLength
        breakTotal = length
        breakTime.reset(to: length)
        breakTime.start(at: now())
        mode = .resting

        breakWindow.show(
            tip: breakRotator.next(),
            totalSeconds: Int(length),
            nextBreakMinutes: settings.breakIntervalMinutes,
            onBack: { [weak self] in self?.endBreak() }
        )

        playBell()
        refreshStatus()
        scheduleNextWake()
    }

    private func endBreak() {
        guard mode != .idle else { return }
        breakWindow.close()
        mode = .idle

        let stamp = now()
        untilBreak.reset(to: demoShort ? 8 : settings.breakInterval)
        untilPosture.reset(to: postureInterval)
        if !settings.paused && !suspended {
            untilBreak.start(at: stamp)
            if postureInterval > 0 {
                untilPosture.start(at: stamp)
            }
        }
        refreshStatus()
        scheduleNextWake()
    }

    private func playBell() {
        guard settings.bellEnabled, let bell = NSSound(named: "Glass") else { return }
        bell.volume = 0.85
        bell.play()
        FileHandle.standardError.write(Data("restez: start bell\n".utf8))
    }

    /// Called when the break minute ends, while the user is looking away from
    /// the screen. Brighter than a tick, so it cuts through a room.
    private func playEndChime() {
        guard settings.bellEnabled, let chime = NSSound(named: "Hero") else { return }
        chime.volume = 0.85
        chime.play()
        FileHandle.standardError.write(Data("restez: end chime\n".utf8))
    }

    // MARK: Posture

    private func showPosture() {
        guard postureInterval > 0,
              mode == .idle, !postureVisible, !settings.paused, !suspended else { return }
        postureVisible = true
        untilPosture.pause()
        postureWindow.show(message: postureRotator.next())
        scheduleNextWake()
    }

    private func postureDismissed() {
        guard postureVisible else { return }
        postureVisible = false
        untilPosture.reset(to: postureInterval)
        if !settings.paused && !suspended && postureInterval > 0 {
            untilPosture.start(at: now())
        }
        refreshStatus()
        scheduleNextWake()
    }

    // MARK: Settings

    /// One option for the whole app: both reminders follow every desktop, or
    /// only the one you are on.
    private func applySpaceOption() {
        breakWindow.showOnAllDesktops = settings.showOnAllDesktops
        postureWindow.showOnAllDesktops = settings.showOnAllDesktops
    }

    private func applySettings() {
        let stamp = now()

        applySpaceOption()

        if appliedBreakInterval != settings.breakInterval {
            appliedBreakInterval = settings.breakInterval
            if mode == .idle {
                untilBreak.reset(to: settings.breakInterval)
                if !settings.paused && !suspended {
                    untilBreak.start(at: stamp)
                }
            }
        }

        if appliedPostureInterval != settings.postureInterval {
            appliedPostureInterval = settings.postureInterval
            untilPosture.reset(to: settings.postureInterval)
            if !settings.postureEnabled {
                postureWindow.dismissImmediately()
                postureVisible = false
            } else if !settings.paused && !suspended && !postureVisible {
                untilPosture.start(at: stamp)
            }
        }

        refreshStatus()
        scheduleNextWake()
    }

    private func pauseChanged() {
        let stamp = now()

        if settings.paused {
            untilBreak.pause()
            untilPosture.pause()
            breakTime.pause()
            postureWindow.dismissImmediately()
            postureVisible = false
            if mode != .idle {
                breakWindow.closeImmediately()
                mode = .idle
            }
            // The clock that opened this break is already at zero. Refill it, or
            // the next wake starts another break while the app is paused.
            if untilBreak.isFinished {
                untilBreak.reset(to: demoShort ? 8 : settings.breakInterval)
            }
        } else if !suspended {
            untilBreak.resume(at: stamp)
            untilPosture.resume(at: stamp)
            if mode == .resting {
                breakTime.resume(at: stamp)
            }
        }

        refreshStatus()
        scheduleNextWake()
    }

    // MARK: Sleep and lock

    private func observeWorkspace() {
        let center = NSWorkspace.shared.notificationCenter
        let suspending: [NSNotification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification,
            NSWorkspace.sessionDidResignActiveNotification
        ]
        let resuming: [NSNotification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification,
            NSWorkspace.sessionDidBecomeActiveNotification
        ]
        for name in suspending {
            center.addObserver(self, selector: #selector(handleSuspend), name: name, object: nil)
        }
        for name in resuming {
            center.addObserver(self, selector: #selector(handleResume), name: name, object: nil)
        }
    }

    @objc private func handleSuspend() {
        guard !suspended else { return }
        suspended = true
        untilBreak.pause()
        untilPosture.pause()
        breakTime.pause()
        postureWindow.dismissImmediately()
        postureVisible = false
        // A break that came due in the same instant must not greet you on wake.
        if mode == .idle, untilBreak.isFinished {
            untilBreak.reset(to: demoShort ? 8 : settings.breakInterval)
        }
        refreshStatus()
        scheduleNextWake()
    }

    @objc private func handleResume() {
        guard suspended else { return }
        suspended = false
        guard !settings.paused else { return }
        let stamp = now()
        untilBreak.resume(at: stamp)
        untilPosture.resume(at: stamp)
        if mode == .resting {
            breakTime.resume(at: stamp)
        }
        scheduleNextWake()
    }

    // MARK: Clock

    private func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}
