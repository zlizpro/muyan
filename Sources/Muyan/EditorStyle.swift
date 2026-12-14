import AppKit
import Foundation

/// Editor appearance: typography + light/dark palettes, driven by
/// SettingsStore. The editor is its own surface and never follows the
/// deck theme.
enum EditorStyle {

    struct Palette {
        let bg: NSColor
        let text: NSColor
        let heading: NSColor
        let frontmatter: NSColor
        let comment: NSColor
        let separator: NSColor
        let fence: NSColor
        let inline: NSColor
    }

    static func palette(dark: Bool) -> Palette {
        if dark {
            return Palette(
                bg: NSColor(calibratedRed: 0.12, green: 0.125, blue: 0.135, alpha: 1),
                text: NSColor(calibratedRed: 0.89, green: 0.9, blue: 0.91, alpha: 1),
                heading: NSColor(calibratedRed: 0.42, green: 0.71, blue: 1.0, alpha: 1),
                frontmatter: NSColor(calibratedRed: 0.5, green: 0.82, blue: 0.85, alpha: 1),
                comment: NSColor(calibratedRed: 0.55, green: 0.57, blue: 0.6, alpha: 1),
                separator: NSColor(calibratedRed: 1.0, green: 0.45, blue: 0.42, alpha: 1),
                fence: NSColor(calibratedRed: 0.55, green: 0.85, blue: 0.58, alpha: 1),
                inline: NSColor(calibratedRed: 1.0, green: 0.83, blue: 0.5, alpha: 1))
        }
        return Palette(
            bg: NSColor(calibratedRed: 0.98, green: 0.976, blue: 0.965, alpha: 1),
            text: NSColor(calibratedRed: 0.11, green: 0.12, blue: 0.13, alpha: 1),
            heading: NSColor(calibratedRed: 0.12, green: 0.35, blue: 0.67, alpha: 1),
            frontmatter: NSColor(calibratedRed: 0.04, green: 0.45, blue: 0.52, alpha: 1),
            comment: NSColor(calibratedRed: 0.54, green: 0.56, blue: 0.6, alpha: 1),
            separator: NSColor(calibratedRed: 0.76, green: 0.22, blue: 0.18, alpha: 1),
            fence: NSColor(calibratedRed: 0.18, green: 0.49, blue: 0.2, alpha: 1),
            inline: NSColor(calibratedRed: 0.6, green: 0.4, blue: 0.0, alpha: 1))
    }

    static var currentPalette: Palette { palette(dark: SettingsStore.editorDark) }

    /// Font candidates offered in Settings (only installed ones are shown).
    static var fontChoices: [(title: String, family: String)] {
        let candidates = [L10n.t("系统等宽", "System Monospaced"), "SF Mono", "Menlo", "Monaco", "PT Mono", "Courier New", "Andale Mono", "JetBrains Mono"]
        let families = Set(NSFontManager.shared.availableFontFamilies)
        var out: [(String, String)] = [(L10n.t("系统等宽", "System Monospaced"), "")]
        for c in candidates.dropFirst() where families.contains(c) {
            out.append((c, c))
        }
        return out
    }

    static func font(size: Double? = nil, family: String? = nil, bold: Bool = false) -> NSFont {
        let pt = size ?? SettingsStore.editorFontSize
        let fam = family ?? SettingsStore.editorFontFamily
        let base: NSFont
        if fam.isEmpty {
            base = NSFont.monospacedSystemFont(ofSize: pt, weight: bold ? .semibold : .regular)
            return base
        }
        if let f = NSFont(name: fam, size: pt) {
            base = f
        } else if let f = NSFontManager.shared.font(withFamily: fam, traits: bold ? .boldFontMask : [], weight: 5, size: pt) {
            base = f
        } else {
            base = NSFont.monospacedSystemFont(ofSize: pt, weight: bold ? .semibold : .regular)
        }
        if bold, !base.fontDescriptor.symbolicTraits.contains(.bold) {
            let d = base.fontDescriptor.withSymbolicTraits(.bold)
            return NSFont(descriptor: d, size: pt) ?? base
        }
        return base
    }

    static func paragraphStyle() -> NSParagraphStyle {
        let p = NSMutableParagraphStyle()
        p.lineHeightMultiple = SettingsStore.editorLineHeight
        return p
    }

    /// Apply bg/text/insertion point to an editor text view.
    static func applySurface(to textView: NSTextView) {
        let p = currentPalette
        textView.backgroundColor = p.bg
        textView.textColor = p.text
        textView.insertionPointColor = p.text
        textView.typingAttributes = [
            .font: font(),
            .foregroundColor: p.text,
            .paragraphStyle: paragraphStyle(),
        ]
    }
}
