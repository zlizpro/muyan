import Foundation

/// Pure (AppKit-free) text exports shared by the app and the CLI.
enum MarkdownExports {
    static func notesText(deck: MarkdownDeck, title: String) -> String {
        var lines: [String] = ["# \(title) — 演讲备注", ""]
        for (i, slide) in deck.slides.enumerated() {
            lines.append("## Slide \(i + 1)")
            if slide.notes.isEmpty {
                lines.append("（无备注）")
            } else {
                lines.append(slide.notes.joined(separator: "\n\n"))
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    static func writeNotes(deck: MarkdownDeck, title: String, to url: URL) throws {
        try notesText(deck: deck, title: title).write(to: url, atomically: true, encoding: .utf8)
    }
}
