import Foundation

/// Central app settings, persisted in UserDefaults.
enum SettingsStore {
    private static var defaults: UserDefaults { UserDefaults.standard }

    private enum Key {
        static let defaultTheme = "muyan.defaultTheme"
        static let defaultTransition = "muyan.defaultTransition"
        static let defaultSlideNumber = "muyan.defaultSlideNumber"
        static let editorFontSize = "muyan.editorFontSize"
        static let autosave = "muyan.autosave"
    }

    static var defaultTheme: String {
        get { defaults.string(forKey: Key.defaultTheme) ?? "black" }
        set { defaults.set(newValue, forKey: Key.defaultTheme) }
    }

    static var defaultTransition: String {
        get { defaults.string(forKey: Key.defaultTransition) ?? "slide" }
        set { defaults.set(newValue, forKey: Key.defaultTransition) }
    }

    static var defaultSlideNumber: String {
        get { defaults.string(forKey: Key.defaultSlideNumber) ?? "c/t" }
        set { defaults.set(newValue, forKey: Key.defaultSlideNumber) }
    }

    static var editorFontSize: Double {
        get {
            let v = defaults.double(forKey: Key.editorFontSize)
            return v >= 10 && v <= 22 ? v : 13
        }
        set { defaults.set(newValue, forKey: Key.editorFontSize) }
    }

    static var autosave: Bool {
        get { defaults.object(forKey: Key.autosave) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.autosave) }
    }
}

extension Notification.Name {
    /// Posted when the editor font size changes (live re-highlight).
    static let muyanEditorFontChanged = Notification.Name("muyan.editorFontChanged")
}
