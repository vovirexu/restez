import AppKit
import SwiftUI

/// A hosting view that lets the first click land, even when the app is not
/// frontmost. Without this, a glass card would eat one click just to focus.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    var onMouseDown: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if let onMouseDown {
            onMouseDown()
        } else {
            super.mouseDown(with: event)
        }
    }
}

/// Shared window personality: no chrome, no focus stealing, floats on every
/// Space, above normal windows, cannot be closed from the title bar because
/// it has none.
class GlassPanel: NSPanel {
    init(size: NSSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        becomesKeyOnlyIfNeeded = true
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Break window

final class BreakWindow {
    let model = BreakModel()

    private let panel = GlassPanel(size: NSSize(width: 420, height: 300))
    private let host: FirstMouseHostingView<BreakView>
    private(set) var isVisible = false

    init() {
        host = FirstMouseHostingView(rootView: BreakView(model: model))
        panel.contentView = host
    }

    func show(tip: String, totalSeconds: Int, nextBreakMinutes: Int, onBack: @escaping () -> Void) {
        model.tip = tip
        model.totalSeconds = totalSeconds
        model.secondsLeft = totalSeconds
        model.nextBreakMinutes = nextBreakMinutes
        model.isDone = false
        // A fresh card starts with a full bar, not last break's near-empty one.
        model.fraction = 1
        model.appeared = false
        model.onBack = onBack

        panel.setContentSize(host.fittingSize)
        centerOnPointerScreen()
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        isVisible = true

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.2
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        DispatchQueue.main.async { [weak self] in
            self?.model.appeared = true
        }
    }

    func update(remaining: TimeInterval, total: TimeInterval) {
        let seconds = Int(ceil(remaining))
        if model.secondsLeft != seconds {
            model.secondsLeft = seconds
        }
        let fraction = total > 0 ? min(1, max(0, remaining / total)) : 0
        model.fraction = fraction
    }

    func showDone(nextBreakMinutes: Int) {
        // Read the interval now, so the card cannot name a gap that changed
        // while the break was running.
        model.nextBreakMinutes = nextBreakMinutes
        model.isDone = true
        // The done body is a little taller. Re-measure and re-center so the card
        // grows around its middle instead of pushing down off center.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isVisible else { return }
            self.panel.setContentSize(self.host.fittingSize)
            self.centerOnPointerScreen()
        }
    }

    func close() {
        guard isVisible else { return }
        isVisible = false
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            // A newer card may have taken the window meanwhile.
            guard let self, !self.isVisible else { return }
            self.panel.orderOut(nil)
        })
    }

    func closeImmediately() {
        guard isVisible else { return }
        isVisible = false
        panel.orderOut(nil)
    }

    private func centerOnPointerScreen() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let screen else { return }
        let frame = screen.frame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: frame.midX - size.width / 2,
            y: frame.midY - size.height / 2
        ))
    }
}

// MARK: - Posture window

final class PostureWindow {
    /// How long an untouched pill waits before fading on its own, so a stale
    /// reminder never sits over your work.
    private static let untouchedLifetime: TimeInterval = 120

    private let panel = GlassPanel(size: NSSize(width: 320, height: 60))
    private var model = PostureModel(message: "")
    private var host: FirstMouseHostingView<PostureView>
    private var fadeWork: DispatchWorkItem?
    private var generation = 0
    private(set) var isVisible = false
    var onDismiss: (() -> Void)?

    init() {
        host = FirstMouseHostingView(rootView: PostureView(model: model))
        panel.hasShadow = false
        panel.contentView = host
        host.onMouseDown = { [weak self] in
            self?.dismiss()
        }
    }

    func show(message: String) {
        generation += 1
        let mine = generation
        // Brand new model and view every time: no animation or text from the
        // previous reminder can carry over and ghost into this one.
        model = PostureModel(message: message)
        host.rootView = PostureView(model: model)
        host.layoutSubtreeIfNeeded()
        panel.setContentSize(host.fittingSize)
        let restingFrame = frameUnderNotch()

        panel.setFrame(restingFrame, display: false)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        isVisible = true

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.55
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self, self.generation == mine else { return }
            self.model.glow = true
        }

        fadeWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.dismiss()
        }
        fadeWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.untouchedLifetime, execute: work)
    }

    func dismiss() {
        guard isVisible else { return }
        isVisible = false
        fadeWork?.cancel()
        fadeWork = nil

        let mine = generation
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            // A newer pill may have taken over the window meanwhile.
            guard let self, self.generation == mine, !self.isVisible else { return }
            self.panel.orderOut(nil)
        })

        onDismiss?()
    }

    func dismissImmediately() {
        guard isVisible else { return }
        isVisible = false
        fadeWork?.cancel()
        fadeWork = nil
        panel.orderOut(nil)
        onDismiss?()
    }

    private func frameUnderNotch() -> NSRect {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let screen else { return panel.frame }

        let size = panel.frame.size
        let notchInset = screen.safeAreaInsets.top
        let top: CGFloat = notchInset > 0
            ? screen.frame.maxY - notchInset
            : screen.visibleFrame.maxY
        let gap: CGFloat = 16
        // The room the dot's own shadow needs, cancelled here so the visible
        // pill sits the gap below the menu bar.
        let haloMargin: CGFloat = 14

        return NSRect(
            x: screen.frame.midX - size.width / 2,
            y: top - gap - size.height + haloMargin,
            width: size.width,
            height: size.height
        )
    }
}
