import Foundation

/// Runtime localization: Chinese + English, following the system language,
/// with an optional override in Settings → General.
///
/// `L10n.t("中文", "English")` returns the string for the active language.
/// Simple and dependency-free — the app has no .lproj bundle plumbing.
enum L10n {
    enum Lang: String, CaseIterable {
        case system, zh, en

        var label: String {
            switch self {
            case .system: return L10n.t("跟随系统", "System")
            case .zh: return "简体中文"
            case .en: return "English"
            }
        }
    }

    private static let overrideKey = "muyan.language"
    static let changedNotification = Notification.Name("MuyanLanguageChanged")

    static var override: Lang {
        get { Lang(rawValue: UserDefaults.standard.string(forKey: overrideKey) ?? "system") ?? .system }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: overrideKey) }
    }

    static var isZh: Bool {
        switch override {
        case .zh: return true
        case .en: return false
        case .system:
            let lang = Locale.preferredLanguages.first ?? "en"
            return lang.hasPrefix("zh")
        }
    }

    static func t(_ zh: String, _ en: String) -> String {
        isZh ? zh : en
    }
}
