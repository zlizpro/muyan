import AppKit

// SlideDeck entry point. The AppKit application is created in main and the
// delegate wires up menus + windows.
let delegate = AppDelegate()
let app = NSApplication.shared
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
