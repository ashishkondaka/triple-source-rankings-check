import Foundation

enum FoldStyle: String, CaseIterable {
    /// The screen splits down the middle and the two halves swing open into
    /// depth, like a foldable being opened.
    case unfoldOpen
    /// The screen starts creased toward the viewer and flattens out, like a
    /// foldable's inner display settling flat.
    case creaseFlatten

    var title: String {
        switch self {
        case .unfoldOpen: return "Unfold open"
        case .creaseFlatten: return "Crease flatten"
        }
    }
}

/// Thin, typed wrapper over `UserDefaults`. Every knob the menu bar exposes
/// lives here so the animation code never touches defaults directly.
final class Settings {
    private let defaults: UserDefaults

    private enum Key {
        static let enabled = "enabled"
        static let style = "style"
        static let duration = "duration"
        static let onlyOnLidOpen = "onlyOnLidOpen"
        static let prepareOnSleep = "prepareOnSleep"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.enabled: true,
            Key.style: FoldStyle.unfoldOpen.rawValue,
            Key.duration: 1.15,
            Key.onlyOnLidOpen: true,
            Key.prepareOnSleep: true
        ])
    }

    /// Master switch. When off, nothing is drawn and no overlay is prepared.
    var enabled: Bool {
        get { defaults.bool(forKey: Key.enabled) }
        set { defaults.set(newValue, forKey: Key.enabled) }
    }

    var style: FoldStyle {
        get { FoldStyle(rawValue: defaults.string(forKey: Key.style) ?? "") ?? .unfoldOpen }
        set { defaults.set(newValue.rawValue, forKey: Key.style) }
    }

    /// Clamped to a sane range so a bad value can never leave the screen
    /// covered for long.
    var duration: Double {
        get { min(max(defaults.double(forKey: Key.duration), 0.4), 3.0) }
        set { defaults.set(newValue, forKey: Key.duration) }
    }

    /// When true, waking by keyboard/power button with the lid already open
    /// does not play the transition.
    var onlyOnLidOpen: Bool {
        get { defaults.bool(forKey: Key.onlyOnLidOpen) }
        set { defaults.set(newValue, forKey: Key.onlyOnLidOpen) }
    }

    /// Put the (opaque, closed) overlay up on sleep so the unfold starts from a
    /// covered screen instead of flashing the desktop first.
    var prepareOnSleep: Bool {
        get { defaults.bool(forKey: Key.prepareOnSleep) }
        set { defaults.set(newValue, forKey: Key.prepareOnSleep) }
    }
}
