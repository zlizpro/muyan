import Foundation

/// Pure text-editing helpers for the markdown editor (unit-testable).
enum MarkdownEditing {

    // MARK: - wrapping

    struct WrapResult: Equatable {
        let text: String
        let selection: NSRange   // selection to restore after the edit
    }

    /// Wrap `range` with prefix/suffix. Empty selection inserts the pair and
    /// puts the caret between them.
    static func wrap(_ text: String, range: NSRange, prefix: String, suffix: String) -> WrapResult {
        let ns = text as NSString
        let selected = ns.substring(with: range)
        let replacement = prefix + selected + suffix
        let newText = ns.replacingCharacters(in: range, with: replacement)
        let caretLocation: Int
        if selected.isEmpty {
            caretLocation = range.location + (prefix as NSString).length
        } else {
            caretLocation = range.location + (prefix as NSString).length + (selected as NSString).length
        }
        return WrapResult(text: newText,
                          selection: NSRange(location: caretLocation, length: 0))
    }

    /// ⌘B — toggle-ish wrap (wraps selected text in `**`).
    static func bold(_ text: String, range: NSRange) -> WrapResult {
        wrap(text, range: range, prefix: "**", suffix: "**")
    }

    /// ⌘I — italic wrap.
    static func italic(_ text: String, range: NSRange) -> WrapResult {
        wrap(text, range: range, prefix: "*", suffix: "*")
    }

    /// ⌘/ — inline code.
    static func code(_ text: String, range: NSRange) -> WrapResult {
        wrap(text, range: range, prefix: "`", suffix: "`")
    }

    /// ⌘K — markdown link: `[selected](url)`; empty selection → `[](url)`.
    static func link(_ text: String, range: NSRange, url: String = "") -> WrapResult {
        let ns = text as NSString
        let selected = ns.substring(with: range)
        let replacement = "[\(selected)](\(url))"
        let newText = ns.replacingCharacters(in: range, with: replacement)
        // Put the caret inside the URL parens when the url is empty.
        let caret: Int
        if url.isEmpty {
            caret = range.location + 1 + (selected as NSString).length + 2
        } else {
            caret = range.location + (replacement as NSString).length
        }
        return WrapResult(text: newText, selection: NSRange(location: caret, length: 0))
    }

    // MARK: - list continuation

    private static let listPrefix = try! NSRegularExpression(
        pattern: "^(\\s*)((?:(?:[-*+])|(?:\\d+\\.))\\s+)(.*)$")

    /// What to insert after a newline on a list line.
    /// Returns nil when the line is not a list item.
    /// Returns "" when the item is empty (caller should clear the marker).
    /// Otherwise returns "\n<indent><marker>[next number] ".
    static func listContinuation(forLine line: String) -> String? {
        let ns = line as NSString
        guard let m = listPrefix.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        let indent = ns.substring(with: m.range(at: 1))
        let marker = ns.substring(with: m.range(at: 2))
        let content = ns.substring(with: m.range(at: 3))
        if content.trimmingCharacters(in: .whitespaces).isEmpty {
            return ""
        }
        var nextMarker = marker
        if let n = Int(marker.trimmingCharacters(in: .whitespaces).dropLast()) {
            nextMarker = "\(n + 1). "
        }
        return "\n" + indent + nextMarker
    }

    // MARK: - insertion templates

    static func table(rows: Int = 2, columns: Int = 3) -> String {
        let head = "| " + (1...columns).map { "列 \($0)" }.joined(separator: " | ") + " |"
        let sep = "|" + String(repeating: "---|", count: columns)
        let body = (1...max(1, rows)).map { _ in
            "| " + String(repeating: "  |", count: columns)
        }.joined(separator: "\n")
        return "\n" + head + "\n" + sep + "\n" + body + "\n"
    }

    static func mathBlock() -> String { "\n$$\n\n$$\n" }

    static func codeBlock(language: String) -> String {
        let lang = language.trimmingCharacters(in: .whitespaces)
        return "\n```" + lang + "\n\n```\n"
    }

    static func slideBreak() -> String { "\n---\n\n" }

    static func speakerNote() -> String { "\n<!-- 备注： -->\n" }

    static func imageMarkdown(path: String, alt: String = "") -> String {
        "![\(alt)](\(path))"
    }

    /// UTF-16 offset where 1-based `line` starts (clamped to text length).
    static func utf16Offset(ofLine line: Int, in text: String) -> Int {
        let ns = text as NSString
        var current = 1
        var i = 0
        while i < ns.length && current < line {
            if ns.character(at: i) == 10 { current += 1 }
            i += 1
        }
        return min(i, ns.length)
    }

    /// 1-based line number containing the UTF-16 offset.
    static func lineNumber(at offset: Int, in text: String) -> Int {
        let ns = text as NSString
        let loc = min(max(0, offset), ns.length)
        var line = 1
        var i = 0
        while i < loc {
            if ns.character(at: i) == 10 { line += 1 }
            i += 1
        }
        return line
    }

    // MARK: - status metrics

    /// Word count: CJK characters count individually, Latin runs count as words.
    static func wordCount(_ text: String) -> Int {
        var count = 0
        var inLatinWord = false
        for scalar in text.unicodeScalars {
            let v = scalar.value
            let isCJK = (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v)
                || (0x3040...0x30FF).contains(v)      // kana
            if isCJK {
                count += 1
                inLatinWord = false
            } else if CharacterSet.alphanumerics.contains(scalar) {
                if !inLatinWord { count += 1 }
                inLatinWord = true
            } else {
                inLatinWord = false
            }
        }
        return count
    }
}
