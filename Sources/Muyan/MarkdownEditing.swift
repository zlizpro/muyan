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

    /// Save-time tidy-up: strip trailing whitespace, collapse 3+ blank lines
    /// to one, and end with exactly one newline. Frontmatter is untouched
    /// apart from the same whitespace rules.
    static func cleanup(_ text: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var lines = normalized.components(separatedBy: "\n")
        lines = lines.map { line in
            var out = line
            while let last = out.last, last == " " || last == "\t" { out.removeLast() }
            return out
        }
        var collapsed: [String] = []
        var blankRun = 0
        for line in lines {
            if line.isEmpty {
                blankRun += 1
                if blankRun > 1 { continue }
            } else {
                blankRun = 0
            }
            collapsed.append(line)
        }
        var out = collapsed.joined(separator: "\n")
        while out.hasSuffix("\n\n") { out.removeLast() }
        if !out.hasSuffix("\n") { out += "\n" }
        return out
    }

    /// Frontmatter completion candidates for the caret position. Returns nil
    /// when the caret is outside the YAML block (no completion UI then).
    static func frontmatterCompletions(
        in text: String, caretOffset: Int,
        themeIDs: [String], transitionIDs: [String]
    ) -> [String]? {
        let ns = text as NSString
        guard ns.length > 0 else { return nil }
        let loc = min(max(0, caretOffset), ns.length)
        // Frontmatter must start at the very beginning.
        guard ns.hasPrefix("---") else { return nil }
        let bodyStart = ns.range(of: "\n---", options: [], range: NSRange(location: 3, length: ns.length - 3))
        guard bodyStart.location != NSNotFound, loc <= bodyStart.location else { return nil }

        let lineRange = ns.lineRange(for: NSRange(location: loc, length: 0))
        let prefixLength = loc - lineRange.location
        let lineUpToCaret = ns.substring(with: NSRange(location: lineRange.location, length: max(0, prefixLength)))
        let line = lineUpToCaret.trimmingCharacters(in: .whitespaces)

        if let colon = line.firstIndex(of: ":") {
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let valuePrefix = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces).lowercased()
            let pool: [String]
            switch key {
            case "theme": pool = themeIDs
            case "transition": pool = transitionIDs
            case "slidenumber": pool = ["c", "c/t", "h/v", "h/v c/t"]
            default: pool = []
            }
            let filtered = pool.filter { $0.lowercased().hasPrefix(valuePrefix) }
            return filtered.isEmpty ? nil : filtered
        } else {
            let keys = ["theme: ", "transition: ", "slideNumber: "]
            let filtered = keys.filter { $0.lowercased().hasPrefix(line.lowercased()) }
            return filtered.isEmpty ? nil : filtered
        }
    }

    // MARK: - smart paste / line formatting

    /// Convert tab-separated spreadsheet cells into a GFM table.
    /// Returns nil when the text doesn't look like a 2+ column, 2+ row table.
    static func markdownTable(fromTSV raw: String) -> String? {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count >= 2 else { return nil }
        let rows = lines.map { line in
            line.components(separatedBy: "\t").map {
                $0.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "|", with: "\\|")
            }
        }
        guard let cols = rows.map({ $0.count }).max(), cols >= 2,
              rows.filter({ $0.count >= 2 }).count >= 2 else { return nil }
        func format(_ cells: [String]) -> String {
            let padded = (0..<cols).map { i -> String in
                guard i < cells.count, !cells[i].isEmpty else { return " " }
                return cells[i]
            }
            return "| " + padded.joined(separator: " | ") + " |"
        }
        var out: [String] = [format(rows[0]), "| " + Array(repeating: "---", count: cols).joined(separator: " | ") + " |"]
        for r in rows.dropFirst() { out.append(format(r)) }
        return out.joined(separator: "\n")
    }

    private static func removingHeadingPrefix(_ line: String) -> (String, Bool) {
        let ns = line as NSString
        var i = 0
        while i < ns.length && ns.character(at: i) == 32 { i += 1 }
        var hashes = 0
        while i + hashes < ns.length && ns.character(at: i + hashes) == 35 { hashes += 1 }
        var j = i + hashes
        if hashes >= 1 && hashes <= 6 && j < ns.length && ns.character(at: j) == 32 {
            j += 1
            let rest = ns.substring(from: j)
            return (String(repeating: " ", count: i) + rest, true)
        }
        return (line, false)
    }

    /// Toggle a line prefix (heading `# `, `- `, `> `) on all selected lines.
    static func toggleLinePrefix(_ text: String, range: NSRange, prefix: String) -> WrapResult {
        let ns = text as NSString
        let lineRange = ns.lineRange(for: range)
        let block = ns.substring(with: lineRange)
        var parts = block.components(separatedBy: "\n")
        var trailingNewline = false
        if parts.last == "" { trailingNewline = true; parts.removeLast() }
        let nonEmpty = parts.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let isHeading = prefix.hasPrefix("#")
        var allHave = !nonEmpty.isEmpty
        for l in nonEmpty {
            if isHeading {
                // Exact heading level: "# t" has prefix "# " but not "## ".
                let trimmed = String(l.drop(while: { $0 == " " }))
                if !trimmed.hasPrefix(prefix) { allHave = false }
            } else if !l.hasPrefix(prefix) { allHave = false }
        }
        let newParts: [String] = parts.map { l in
            if l.trimmingCharacters(in: .whitespaces).isEmpty { return l }
            if allHave {
                if isHeading { return removingHeadingPrefix(l).0 }
                return String(l.dropFirst(prefix.count))
            } else {
                if isHeading { return prefix + removingHeadingPrefix(l).0 }
                if l.hasPrefix(prefix) { return l }
                return prefix + l
            }
        }
        var joined = newParts.joined(separator: "\n")
        if trailingNewline { joined += "\n" }
        let newText = ns.replacingCharacters(in: lineRange, with: joined)
        return WrapResult(text: newText, selection: NSRange(location: lineRange.location, length: (joined as NSString).length))
    }

    /// Re-pad a markdown table around `offset` so every column lines up.
    static func formatTable(at offset: Int, in text: String) -> WrapResult? {
        let ns = text as NSString
        let loc = min(offset, ns.length)
        func contentLine(_ lr: NSRange) -> String {
            var len = lr.length
            while len > 0 {
                let c = ns.character(at: lr.location + len - 1)
                if c == 10 || c == 13 { len -= 1 } else { break }
            }
            return ns.substring(with: NSRange(location: lr.location, length: len))
        }
        var lr = ns.lineRange(for: NSRange(location: loc, length: 0))
        guard contentLine(lr).trimmingCharacters(in: .whitespaces).hasPrefix("|") else { return nil }
        var blockStart = lr.location
        var blockEnd = lr.location + lr.length
        // expand up
        while blockStart > 0 {
            let prev = ns.lineRange(for: NSRange(location: blockStart - 1, length: 0))
            if prev.location < blockStart, contentLine(prev).trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                blockStart = prev.location
            } else { break }
        }
        // expand down
        while blockEnd < ns.length {
            let next = ns.lineRange(for: NSRange(location: blockEnd, length: 0))
            if next.location == blockEnd, contentLine(next).trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                blockEnd = next.location + next.length
            } else { break }
        }
        let block = ns.substring(with: NSRange(location: blockStart, length: blockEnd - blockStart))
        var lines = block.components(separatedBy: "\n")
        var trailingNewline = false
        if lines.last == "" { trailingNewline = true; lines.removeLast() }
        func cells(_ line: String) -> [String] {
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("|") { trimmed.removeFirst() }
            if trimmed.hasSuffix("|") { trimmed.removeLast() }
            return trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        let rows = lines.map(cells)
        guard let cols = rows.map({ $0.count }).max(), cols >= 1 else { return nil }
        let isSep: (String) -> Bool = { c in
            let t = c.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespaces)
            return t.isEmpty && c.contains("-")
        }
        var widths = Array(repeating: 3, count: cols)
        var sepIndex: Int?
        for (ri, r) in rows.enumerated() {
            if r.allSatisfy(isSep) && r.contains(where: { $0.contains("-") }) { sepIndex = ri; continue }
            for ci in 0..<cols where ci < r.count {
                widths[ci] = max(widths[ci], min(42, r[ci].count))
            }
        }
        func pad(_ s: String, _ w: Int) -> String {
            s.count >= w ? s : s + String(repeating: " ", count: w - s.count)
        }
        var out: [String] = []
        let sepRow = "| " + (0..<cols).map { String(repeating: "-", count: widths[$0]) }.joined(separator: " | ") + " |"
        for (ri, r) in rows.enumerated() {
            if sepIndex == nil && ri == 0 {
                out.append("| " + (0..<cols).map { ci in pad(ci < r.count ? r[ci] : "", widths[ci]) }.joined(separator: " | ") + " |")
                out.append(sepRow)
                continue
            }
            if ri == sepIndex { out.append(sepRow); continue }
            out.append("| " + (0..<cols).map { ci in pad(ci < r.count ? r[ci] : "", widths[ci]) }.joined(separator: " | ") + " |")
        }
        var joined = out.joined(separator: "\n")
        if trailingNewline { joined += "\n" }
        let newText = ns.replacingCharacters(in: NSRange(location: blockStart, length: blockEnd - blockStart), with: joined)
        return WrapResult(text: newText, selection: NSRange(location: blockStart, length: (joined as NSString).length))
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
