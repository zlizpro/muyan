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

    // Palette comes from EditorStyle (light paper / dark), never the deck
    // theme — the editor is a writing surface.

    @MainActor
    static func apply(to textView: MarkdownTextView) {
        // Never touch text storage while an input method is composing marked
        // text (Chinese/Japanese pinyin candidates) — attribute edits cancel
        // the composition and drop user input.
        guard !textView.hasMarkedText() else { return }
        guard let storage = textView.textStorage, let layout = textView.layoutManager else { return }
        let fullRange = NSRange(location: 0, length: storage.string.utf16.count)
        let p = EditorStyle.currentPalette
        let baseFont = EditorStyle.font()
        let headingFont = EditorStyle.font(bold: true)
        let para = EditorStyle.paragraphStyle()
        let baseColor = textView.textColor ?? NSColor.textColor

        // Permanent base attributes only — needed once (e.g. after a whole
        // buffer replace) so text never becomes invisible. Repeated runs must
        // not rewrite them: syntax colors/fonts use NSLayoutManager temporary
        // attributes instead, which never mutate textStorage or typingAttributes.
        if fullRange.length > 0 {
            let hasBase = storage.attribute(.font, at: 0, effectiveRange: nil) != nil
                && storage.attribute(.foregroundColor, at: 0, effectiveRange: nil) != nil
                && storage.attribute(.paragraphStyle, at: 0, effectiveRange: nil) != nil
            if !hasBase {
                storage.beginEditing()
                storage.addAttribute(.font, value: baseFont, range: fullRange)
                storage.addAttribute(.foregroundColor, value: baseColor, range: fullRange)
                storage.addAttribute(.paragraphStyle, value: para, range: fullRange)
                storage.endEditing()
            }
            layout.removeTemporaryAttribute(.foregroundColor, forCharacterRange: fullRange)
            layout.removeTemporaryAttribute(.font, forCharacterRange: fullRange)
        }

        let plain = storage.string as NSString
        let fullText = plain.substring(with: fullRange)

        // frontmatter region: file starts with ---, until the closing ---
        if fullText.hasPrefix("---\n") || fullText == "---" {
            let lines = fullText.components(separatedBy: "\n")
            if lines.first == "---" {
                var end = 0
                for (idx, line) in lines.enumerated() where idx > 0 {
                    if line == "---" { end = idx; break }
                }
                if end > 1 {
                    let fm = lines[1..<end].joined(separator: "\n")
                    let fmStart = (fullText as NSString).range(of: fm, options: []).location
                    if fmStart != NSNotFound {
                        let fmRange = NSRange(location: fmStart, length: fm.utf16.count)
                        layout.addTemporaryAttribute(.foregroundColor, value: p.frontmatter, forCharacterRange: fmRange)
                    }
                }
            }
        }

        applyMuyanFenceHighlight(layout: layout, text: fullText, range: fullRange, color: p.frontmatter)
        applyPattern(heading, layout: layout, text: storage.string, range: fullRange,
                     color: p.heading, font: headingFont)
        applyPattern(separator, layout: layout, text: storage.string, range: fullRange, color: p.separator)
        applyPattern(comment, layout: layout, text: storage.string, range: fullRange, color: p.comment)
        if fullText.utf8.count < 500_000 {
            applyPattern(codeFence, layout: layout, text: storage.string, range: fullRange, color: p.fence)
            applyPattern(inlineCode, layout: layout, text: storage.string, range: fullRange, color: p.inline)
            applyPattern(listMarker, layout: layout, text: storage.string, range: fullRange, color: p.inline)
        }
        // Keep folded frontmatter/muyan blocks compact and invisible.
        textView.refreshDirectiveFolding()
    }

    /// Color the YAML body of every ```muyan block like frontmatter while
    /// leaving the opening/closing fences to the fence pattern.
    private static func applyMuyanFenceHighlight(layout: NSLayoutManager, text: String, range: NSRange, color: NSColor) {
        let ns = text as NSString
        guard ns.length > 0 else { return }
        var pos = 0
        var contentStart: Int?
        while pos < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: pos, length: 0))
            let line = ns.substring(with: lineRange).trimmingCharacters(in: .whitespacesAndNewlines)
            if line == "```muyan" {
                contentStart = NSMaxRange(lineRange)
            } else if line == "```", let start = contentStart {
                var end = lineRange.location
                if end > start && ns.character(at: end - 1) == 10 { end -= 1 }
                if end > start {
                    layout.addTemporaryAttribute(.foregroundColor, value: color, forCharacterRange: NSRange(location: start, length: end - start))
                }
                contentStart = nil
            }
            pos = NSMaxRange(lineRange)
        }
    }

    private static func applyPattern(
        _ regex: NSRegularExpression,
        layout: NSLayoutManager,
        text: String,
        range: NSRange,
        color: NSColor,
        font: NSFont? = nil
    ) {
        let matches = regex.matches(in: text, options: [], range: range)
        for match in matches {
            layout.addTemporaryAttribute(.foregroundColor, value: color, forCharacterRange: match.range)
            if let font {
                layout.addTemporaryAttribute(.font, value: font, forCharacterRange: match.range)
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
