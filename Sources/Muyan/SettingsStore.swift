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
        static let editorFontFamily = "muyan.editorFontFamily"
        static let editorLineHeight = "muyan.editorLineHeight"
        static let editorDark = "muyan.editorDark"
        static let cleanOnSave = "muyan.cleanOnSave"
        static let spellCheck = "muyan.spellCheck"
        static let appearance = "muyan.appearance"
        static let presentationSplitVertical = "muyan.presentSplitVertical"
        static let typewriter = "muyan.typewriter"
        static let crossfade = "muyan.crossfade"
        static let sidebarVisible = "muyan.sidebarVisible"
        static let presentationSidebarVisible = "muyan.presentationSidebarVisible"
        static let foldDirectiveBlocks = "muyan.foldDirectiveBlocks"
    }

    /// "system" | "light" | "dark" — app-wide day/night mode.
    static var appearance: String {
        get { defaults.string(forKey: Key.appearance) ?? "dark" }
        set { defaults.set(newValue, forKey: Key.appearance) }
    }

    /// Presenter layout: true = preview on top / editor below; false = side by side.
    static var presentationSplitVertical: Bool {
        get { defaults.bool(forKey: Key.presentationSplitVertical) }
        set { defaults.set(newValue, forKey: Key.presentationSplitVertical) }
    }

    /// Typewriter mode: keep the caret vertically centred while typing.
    static var typewriter: Bool {
        get { defaults.bool(forKey: Key.typewriter) }
        set { defaults.set(newValue, forKey: Key.typewriter) }
    }

    /// Cross-slide fade (audience presentation).
    static var crossfade: Bool {
        get { defaults.bool(forKey: Key.crossfade) }
        set { defaults.set(newValue, forKey: Key.crossfade) }
    }

    /// Left sidebar (outline / library) visibility.
    static var sidebarVisible: Bool {
        get { defaults.object(forKey: Key.sidebarVisible) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.sidebarVisible) }
    }

    /// Presenter-mode sidebar (compact outline) visibility, remembered across talks.
    static var presentationSidebarVisible: Bool {
        get { defaults.object(forKey: Key.presentationSidebarVisible) as? Bool ?? true }
        set { defaults.set(newValue, forKey: Key.presentationSidebarVisible) }
    }

    /// Visually fold frontmatter and muyan blocks when the caret is outside them.
    /// Off by default: hiding the YAML header made the first document lines look
    /// deleted; users can opt in from 显示 → 折叠设置块（简洁视图） or Settings.
    static var foldDirectiveBlocks: Bool {
        get {
            if defaults.object(forKey: Key.foldDirectiveBlocks) == nil { return false }
            return defaults.bool(forKey: Key.foldDirectiveBlocks)
        }
        set { defaults.set(newValue, forKey: Key.foldDirectiveBlocks) }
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

    /// "" = system monospaced font.
    static var editorFontFamily: String {
        get { defaults.string(forKey: Key.editorFontFamily) ?? "" }
        set { defaults.set(newValue, forKey: Key.editorFontFamily) }
    }

    /// Trim trailing whitespace and collapse blank-line runs on save.
    static var cleanOnSave: Bool {
        get { defaults.object(forKey: Key.cleanOnSave) as? Bool ?? false }
        set { defaults.set(newValue, forKey: Key.cleanOnSave) }
    }

    /// Continuous spell checking in the editor.
    static var spellCheck: Bool {
        get { defaults.object(forKey: Key.spellCheck) as? Bool ?? false }
        set { defaults.set(newValue, forKey: Key.spellCheck) }
    }

    /// Multiplier for line height (1.0 – 1.8).
    static var editorLineHeight: Double {
        get {
            let v = defaults.double(forKey: Key.editorLineHeight)
            return v >= 0.8 && v <= 2.0 ? v : 1.3
        }
        set { defaults.set(newValue, forKey: Key.editorLineHeight) }
    }

    static var editorDark: Bool {
        get { defaults.object(forKey: Key.editorDark) as? Bool ?? false }
        set { defaults.set(newValue, forKey: Key.editorDark) }
    }
}

extension Notification.Name {
    /// Posted when editor font/size/line-height/appearance changes.
    static let muyanEditorStyleChanged = Notification.Name("muyan.editorStyleChanged")
    static let muyanPresentationSplitChanged = Notification.Name("muyan.presentationSplitChanged")
}
