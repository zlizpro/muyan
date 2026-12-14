import AppKit
import Foundation

/// Whole-document markdown syntax highlighting for the source pane.
/// Performance tiers (MiaoYan's strategy): full highlight under 500KB;
/// above that, skip code-fence coloring.
enum MarkdownHighlighter {
    private static func regex(_ pattern: String, options: NSRegularExpression.Options = []) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern, options: options)
    }

    private static let heading = regex("^(#{1,6}) .*$")
    private static let frontmatterKey = regex("^\\s*\\w[\\w-]*:")
    private static let comment = regex("<!--.*?-->", options: [.dotMatchesLineSeparators])
    private static let separator = regex("^-{3,}$")
    private static let codeFence = regex("^```.*$")
    private static let bold = regex("(\\*\\*|__)(.+?)\\1")
    private static let italic = regex("(\\*|_)(?!_)(.+?)\\1")
    private static let inlineCode = regex("`[^`]+`")
    private static let listMarker = regex("^\\s*(\\d+\\.|[-*+]) \\S.*$")

    private static let colors: [NSColor] = [
        NSColor(red: 0.35, green: 0.65, blue: 1.0, alpha: 1),    // heading
        NSColor(red: 0.45, green: 0.7, blue: 0.85, alpha: 1),    // frontmatter
        NSColor(red: 0.55, green: 0.6, blue: 0.7, alpha: 0.8),   // comment
        NSColor(red: 1.0, green: 0.45, blue: 0.45, alpha: 1),    // separator
        NSColor(red: 0.6, green: 0.85, blue: 0.6, alpha: 1),     // fence
        NSColor(red: 0.95, green: 0.8, blue: 0.5, alpha: 1),     // bold/inline
    ]

    static func apply(to textView: MarkdownTextView) {
        guard let storage = textView.textStorage else { return }
        let fullRange = NSRange(location: 0, length: storage.string.utf16.count)
        let baseFont = textView.font ?? NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        let headingFont = baseFont.withWeight(.bold)

        storage.beginEditing()
        storage.removeAttribute(.foregroundColor, range: fullRange)
        // NEVER remove the font attribute: with none set, NSTextView falls
        // back to the system proportional font and the editor loses its
        // monospace look (looked like the editor "took on the theme").
        storage.addAttribute(.font, value: baseFont, range: fullRange)

        let plain = storage.string as NSString
        let fullText = plain.substring(with: fullRange)

        // frontmatter region: file starts with ---, until the closing ---
        if fullText.hasPrefix("---\n") || fullText == "---" {
            let lines = fullText.components(separatedBy: "\n")
            if lines.first == "---" {
                var end = 0
                for (idx, line) in lines.enumerated() where idx > 0 {
                    if line == "---" {
                        end = idx
                        break
                    }
                }
                if end > 1 {
                    let fm = lines[1..<end].joined(separator: "\n")
                    let fmStart = (fullText as NSString).range(of: fm, options: []).location
                    if fmStart != NSNotFound {
                        let fmRange = NSRange(location: fmStart, length: fm.utf16.count)
                        storage.addAttribute(.foregroundColor, value: colors[1], range: fmRange)
                    }
                }
            }
        }

        applyPattern(heading, storage: storage, range: fullRange,
                     color: colors[0], font: headingFont)
        applyPattern(separator, storage: storage, range: fullRange, color: colors[3])
        applyPattern(comment, storage: storage, range: fullRange, color: colors[2])
        if fullText.utf8.count < 500_000 {
            applyPattern(codeFence, storage: storage, range: fullRange, color: colors[4])
            applyPattern(inlineCode, storage: storage, range: fullRange, color: colors[5])
            applyPattern(listMarker, storage: storage, range: fullRange, color: colors[5])
        }
        storage.endEditing()
    }

    private static func applyPattern(
        _ regex: NSRegularExpression,
        storage: NSTextStorage,
        range: NSRange,
        color: NSColor,
        font: NSFont? = nil
    ) {
        let matches = regex.matches(in: storage.string, options: [], range: range)
        for match in matches {
            storage.addAttribute(.foregroundColor, value: color, range: match.range)
            if let font {
                storage.addAttribute(.font, value: font, range: match.range)
            }
        }
    }
}

private extension NSFont {
    /// Best-effort bold variant (heading highlight); falls back to self.
    func withWeight(_ weight: NSFont.Weight) -> NSFont {
        let bold = fontDescriptor.withSymbolicTraits(.bold)
        return NSFont(descriptor: bold, size: pointSize) ?? self
    }
}
