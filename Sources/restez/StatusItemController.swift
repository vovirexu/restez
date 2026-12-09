import AppKit
import RestezCore

/// The menu bar item: eye, minutes, and the whole control surface. Left or
/// right click opens the same menu — one place, no surprises.
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let settings: Settings
    private let menu = NSMenu()

    private var breakIntervalItems: [NSMenuItem] = []
    private var breakLengthItems: [NSMenuItem] = []
    private var postureItems: [NSMenuItem] = []
    private let updateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause reminders", action: nil, keyEquivalent: "")
    private let bellItem = NSMenuItem(title: "Bell at break", action: nil, keyEquivalent: "")
    private let allDesktopsItem = NSMenuItem(title: "Show on all desktops", action: nil, keyEquivalent: "")
    private let loginItem = NSMenuItem(title: "Start at login", action: nil, keyEquivalent: "")
    private var breakRoot: NSMenuItem?
    private var lengthRoot: NSMenuItem?
    private var postureRoot: NSMenuItem?

    var onPauseToggle: (() -> Void)?
    var onBreakNow: (() -> Void)?
    var onSettingsChanged: (() -> Void)?
    var onLoginChanged: ((Bool) -> Void)?
    var onUpdateRequested: (() -> Void)?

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

    /// The version and update state, last row before Quit.
    func setUpdate(title: String, enabled: Bool, tooltip: String?) {
        updateItem.title = title
        updateItem.isEnabled = enabled
        updateItem.toolTip = tooltip
    }

    // MARK: Menu

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        breakRoot = submenu(title: "Break every", values: Settings.breakIntervals,
                            action: #selector(pickBreakInterval(_:)), into: &breakIntervalItems)
        lengthRoot = submenu(title: "Break length", values: Settings.breakLengths,
                             action: #selector(pickBreakLength(_:)), into: &breakLengthItems)
        postureRoot = submenu(title: "Posture check", values: Settings.postureIntervals,
                              action: #selector(pickPostureInterval(_:)), into: &postureItems)
        for root in [breakRoot, lengthRoot, postureRoot].compactMap({ $0 }) {
            menu.addItem(root)
        }
        menu.addItem(.separator())

        allDesktopsItem.target = self
        allDesktopsItem.action = #selector(toggleAllDesktops)
        menu.addItem(allDesktopsItem)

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

        updateItem.target = self
        updateItem.action = #selector(requestUpdate)
        menu.addItem(updateItem)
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
        bellItem.attributedTitle = nil
        loginItem.attributedTitle = nil
        bellItem.state = settings.bellEnabled ? .on : .off
        allDesktopsItem.state = settings.showOnAllDesktops ? .on : .off
        loginItem.state = settings.startAtLogin ? .on : .off
        pauseItem.title = settings.paused ? "Resume reminders" : "Pause reminders"

        breakRoot?.attributedTitle = valueTitle(
            "Break every", value: "\(settings.breakIntervalMinutes) min"
        )
        lengthRoot?.attributedTitle = valueTitle(
            "Break length", value: "\(settings.breakLengthMinutes) min"
        )
        postureRoot?.attributedTitle = valueTitle(
            "Posture check", value: "\(settings.postureIntervalMinutes) min"
        )
    }

    /// Menu row with its current value trailing in a quieter colour, so the
    /// setting reads at a glance without a header line.
    private func valueTitle(_ title: String, value: String) -> NSAttributedString {
        let font = NSFont.menuFont(ofSize: 0)
        let result = NSMutableAttributedString(
            string: title + "  ",
            attributes: [.font: font, .foregroundColor: NSColor.labelColor]
        )
        result.append(NSAttributedString(
            string: value,
            attributes: [.font: font, .foregroundColor: NSColor.secondaryLabelColor]
        ))
        return result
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

    @objc private func toggleAllDesktops() {
        settings.showOnAllDesktops.toggle()
        onSettingsChanged?()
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

    @objc private func requestUpdate() {
        onUpdateRequested?()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
