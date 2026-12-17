import Foundation

/// Pure, text-in/text-out repair helpers used by preflight.
///
/// `fixInvalidEnums(in:)` removes scalar directive lines whose values are
/// invalid for the key, letting the parser fall back to defaults and clearing
/// the corresponding directive diagnostics. It only scans the deck `muyan:`
/// frontmatter mapping and ```muyan slide blocks; other frontmatter keys and
/// code fences are left untouched.
enum PreflightRepair {

    // MARK: - Composition

    /// Apply all pure preflight repairs. Idempotent.
    static func repair(in text: String) -> String {
        var out = MarkdownPipeline.fixMuyanSizeQuotes(in: text)
        out = MarkdownPipeline.fixMuyanBackgroundConflicts(in: out)
        out = fixInvalidEnums(in: out)
        return out
    }

    // MARK: - Invalid enum / boolean repair

    private enum Context {
        case deck
        case slide
        case background
        case autoAnimate
        case skip
    }

    private enum Rule {
        case transition
        case enumCaseInsensitive(Set<String>)
        case enumCaseSensitive(Set<String>)
        case bool
    }

    private enum ParsedValue {
        case scalar(String)
        case empty
        case blockScalar
        case flow
    }

    private struct Frame {
        let indent: Int
        let context: Context
    }

    private static let booleanValues: Set<String> = [
        "true", "false", "yes", "no", "on", "off", "1", "0"
    ]

    /// Remove scalar lines with invalid values for known enum/boolean keys
    /// inside the deck `muyan:` frontmatter block and ```muyan slide blocks.
    /// Preserves all other bytes; returns `text` unchanged when nothing is
    /// removed; idempotent.
    static func fixInvalidEnums(in text: String) -> String {
        let usesCRLF = text.contains("\r\n")
        let normalized = usesCRLF ? text.replacingOccurrences(of: "\r\n", with: "\n") : text
        let lines = normalized.components(separatedBy: "\n")

        var remove = Set<Int>()

        var bodyStart = 0
        if lines.first?.trimmingCharacters(in: .whitespaces) == "---",
           let close = lines.indices.dropFirst().first(where: { lines[$0].trimmingCharacters(in: .whitespaces) == "---" }) {
            bodyStart = close + 1
            if let range = deckMuyanRange(in: lines, frontmatterClose: close) {
                remove.formUnion(invalidLineIndices(in: lines, range: range, root: .deck))
            }
        }
        for range in slideMuyanRanges(in: lines, bodyStart: bodyStart) {
            remove.formUnion(invalidLineIndices(in: lines, range: range, root: .slide))
        }

        guard !remove.isEmpty else { return text }
        let kept = lines.enumerated().filter { !remove.contains($0.offset) }.map(\.element)
        let separator = usesCRLF ? "\r\n" : "\n"
        return kept.joined(separator: separator)
    }

    // MARK: - Region detection

    private static func indentWidth(_ line: String) -> Int {
        var width = 0
        for ch in line {
            if ch == " " || ch == "\t" { width += 1 } else { break }
        }
        return width
    }

    /// Lines strictly inside the deck's `muyan:` mapping (excluding the
    /// `muyan:` header line itself).
    private static func deckMuyanRange(in lines: [String], frontmatterClose close: Int) -> Range<Int>? {
        guard close > 1 else { return nil }
        guard let mi = (1..<close).first(where: { lines[$0].trimmingCharacters(in: .whitespaces) == "muyan:" }) else {
            return nil
        }
        let baseIndent = indentWidth(lines[mi])
        var end = mi + 1
        while end < close {
            let line = lines[end]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            // Blank lines and comments never terminate a YAML mapping.
            if trimmed.isEmpty || trimmed.hasPrefix("#") { end += 1; continue }
            if indentWidth(line) <= baseIndent { break }
            end += 1
        }
        guard end > mi + 1 else { return nil }
        return (mi + 1)..<end
    }

