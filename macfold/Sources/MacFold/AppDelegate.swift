import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let settings = Settings()
    private lazy var overlay = OverlayController(settings: settings)
    private var lidMonitor: LidMonitor?
    private var menuBar: MenuBarController?

    private var screenIsLocked = false
    private var pendingPlay = false
    private var scheduledPlay: DispatchWorkItem?
    private var wakeFailsafe: DispatchWorkItem?
    private var lockedTimeout: DispatchWorkItem?
    private var lastPlayStarted: Date?

    /// A wake that is not a lid open should not leave the screen covered.
    private let wakeFailsafeSeconds: TimeInterval = 12
    /// How long a transition may stay armed while the screen is locked.
    private let lockedTimeoutSeconds: TimeInterval = 300
    /// Ignore repeat triggers this close to one we already honoured.
    private let retriggerGuardSeconds: TimeInterval = 3

    func applicationDidFinishLaunching(_ notification: Notification) {
        lidMonitor = LidMonitor { [weak self] event in
            self?.handleLid(event)
        }

        menuBar = MenuBarController(
            settings: settings,
            lidSupported: lidMonitor?.reportsClamshellState ?? false,
            onPreview: { [weak self] in self?.play(force: true) },
            onRemoveOverlay: { [weak self] in self?.cancelEverything() }
        )

        let workspace = NSWorkspace.shared.notificationCenter
        workspace.addObserver(self, selector: #selector(willSleep(_:)),
                              name: NSWorkspace.willSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(willSleep(_:)),
                              name: NSWorkspace.screensDidSleepNotification, object: nil)
        workspace.addObserver(self, selector: #selector(didWake(_:)),
                              name: NSWorkspace.didWakeNotification, object: nil)
        workspace.addObserver(self, selector: #selector(didWake(_:)),
                              name: NSWorkspace.screensDidWakeNotification, object: nil)

        let distributed = DistributedNotificationCenter.default()
        distributed.addObserver(self, selector: #selector(screenLocked(_:)),
                                name: NSNotification.Name("com.apple.screenIsLocked"), object: nil)
        distributed.addObserver(self, selector: #selector(screenUnlocked(_:)),
                                name: NSNotification.Name("com.apple.screenIsUnlocked"), object: nil)

        NotificationCenter.default.addObserver(
            self, selector: #selector(screensChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification, object: nil
        )

        if CommandLine.arguments.contains("--preview") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                guard let self else { return }
                self.overlay.play { NSApp.terminate(nil) }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        overlay.teardown()
    }

    // MARK: - Power events

    @objc private func willSleep(_ notification: Notification) {
        guard settings.enabled, settings.prepareOnSleep else { return }
        // Going to sleep already covered means the unfold starts from black
        // instead of flashing the desktop on wake.
        overlay.showClosed()
    }

    @objc private func didWake(_ notification: Notification) {
        // The clamshell property can lag the wake notification.
        lidMonitor?.refreshRepeatedly()

        let lidOpen = lidMonitor?.isLidOpen ?? true
        if settings.enabled && (!settings.onlyOnLidOpen || lidOpen) {
            requestPlay(delay: 0.35)
        } else {
            // Might still be a clamshell wake with the lid opening a moment
            // later — LidMonitor will say so. Until then, arm the failsafe.
            scheduleWakeFailsafe()
        }
    }

    private func handleLid(_ event: LidEvent) {
        switch event {
        case .opened:
            guard settings.enabled else { return }
            requestPlay(delay: 0.35)
        case .closed:
            break
        }
    }

    @objc private func screenLocked(_ notification: Notification) {
        screenIsLocked = true
    }

    @objc private func screenUnlocked(_ notification: Notification) {
        screenIsLocked = false
        guard pendingPlay else { return }
        pendingPlay = false
        lockedTimeout?.cancel()
        requestPlay(delay: 0.3)
    }

    @objc private func screensChanged(_ notification: Notification) {
        overlay.screenConfigurationChanged()
    }

    // MARK: - Triggering

    private func requestPlay(delay: TimeInterval) {
        guard settings.enabled else { return }
        if let last = lastPlayStarted, Date().timeIntervalSince(last) < retriggerGuardSeconds { return }

        cancelWakeFailsafe()

        // The overlay sits below the login window, so playing now would be
        // invisible. Hold it until the screen is unlocked.
        if screenIsLocked {
            pendingPlay = true
            armLockedTimeout()
            return
        }

        scheduledPlay?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.play() }
        scheduledPlay = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func play(force: Bool = false) {
        if !force {
            guard settings.enabled else { return }
        }
        lastPlayStarted = Date()
        overlay.play()
    }

    // MARK: - Failsafes

    private func scheduleWakeFailsafe() {
        cancelWakeFailsafe()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            guard !self.pendingPlay, !self.overlay.isPlaying else { return }
            self.overlay.dismiss()
        }
        wakeFailsafe = work
        DispatchQueue.main.asyncAfter(deadline: .now() + wakeFailsafeSeconds, execute: work)
    }

    private func cancelWakeFailsafe() {
        wakeFailsafe?.cancel()
        wakeFailsafe = nil
    }

    private func armLockedTimeout() {
        lockedTimeout?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.pendingPlay else { return }
            self.pendingPlay = false
            self.overlay.dismiss()
        }
        lockedTimeout = work
        DispatchQueue.main.asyncAfter(deadline: .now() + lockedTimeoutSeconds, execute: work)
    }

    /// Panic button from the menu: drop the overlay and forget every pending
    /// trigger.
    private func cancelEverything() {
        scheduledPlay?.cancel()
        scheduledPlay = nil
        pendingPlay = false
        cancelWakeFailsafe()
        lockedTimeout?.cancel()
        // Unconditional: this is the panic button, so it has to work even
        // mid-transition.
        overlay.teardown()
    }
}
