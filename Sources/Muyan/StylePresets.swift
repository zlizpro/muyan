import Foundation

/// One-click visual presets: theme + global transition + gradient accent.
struct StylePreset: Equatable, Sendable {
    let id: String
    let titleZh: String
    let titleEn: String
    let theme: String
    let transition: String
    let gradient: String
    var title: String { L10n.t(titleZh, titleEn) }
}

enum StylePresets {
    static var all: [StylePreset] {
        [
            StylePreset(id: "midnight-blue", titleZh: "深海夜", titleEn: "Midnight Blue",
                        theme: "black", transition: "fade",
                        gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"),
            StylePreset(id: "minimal-white", titleZh: "极简白", titleEn: "Minimal White",
                        theme: "white", transition: "fade",
                        gradient: "linear-gradient(135deg, #ffffff, #e8eef7)"),
            StylePreset(id: "warm-paper", titleZh: "暖纸", titleEn: "Warm Paper",
                        theme: "beige", transition: "fade",
                        gradient: "linear-gradient(135deg, #f7f3de, #e8dcc0)"),
            StylePreset(id: "forest-teal", titleZh: "青绿", titleEn: "Forest Teal",
                        theme: "moon", transition: "fade",
                        gradient: "linear-gradient(135deg, #002b36, #0f4c5c)"),
            StylePreset(id: "dark-gold", titleZh: "暗金", titleEn: "Dark Gold",
                        theme: "league", transition: "fade",
                        gradient: "linear-gradient(135deg, #1c1917, #3b2f1e)"),
        ]
    }

    static func preset(id: String) -> StylePreset? {
        all.first { $0.id == id }
    }

    /// Apply a preset to Markdown: updates frontmatter theme/transition and
    /// replaces gradient accents in muyan/legacy directives. Body untouched.
    static func apply(_ id: String, to text: String) -> String {
        guard let p = preset(id: id) else { return text }
        var out = MarkdownPipeline.updateDeckConfig(in: text, updates: [
            "theme": p.theme,
            "transition": p.transition,
        ])
        out = MarkdownPipeline.replaceGradientAccents(in: out, with: p.gradient)
        return out
    }
}