    /// Body ranges (excluding fence lines) of every closed ```muyan block,
    /// skipping contents of any other fenced code block.
    private static func slideMuyanRanges(in lines: [String], bodyStart: Int) -> [Range<Int>] {
        var ranges: [Range<Int>] = []
        var otherFence: (char: Character, length: Int)?
        var i = bodyStart
        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if let fence = otherFence {
                if isClosingFence(trimmed, char: fence.char, length: fence.length) {
                    otherFence = nil
                }
                i += 1
                continue
            }
            if trimmed == "```muyan" {
                var j = i + 1
                while j < lines.count && lines[j].trimmingCharacters(in: .whitespaces) != "```" {
                    j += 1
                }
                if j < lines.count {
                    ranges.append((i + 1)..<j)
                    i = j + 1
                } else {
                    i = lines.count
                }
                continue
            }
            if let opener = fenceOpener(trimmed) {
                otherFence = opener
            }
            i += 1
        }
        return ranges
    }

    private static func fenceOpener(_ trimmed: String) -> (char: Character, length: Int)? {
        guard let first = trimmed.first, first == "`" || first == "~" else { return nil }
        var count = 0
        for ch in trimmed {
            if ch == first { count += 1 } else { break }
        }
        return count >= 3 ? (first, count) : nil
    }

    private static func isClosingFence(_ trimmed: String, char: Character, length: Int) -> Bool {
        guard !trimmed.isEmpty else { return false }
        var count = 0
        for ch in trimmed {
            if ch == char { count += 1 } else { return false }
        }
        return count >= length
    }

    // MARK: - Key rules

    private static func rule(for key: String, context: Context) -> Rule? {
        switch context {
        case .deck:
            switch key {
            case "transition", "backgroundTransition":
                return .transition
            case "transitionSpeed":
                return .enumCaseSensitive(Set(DirectiveRegistry.allowedValues("transitionSpeed", scope: .deck) ?? ["default", "fast", "slow"]))
            case "navigationMode":
                return .enumCaseSensitive(Set(DirectiveRegistry.allowedValues("navigationMode", scope: .deck) ?? ["default", "linear", "grid"]))
            case "arrowMode":
                return .enumCaseInsensitive(Set(DirectiveRegistry.allowedValues("arrowMode", scope: .deck) ?? ["standard", "split"]))
            case "codeTheme":
                return .enumCaseInsensitive(Set(DirectiveRegistry.allowedValues("codeTheme", scope: .deck) ?? ["monokai", "zenburn"]))
            case "marpListFragments":
                return .enumCaseInsensitive(Set(DirectiveRegistry.allowedValues("marpListFragments", scope: .deck) ?? ["auto", "always", "off"]))
            case "autoScaling", "loop", "rtl", "shuffle", "progress", "center", "mouseWheel":
                return .bool
            default:
                return nil
            }
        case .slide:
            switch key {
            case "transition", "backgroundTransition":
                return .transition
            case "visibility":
                return .enumCaseInsensitive(Set(DirectiveRegistry.allowedValues("visibility", scope: .slide) ?? ["normal", "hidden", "uncounted"]))
            case "paginate":
                return .enumCaseInsensitive(Set(DirectiveRegistry.allowedValues("paginate", scope: .slide) ?? ["true", "false", "skip"]))
            case "list":
                return .enumCaseInsensitive(Set(DirectiveRegistry.allowedValues("list", scope: .slide) ?? ["normal", "steps"]))
            case "autoScaling", "autoAnimate":
                return .bool
            default:
                return nil
            }
        case .background:
            return key == "transition" ? .transition : nil
        case .autoAnimate:
            switch key {
            case "enabled", "restart":
                return .bool
            default:
                return nil
            }
        case .skip:
            return nil
        }
    }

    private static func childContext(for key: String, parent: Context) -> Context {
        switch parent {
        case .deck:
            switch key {
            case "advanced", "globalLayers": return .skip
            case "defaults": return .slide
            default: return .deck
            }
        case .slide:
            switch key {
            case "background": return .background
            case "autoAnimate": return .autoAnimate
            case "layers", "notes": return .skip
            default: return .slide
            }
        case .background:
            return .background
        case .autoAnimate:
            return .autoAnimate
        case .skip:
            return .skip
        }
    }

    private static func isValid(_ value: String, rule: Rule) -> Bool {
        switch rule {
        case .transition:
            return !SlideDirectives.validTransition(value).isEmpty
        case .enumCaseInsensitive(let allowed):
            return allowed.contains(value.trimmingCharacters(in: .whitespaces).lowercased())
        case .enumCaseSensitive(let allowed):
            return allowed.contains(value.trimmingCharacters(in: .whitespaces))
        case .bool:
            return booleanValues.contains(value.trimmingCharacters(in: .whitespaces).lowercased())
        }
    }

    // MARK: - Line scanning

    private static func invalidLineIndices(in lines: [String], range: Range<Int>, root: Context) -> [Int] {
        var remove: [Int] = []
        var stack: [Frame] = []

        for i in range {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            if trimmed == "---" || trimmed == "..." { continue }

            let indent = indentWidth(line)
            while let last = stack.last, indent <= last.indent {
                stack.removeLast()
            }
            let context = stack.last?.context ?? root

            let content = line.drop { $0 == " " || $0 == "\t" }
            guard let colon = content.firstIndex(of: ":") else { continue }
            let key = String(content[..<colon]).trimmingCharacters(in: .whitespaces)
            guard !key.isEmpty, !key.hasPrefix("-") else { continue }
            let rest = String(content[content.index(after: colon)...])
            let parsed = parseValue(rest)

            if context == .skip {
                // Still track nested indentation so a nested skip keeps applying.
                if shouldTrackContainer(parsed) {
                    stack.append(Frame(indent: indent, context: .skip))
                }
                continue
            }

            if let keyRule = rule(for: key, context: context) {
                switch parsed {
                case .scalar(let value):
                    if !isValid(value, rule: keyRule) {
                        remove.append(i)
                    } else {
                        stack.append(Frame(indent: indent, context: .skip))
                    }
                case .empty:
                    if key == "autoAnimate", hasIndentedChildren(in: lines, after: i, indent: indent, limit: range.upperBound) {
                        stack.append(Frame(indent: indent, context: childContext(for: key, parent: context)))
                    } else {
                        remove.append(i)
                    }
                case .blockScalar:
                    stack.append(Frame(indent: indent, context: .skip))
                case .flow:
                    stack.append(Frame(indent: indent, context: .skip))
                }
                continue
            }

            switch parsed {
            case .scalar:
                stack.append(Frame(indent: indent, context: .skip))
            case .blockScalar, .flow:
                stack.append(Frame(indent: indent, context: .skip))
            case .empty:
                stack.append(Frame(indent: indent, context: childContext(for: key, parent: context)))
            }
        }
        return remove
    }

    private static func shouldTrackContainer(_ parsed: ParsedValue) -> Bool {
        switch parsed {
        case .empty, .blockScalar, .flow:
            return true
        case .scalar:
            return false
        }
    }

    private static func hasIndentedChildren(in lines: [String], after index: Int, indent: Int, limit: Int) -> Bool {
        var j = index + 1
        while j < limit {
            let line = lines[j]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { j += 1; continue }
            return indentWidth(line) > indent
        }
        return false
    }

    // MARK: - Value parsing

    private static func parseValue(_ raw: String) -> ParsedValue {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .empty }
        if trimmed.hasPrefix("|") || trimmed.hasPrefix(">") { return .blockScalar }
        if trimmed.hasPrefix("[") || trimmed.hasPrefix("{") { return .flow }
        let uncommented = stripComment(trimmed).trimmingCharacters(in: .whitespaces)
        if uncommented.isEmpty { return .empty }
        if uncommented.first == "\"" {
            guard uncommented.count >= 2, uncommented.last == "\"" else {
                return .scalar(uncommented)
            }
            let inner = String(uncommented.dropFirst().dropLast())
            return .scalar(inner
                .replacingOccurrences(of: "\\\"", with: "\"")
                .replacingOccurrences(of: "\\\\", with: "\\"))
        }
        if uncommented.first == "'" {
            guard uncommented.count >= 2, uncommented.last == "'" else {
                return .scalar(uncommented)
            }
            let inner = String(uncommented.dropFirst().dropLast())
            return .scalar(inner.replacingOccurrences(of: "''", with: "'"))
        }
        return .scalar(uncommented)
    }

    /// Strip a YAML inline comment (`#` at start or after whitespace), leaving
    /// quoted `#` characters intact.
    private static func stripComment(_ s: String) -> String {
        let chars = Array(s)
        var quote: Character?
        var escaped = false
        var i = 0
        while i < chars.count {
            let ch = chars[i]
            if let q = quote {
                if q == "\"" {
                    if escaped {
                        escaped = false
                    } else if ch == "\\" {
                        escaped = true
                    } else if ch == "\"" {
                        quote = nil
                    }
                } else {
                    if ch == "'" {
                        if i + 1 < chars.count, chars[i + 1] == "'" {
                            i += 2
                            continue
                        }
                        quote = nil
                    }
                }
            } else {
                if ch == "\"" || ch == "'" {
                    quote = ch
                } else if ch == "#", i == 0 || chars[i - 1] == " " || chars[i - 1] == "\t" {
                    return String(chars[..<i])
                }
            }
            i += 1
        }
        return s
    }
}
