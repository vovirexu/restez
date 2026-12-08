import AppKit
import RestezCore

/// The menu bar item: eye, minutes, and the whole control surface. Left or
/// right click opens the same menu — one place, no surprises.
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let settings: Settings
    private let menu = NSMenu()

    private let headerItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private var breakIntervalItems: [NSMenuItem] = []
    private var breakLengthItems: [NSMenuItem] = []
    private var postureItems: [NSMenuItem] = []
    private let pauseItem = NSMenuItem(title: "Pause reminders", action: nil, keyEquivalent: "")
    private let bellItem = NSMenuItem(title: "Bell at break", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Start at login", action: nil, keyEquivalent: "")

    var onPauseToggle: (() -> Void)?
    var onBreakNow: (() -> Void)?
    var onSettingsChanged: (() -> Void)?
    var onLoginChanged: ((Bool) -> Void)?

    init(settings: Settings) {
        self.settings = settings
        super.init()
        configureButton()
        buildMenu()
        item.menu = menu
    }

    // MARK: Button

    private func configureButton() {
        guard let button = item.button else { return }
        let image = NSImage(systemSymbolName: "eye", accessibilityDescription: "restez")
        image?.isTemplate = true
        button.image = image
        button.imagePosition = .imageLeading
        button.imageHugsTitle = true
        button.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        button.title = "20"
        button.toolTip = "restez"
    }

    func setMinutes(_ text: String, paused: Bool) {
        guard let button = item.button, button.title != text else { return }
        button.title = text
        button.appearsDisabled = paused
    }

    // MARK: Menu

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        headerItem.isEnabled = false
        menu.addItem(headerItem)
        menu.addItem(.separator())

        menu.addItem(submenu(title: "Break every", values: Settings.breakIntervals,
                            action: #selector(pickBreakInterval(_:)), into: &breakIntervalItems))
        menu.addItem(submenu(title: "Break length", values: Settings.breakLengths,
                            action: #selector(pickBreakLength(_:)), into: &breakLengthItems))
        menu.addItem(submenu(title: "Posture check", values: Settings.postureIntervals,
                            action: #selector(pickPostureInterval(_:)), into: &postureItems))
        menu.addItem(.separator())

        bellItem.target = self
        bellItem.action = #selector(toggleBell)
        menu.addItem(bellItem)

        loginItem.target = self
        loginItem.action = #selector(toggleLogin)
        menu.addItem(loginItem)
        menu.addItem(.separator())

        let breakNow = NSMenuItem(title: "Take a break now", action: #selector(takeBreakNow), keyEquivalent: "")
        breakNow.target = self
        menu.addItem(breakNow)

        pauseItem.target = self
        pauseItem.action = #selector(togglePause)
        menu.addItem(pauseItem)
        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit restez", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    private func submenu(title: String, values: [Int],
                         action: Selector, into storage: inout [NSMenuItem]) -> NSMenuItem {
        let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let child = NSMenu()
        for value in values {
            let entry = NSMenuItem(title: ClockText.length(value), action: action, keyEquivalent: "")
            entry.tag = value
            entry.target = self
            child.addItem(entry)
            storage.append(entry)
        }
        root.submenu = child
        return root
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        for entry in breakIntervalItems {
            entry.state = entry.tag == settings.breakIntervalMinutes ? .on : .off
        }
        for entry in breakLengthItems {
            entry.state = entry.tag == settings.breakLengthMinutes ? .on : .off
        }
        for entry in postureItems {
            entry.state = entry.tag == settings.postureIntervalMinutes ? .on : .off
        }
        bellItem.state = settings.bellEnabled ? .on : .off
        loginItem.state = settings.startAtLogin ? .on : .off
        pauseItem.title = settings.paused ? "Resume reminders" : "Pause reminders"
        headerItem.title = headerText
    }

    private var headerText: String {
        if settings.paused { return "Paused" }
        return "Break every \(settings.breakIntervalMinutes) minutes · "
            + "rest \(ClockText.length(settings.breakLengthMinutes))"
    }

    // MARK: Actions

    @objc private func pickBreakInterval(_ sender: NSMenuItem) {
        settings.breakIntervalMinutes = sender.tag
        onSettingsChanged?()
    }

    @objc private func pickBreakLength(_ sender: NSMenuItem) {
        settings.breakLengthMinutes = sender.tag
        onSettingsChanged?()
    }

    @objc private func pickPostureInterval(_ sender: NSMenuItem) {
        settings.postureIntervalMinutes = sender.tag
        onSettingsChanged?()
    }

    @objc private func toggleBell() {
        settings.bellEnabled.toggle()
    }

    @objc private func toggleLogin() {
        let enabled = !settings.startAtLogin
        settings.startAtLogin = enabled
        onLoginChanged?(enabled)
    }

    @objc private func takeBreakNow() {
        onBreakNow?()
    }

    @objc private func togglePause() {
        settings.paused.toggle()
        onPauseToggle?()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
