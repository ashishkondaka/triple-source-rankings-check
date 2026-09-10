import AppKit

// Top-level entry point. `main.swift` is used instead of `@main` so the
// activation policy is set before the app finishes launching, which keeps the
// agent out of the Dock and the ⌘-Tab switcher.
let app = NSApplication.shared
_ = app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
