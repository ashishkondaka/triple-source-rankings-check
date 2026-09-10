import AppKit

/// Owns one borderless, click-through overlay window per display and drives
/// their scenes in lock-step.
final class OverlayController {
    private let settings: Settings
    private var windows: [NSWindow] = []
    private var scenes: [FoldScene] = []

    private(set) var isShowing = false
    private(set) var isPlaying = false
    private var isDismissing = false
    /// Bumped on every teardown so timers from a previous presentation cannot
    /// tear down the next one.
    private var generation = 0

    init(settings: Settings) {
        self.settings = settings
    }

    // MARK: - Presenting

    /// Puts the overlay up in its covered state, ready for `play()`.
    func showClosed(style: FoldStyle? = nil) {
        let style = style ?? settings.style
        guard !isPlaying else { return }
        // Cancel a fade that is still in flight so its timer cannot tear down
        // the overlay we are about to put up.
        if isDismissing { teardown() }

        if isShowing {
            // Already up: re-lay-out and re-pose in case the style changed
            // under us (the hinge edge differs between styles).
            for scene in scenes {
                scene.relayout(style: style)
                scene.setInitialPose(style: style)
            }
            return
        }

        teardown()
        for screen in NSScreen.screens {
            let scene = FoldScene()
            let window = makeWindow(for: screen, scene: scene)
            scene.layout(size: screen.frame.size, style: style)
            scene.setInitialPose(style: style)
            window.orderFrontRegardless()
            windows.append(window)
            scenes.append(scene)
        }
        isShowing = !windows.isEmpty
    }

    private func makeWindow(for screen: NSScreen, scene: FoldScene) -> NSWindow {
        let window = NSWindow(
            contentRect: screen.frame,
            styleMask: .borderless,
            backing: .buffered,
            defer: false,
            screen: screen
        )
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        // Above everything a normal app can put on screen — but still below the
        // login window, which is why a locked screen defers the transition.
        window.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        window.setFrame(screen.frame, display: false)

        let view = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.addSublayer(scene.root)
        window.contentView = view
        return window
    }

    // MARK: - Playing

    func play(completion: (() -> Void)? = nil) {
        guard !isPlaying else { return }
        // A lid open landing mid-dismiss should win: drop the fading overlay
        // and start the transition from a fresh covered screen.
        if isDismissing { teardown() }
        let style = settings.style
        let duration = settings.duration

        if !isShowing {
            showClosed(style: style)
            // One frame of the covered state before the hinge moves, so the
            // transition never starts mid-swing.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.runAnimation(style: style, duration: duration, completion: completion)
            }
            return
        }
        // Already covered — but the style may have changed while we slept, so
        // re-pose to it before the hinge moves.
        showClosed(style: style)
        runAnimation(style: style, duration: duration, completion: completion)
    }

    private func runAnimation(style: FoldStyle, duration: Double, completion: (() -> Void)?) {
        guard isShowing, !scenes.isEmpty else {
            completion?()
            return
        }
        isPlaying = true

        let generation = self.generation
        let done = { [weak self] in
            guard let self, self.generation == generation else { return }
            self.isPlaying = false
            self.teardown()
            completion?()
        }

        for scene in scenes {
            scene.play(style: style, duration: duration, completion: {})
        }
        // A single timer drives teardown so displays finishing at slightly
        // different times cannot leave a window behind.
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.05, execute: done)
        // Failsafe: never leave the screen covered if something above goes wrong.
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 4.0, execute: done)
    }

    // MARK: - Dismissing

    /// Fades the covered overlay away without playing the transition — used
    /// when a wake turns out not to be a lid open.
    func dismiss(animated: Bool = true) {
        guard isShowing, !isPlaying, !isDismissing else { return }
        guard animated, !scenes.isEmpty else {
            teardown()
            return
        }
        isDismissing = true
        let generation = self.generation
        for scene in scenes { scene.fadeOut(duration: 0.25, completion: {}) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
            guard let self, self.generation == generation, self.isDismissing else { return }
            self.teardown()
        }
    }

    func teardown() {
        generation &+= 1
        isDismissing = false
        for window in windows {
            window.orderOut(nil)
            window.contentView = nil
        }
        windows.removeAll()
        scenes.removeAll()
        isShowing = false
    }

    /// Displays were added, removed or rearranged.
    func screenConfigurationChanged() {
        guard isShowing, !isPlaying else { return }
        let style = settings.style
        teardown()
        showClosed(style: style)
    }
}
