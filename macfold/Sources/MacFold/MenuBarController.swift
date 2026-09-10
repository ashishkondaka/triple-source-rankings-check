import AppKit
import ServiceManagement

/// The status-bar item: the only UI this app has.
final class MenuBarController: NSObject, NSMenuDelegate {
    private let settings: Settings
    private let onPreview: () -> Void
    private let onRemoveOverlay: () -> Void
    private let statusItem: NSStatusItem
    private let lidSupported: Bool

    private let speeds: [(String, Double)] = [
        ("Quick (0.8s)", 0.8),
        ("Standard (1.15s)", 1.15),
        ("Cinematic (1.6s)", 1.6)
    ]

    init(settings: Settings,
         lidSupported: Bool,
         onPreview: @escaping () -> Void,
         onRemoveOverlay: @escaping () -> Void) {
        self.settings = settings
        self.lidSupported = lidSupported
        self.onPreview = onPreview
        self.onRemoveOverlay = onRemoveOverlay
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()

        if let button = statusItem.button {
            if let image = NSImage(systemSymbolName: "laptopcomputer", accessibilityDescription: "MacFold") {
                image.isTemplate = true
                button.image = image
            } else {
                button.title = "Fold"
            }
        }

        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    // MARK: - Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        menu.addItem(item(title: "Play transition now", action: #selector(preview)))
        menu.addItem(item(title: "Remove overlay", action: #selector(removeOverlay)))
        menu.addItem(.separator())

        menu.addItem(toggle(title: "Play on lid open", on: settings.enabled, action: #selector(toggleEnabled)))

        let styleItem = NSMenuItem(title: "Style", action: nil, keyEquivalent: "")
        let styleMenu = NSMenu()
        for style in FoldStyle.allCases {
            let entry = item(title: style.title, action: #selector(chooseStyle(_:)))
            entry.representedObject = style.rawValue
            entry.state = (settings.style == style) ? .on : .off
            styleMenu.addItem(entry)
        }
        styleItem.submenu = styleMenu
        menu.addItem(styleItem)

        let speedItem = NSMenuItem(title: "Speed", action: nil, keyEquivalent: "")
        let speedMenu = NSMenu()
        for (title, value) in speeds {
            let entry = item(title: title, action: #selector(chooseSpeed(_:)))
            entry.representedObject = value
            entry.state = abs(settings.duration - value) < 0.01 ? .on : .off
            speedMenu.addItem(entry)
        }
        speedItem.submenu = speedMenu
        menu.addItem(speedItem)

        menu.addItem(.separator())
        menu.addItem(toggle(title: "Only when the lid opens",
                            on: settings.onlyOnLidOpen,
                            action: #selector(toggleOnlyOnLidOpen)))
        menu.addItem(toggle(title: "Cover screen on sleep",
                            on: settings.prepareOnSleep,
                            action: #selector(togglePrepareOnSleep)))
        menu.addItem(toggle(title: "Open at login",
                            on: SMAppService.mainApp.status == .enabled,
                            action: #selector(toggleLoginItem)))

        if !lidSupported {
            menu.addItem(.separator())
            let note = NSMenuItem(
                title: "No lid state reported — falling back to wake events",
                action: nil,
                keyEquivalent: ""
            )
            note.isEnabled = false
            menu.addItem(note)
        }

        menu.addItem(.separator())
        menu.addItem(item(title: "Quit MacFold", action: #selector(quit)))
    }

    private func item(title: String, action: Selector) -> NSMenuItem {
        let entry = NSMenuItem(title: title, action: action, keyEquivalent: "")
        entry.target = self
        return entry
    }

    private func toggle(title: String, on: Bool, action: Selector) -> NSMenuItem {
        let entry = item(title: title, action: action)
        entry.state = on ? .on : .off
        return entry
    }

    // MARK: - Actions

    @objc private func preview() { onPreview() }
    @objc private func removeOverlay() { onRemoveOverlay() }
    @objc private func toggleEnabled() { settings.enabled.toggle() }
    @objc private func toggleOnlyOnLidOpen() { settings.onlyOnLidOpen.toggle() }
    @objc private func togglePrepareOnSleep() { settings.prepareOnSleep.toggle() }

    @objc private func chooseStyle(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let style = FoldStyle(rawValue: raw) else { return }
        settings.style = style
    }

    @objc private func chooseSpeed(_ sender: NSMenuItem) {
        guard let value = sender.representedObject as? Double else { return }
        settings.duration = value
    }

    @objc private func toggleLoginItem() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Could not change the login item"
            alert.informativeText = """
            \(error.localizedDescription)

            Login items only work for a bundled app in a stable location. Move \
            MacFold.app to /Applications and try again, or use the LaunchAgent \
            in scripts/ instead.
            """
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }

    @objc private func quit() {
        onRemoveOverlay()
        NSApp.terminate(nil)
    }
}
