import AppKit
import RestezCore

/// The menu bar item: eye, minutes, and the whole control surface. Left or
/// right click opens the same menu — one place, no surprises.
final class StatusItemController: NSObject, NSMenuDelegate {
    /// What the menu bar glyph says at a glance: nothing special, a break is
    /// running, or a posture check is asking for you.
    enum Icon {
        case idle
        case breakTime
        case posture
    }

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let settings: Settings
    private let menu = NSMenu()

    private var breakIntervalItems: [NSMenuItem] = []
    private var breakLengthItems: [NSMenuItem] = []
    private var postureItems: [NSMenuItem] = []
    private var currentIcon: Icon = .idle
    private var iconTimer: Timer?
    private let updateItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    private let pauseItem = NSMenuItem(title: "Pause reminders", action: nil, keyEquivalent: "")
    private let bellItem = NSMenuItem(title: "Sound cues", action: nil, keyEquivalent: "")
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
        let image = Self.symbol("eye")
        button.image = image
        button.imagePosition = .imageLeading
        button.imageHugsTitle = true
        button.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        button.title = "20"
        button.toolTip = "restez"
    }

    // MARK: Icon

    private static func symbol(_ name: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: "restez")
        image?.isTemplate = true
        return image
    }

    private func image(for icon: Icon) -> NSImage? {
        switch icon {
        case .idle: return Self.symbol("eye")
        case .breakTime: return Self.symbol("eye.half.closed")
        case .posture: return Self.symbol("figure.stand")
        }
    }

    /// Swap the glyph with a short cross-fade, so the eye closing reads as one
    /// movement instead of a flicker. A desk that asked for reduced motion gets
    /// the plain swap.
    func setIcon(_ icon: Icon) {
        guard icon != currentIcon else { return }
        let previous = image(for: currentIcon)
        let next = image(for: icon)
        currentIcon = icon

        iconTimer?.invalidate()
        iconTimer = nil

        guard let button = item.button else { return }
        guard let previous, let next,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        else {
            button.image = next
            return
        }

        let frames = Self.blend(from: previous, to: next)
        var index = 0
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] timer in
            guard let self, let button = self.item.button else {
                timer.invalidate()
                return
            }
            button.image = frames[index]
            index += 1
            if index == frames.count {
                timer.invalidate()
                self.iconTimer = nil
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        iconTimer = timer
    }

    /// Frames that dissolve one glyph into the other. Drawn as template images,
    /// so the menu bar keeps tinting them the way it tints the first one.
    private static func blend(from: NSImage, to: NSImage) -> [NSImage] {
        let steps = 14
        let size = NSSize(
            width: max(from.size.width, to.size.width),
            height: max(from.size.height, to.size.height)
        )
        return (1...steps).map { step in
            let linear = CGFloat(step) / CGFloat(steps)
            // Smooth in and out, so neither glyph pops at the ends.
            let progress = linear * linear * (3 - 2 * linear)
            let frame = NSImage(size: size, flipped: false) { rect in
                // Each glyph keeps its own proportions; only the alpha changes.
                let toRect = NSRect(
                    x: (size.width - to.size.width) / 2,
                    y: (size.height - to.size.height) / 2,
                    width: to.size.width, height: to.size.height
                )
                let fromRect = NSRect(
                    x: (size.width - from.size.width) / 2,
                    y: (size.height - from.size.height) / 2,
                    width: from.size.width, height: from.size.height
                )
                to.draw(in: toRect, from: .zero, operation: .sourceOver, fraction: progress)
                from.draw(in: fromRect, from: .zero, operation: .sourceOver, fraction: 1 - progress)
                return true
            }
            frame.isTemplate = true
            return frame
        }
    }

    func setMinutes(_ text: String, paused: Bool) {
        guard let button = item.button, button.title != text else { return }
        button.title = text
        button.appearsDisabled = paused
    }

    /// The version and update state, last row of the menu. While the app is
    /// current the row is quietly gray; when a release waits it reads plainly.
    func setUpdate(title: String, enabled: Bool, tooltip: String?, muted: Bool) {
        updateItem.title = title
        updateItem.isEnabled = enabled
        updateItem.toolTip = tooltip
        updateItem.attributedTitle = muted ? mutedTitle(title) : nil
    }

    private func mutedTitle(_ title: String) -> NSAttributedString {
        NSAttributedString(
            string: title,
            attributes: [
                .font: NSFont.menuFont(ofSize: 0),
                .foregroundColor: NSColor.secondaryLabelColor
            ]
        )
    }

    // MARK: Menu

    private func buildMenu() {
        menu.delegate = self
        menu.autoenablesItems = false

        breakRoot = submenu(title: "Break every", values: Settings.breakIntervals,
                            label: { ClockText.length($0) },
                            action: #selector(pickBreakInterval(_:)), into: &breakIntervalItems)
        lengthRoot = submenu(title: "Break length", values: Settings.breakLengths,
                             label: { ClockText.length(seconds: $0) },
                             action: #selector(pickBreakLength(_:)), into: &breakLengthItems)
        postureRoot = submenu(title: "Posture check", values: Settings.postureIntervals,
                              label: { $0 == 0 ? "Off" : ClockText.length($0) },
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

        let quit = NSMenuItem(title: "Quit restez", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        updateItem.target = self
        updateItem.action = #selector(requestUpdate)
        menu.addItem(.separator())
        menu.addItem(updateItem)
    }

    private func submenu(title: String, values: [Int], label: (Int) -> String,
                         action: Selector, into storage: inout [NSMenuItem]) -> NSMenuItem {
        let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let child = NSMenu()
        for value in values {
            let entry = NSMenuItem(title: label(value), action: action, keyEquivalent: "")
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
            entry.state = entry.tag == settings.breakLengthSeconds ? .on : .off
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
            "Break length", value: ClockText.length(seconds: settings.breakLengthSeconds)
        )
        postureRoot?.attributedTitle = valueTitle(
            "Posture check",
            value: settings.postureEnabled
                ? "\(settings.postureIntervalMinutes) min"
                : "Off"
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
        settings.breakLengthSeconds = sender.tag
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
