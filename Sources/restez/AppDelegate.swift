import AppKit
import RestezCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum Mode {
        case idle       // counting down to the next break
        case resting    // card is up, break minute running
        case done       // break minute over, waiting for the click
    }

    private let settings = Settings()
    private var status: StatusItemController!
    private var breakWindow: BreakWindow!
    private var postureWindow: PostureWindow!

    private var untilBreak = Countdown(interval: 20 * 60)
    private var breakTime = Countdown(interval: 60)
    private var untilPosture = Countdown(interval: 5 * 60)
    private var breakRotator = Rotator(Lines.breakTips)
    private var postureRotator = Rotator(Lines.posture)

    private var ticker: Timer?
    private var mode: Mode = .idle
    private var suspended = false
    private var postureVisible = false
    private var breakTotal: TimeInterval = 60

    private var appliedBreakInterval: TimeInterval = 0
    private var appliedPostureInterval: TimeInterval = 0
    private var demoShort = false
    private var demoPosture = false
    private var doneSince: TimeInterval?

    private var postureInterval: TimeInterval {
        demoPosture ? 6 : settings.postureInterval
    }

    // MARK: Launch

    func applicationDidFinishLaunching(_ notification: Notification) {
        if NSRunningApplication.runningApplications(withBundleIdentifier: "app.restez").count > 1 {
            NSApp.terminate(nil)
            return
        }

        observeWorkspace()

        status = StatusItemController(settings: settings)
        status.onPauseToggle = { [weak self] in self?.pauseChanged() }
        status.onBreakNow = { [weak self] in self?.beginBreak() }
        status.onSettingsChanged = { [weak self] in self?.applySettings() }
        status.onLoginChanged = { enabled in
            enabled ? LoginItem.enableIfNeeded() : LoginItem.disable()
        }

        breakWindow = BreakWindow()
        postureWindow = PostureWindow()
        postureWindow.onDismiss = { [weak self] in self?.postureDismissed() }

        appliedBreakInterval = settings.breakInterval
        appliedPostureInterval = settings.postureInterval
        untilBreak.reset(to: settings.breakInterval)
        untilPosture.reset(to: settings.postureInterval)

        if !settings.paused {
            untilBreak.start(at: now())
            untilPosture.start(at: now())
        }

        if settings.startAtLogin {
            LoginItem.enableIfNeeded()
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

        startTicking()
        refreshStatus()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    // MARK: Heartbeat

    private func startTicking() {
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = 0.02
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func tick() {
        let stamp = now()

        switch mode {
        case .idle:
            untilBreak.tick(at: stamp)
            untilPosture.tick(at: stamp)
            if untilBreak.isFinished {
                beginBreak()
            } else if untilPosture.isFinished && !postureVisible {
                showPosture()
            }
        case .resting:
            breakTime.tick(at: stamp)
            if breakTime.isFinished {
                mode = .done
                breakWindow.showDone()
                playEndChime()
            } else {
                breakWindow.update(remaining: breakTime.remaining, total: breakTotal)
            }
        case .done:
            // In the demo loop, close by itself so a break keeps coming back
            // for testing without a click.
            if demoShort {
                if doneSince == nil {
                    doneSince = stamp
                } else if stamp - (doneSince ?? stamp) > 4 {
                    doneSince = nil
                    endBreak()
                }
            }
            break
        }

        refreshStatus()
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
            untilPosture.start(at: stamp)
        }
        refreshStatus()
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
        guard mode == .idle, !postureVisible, !settings.paused, !suspended else { return }
        postureVisible = true
        untilPosture.pause()
        postureWindow.show(message: postureRotator.next())
    }

    private func postureDismissed() {
        guard postureVisible else { return }
        postureVisible = false
        untilPosture.reset(to: postureInterval)
        if !settings.paused && !suspended {
            untilPosture.start(at: now())
        }
    }

    // MARK: Settings

    private func applySettings() {
        let stamp = now()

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
            if !settings.paused && !suspended && !postureVisible {
                untilPosture.start(at: stamp)
            }
        }

        refreshStatus()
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
        } else if !suspended {
            untilBreak.resume(at: stamp)
            untilPosture.resume(at: stamp)
            if mode == .resting {
                breakTime.resume(at: stamp)
            }
        }

        refreshStatus()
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
    }

    // MARK: Clock

    private func now() -> TimeInterval {
        ProcessInfo.processInfo.systemUptime
    }
}
