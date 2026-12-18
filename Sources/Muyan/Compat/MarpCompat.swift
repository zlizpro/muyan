import Foundation
import Yams

/// Read-only Marp compatibility adapter. Legacy syntax is parsed into plain
/// directive dictionaries; the main pipeline then maps it into the unified
/// DeckDirectives/SlideDirectives model. New features belong in the Muyan
/// canonical model, not here.
enum MarpCompat {
    static let localDirectiveKeys: Set<String> = [
        "class", "layout", "backgroundColor", "backgroundImage", "backgroundSize",
        "backgroundPosition", "backgroundRepeat", "color", "transition",
        "header", "footer", "paginate", "style", "autoScaling",
    ]

    static let globalDirectiveKeys: Set<String> = [
        "marp", "layout", "paginate", "header", "footer", "headingDivider", "style", "math",
        "backgroundColor", "color", "backgroundGradient",
    ]

    static let themeMap = ["default": "default", "gaia": "gaia", "uncover": "uncover"]
    static let transitionSet: Set<String> = ["none", "fade", "slide", "convex", "concave", "zoom"]

    /// Parse a Marp directive comment body (YAML) into string values. Returns
    /// nil when the comment doesn't look like a directive (plain notes).
    static func parseDirectiveComment(_ comment: String) -> [String: String]? {
        let trimmed = comment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.hasPrefix(".slide:") else { return nil }
        // YAML treats an unquoted `#123456` as a comment; quote hex colors so
        // Marp-style `_backgroundColor: #123456` works naturally.
        let yaml = trimmed.components(separatedBy: "\n").map { line -> String in
            guard let colon = line.firstIndex(of: ":") else { return line }
            let key = line[..<colon].trimmingCharacters(in: .whitespaces)
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            let lowerKey = key.lowercased()
            if (lowerKey.hasSuffix("color") || lowerKey == "color"),
               value.hasPrefix("#"), !value.contains(" "), value.count >= 4 {
                return "\(key): \"\(value)\""
            }
            return line
        }.joined(separator: "\n")
        guard let obj = try? Yams.load(yaml: yaml) as? [String: Any], !obj.isEmpty else { return nil }
        let knownCount = obj.keys.filter { key in
            let base = key.hasPrefix("_") ? String(key.dropFirst()) : key
            return localDirectiveKeys.contains(base)
        }.count
        guard knownCount > 0 else { return nil }
        var out: [String: String] = [:]
        for (k, v) in obj {
            out[k] = stringify(v)
        }
        return out
    }

    static func parseHeadingDivider(_ raw: String?) -> Set<Int> {
        guard let raw else { return [] }
        let nums = raw.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
            .filter { (1...6).contains($0) }
        guard !nums.isEmpty else { return [] }
        let isList = raw.contains("[") || raw.contains(",")
        if isList { return Set(nums) }
        guard let n = nums.first else { return [] }
        return Set(n...6)
    }

    private static func stringify(_ value: Any) -> String {
        if let s = value as? String { return s }
        if let b = value as? Bool { return b ? "true" : "false" }
        if let n = value as? NSNumber { return n.stringValue }
        if let arr = value as? [Any] { return arr.map { stringify($0) }.joined(separator: ", ") }
        if value is NSNull { return "" }
        return "\(value)"
    }

    fileprivate final class FragmentListNode {
        let marker: String
        let content: String
        var children: [FragmentListNode] = []
        init(marker: String, content: String) {
            self.marker = marker
            self.content = content
        }
    }

    static func transformFragmentLists(_ markdown: inout String, inlineHTML: (String) -> String) {
        let lines = markdown.components(separatedBy: "\n")
        guard let re = try? NSRegularExpression(pattern: #"^(\s*)([-*+]|\d+[.)])\s+(.+)$"#) else { return }
        var out: [String] = []
        var i = 0
        var inFence = false
        var fenceMarker = ""
        func match(_ line: String) -> (indent: String, indentCount: Int, marker: String, content: String)? {
            let ns = line as NSString
            guard let m = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
            let indent = ns.substring(with: m.range(at: 1))
            let count = indent.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            let rawMarker = ns.substring(with: m.range(at: 2))
            let normalized = rawMarker.first?.isNumber == true ? "1)" : "*"
            return (indent, count, normalized, ns.substring(with: m.range(at: 3)))
        }
        func render(_ nodes: [FragmentListNode]) -> String {
            var html = ""
            var idx = 0
            while idx < nodes.count {
                let marker = nodes[idx].marker
                let tag = marker == "1)" ? "ol" : "ul"
                var group: [FragmentListNode] = []
                while idx < nodes.count, nodes[idx].marker == marker {
                    group.append(nodes[idx])
                    idx += 1
                }
                html += "<\(tag) class=\"marp-fragment-list\">"
                for node in group {
                    var inner = inlineHTML(node.content)
                    if !node.children.isEmpty { inner += render(node.children) }
                    html += "<li class=\"fragment\">\(inner)</li>"
                }
                html += "</\(tag)>"
            }
            return html
        }
        while i < lines.count {
            let line = lines[i]
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line)
                i += 1
                continue
            }
            if !inFence, let first = match(line) {
                var roots: [FragmentListNode] = []
                var stack: [(indent: Int, node: FragmentListNode)] = []
                var j = i
                let baseIndent = first.indentCount
                while j < lines.count {
                    let nextTrim = lines[j].trimmingCharacters(in: .whitespaces)
                    if nextTrim.hasPrefix("```") || nextTrim.hasPrefix("~~~") { break }
                    guard let m = match(lines[j]), m.indentCount >= baseIndent else { break }
                    let node = FragmentListNode(marker: m.marker, content: m.content)
                    while let top = stack.last, top.indent >= m.indentCount {
                        stack.removeLast()
                    }
                    if let parent = stack.last {
                        parent.node.children.append(node)
                    } else {
                        roots.append(node)
                    }
                    stack.append((m.indentCount, node))
                    j += 1
                }
                out.append(render(roots))
                out.append("")
                i = j
                continue
            }
            out.append(line)
            i += 1
        }
        markdown = out.joined(separator: "\n")
    }


    /// Find Marp directive comments anywhere in a slide body, remove them
    /// from the markdown, and return their parsed dictionaries in order.
    static func extractInlineMarpDirectives(_ markdown: inout String) -> [[String: String]] {
        var out: [[String: String]] = []
        var searchStart = markdown.startIndex
        while let open = markdown[searchStart...].range(of: "<!--") {
            guard let close = markdown[open.upperBound...].range(of: "-->") else { break }
            let inner = String(markdown[open.upperBound..<close.lowerBound])
            if inner.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(".slide:") {
                searchStart = close.upperBound
                continue
            }
            guard let dirs = MarpCompat.parseDirectiveComment(inner) else {
                searchStart = close.upperBound
                continue
            }
            out.append(dirs)
            markdown.removeSubrange(open.lowerBound..<close.upperBound)
            searchStart = open.lowerBound
        }
        return out
    }


    static func updateDirectiveState(_ dirs: [String: String],
                                             carried: inout [String: String],
                                             spot: inout [String: String]) {
        for (rawKey, val) in dirs {
            let isSpot = rawKey.hasPrefix("_")
            let key = isSpot ? String(rawKey.dropFirst()) : rawKey
            guard MarpCompat.localDirectiveKeys.contains(key) else { continue }
            if isSpot {
                spot[key] = val
            } else {
                carried[key] = val
                spot.removeValue(forKey: key)
            }
        }
    }


    /// Marp fitting header: `# <!-- fit --> Long title` → `<h1 class="marp-fit">…</h1>`
    /// (the template JS shrinks the heading to fit one line).
    static func transformFitHeadings(_ markdown: inout String, inlineHTML: (String) -> String) {
        let lines = markdown.components(separatedBy: "\n")
        var out: [String] = []
        var inFence = false
        var fenceMarker = ""
        let headRE = try? NSRegularExpression(pattern: #"^(#{1,6})\s+(.+)$"#)
        let fitRE = try? NSRegularExpression(pattern: #"<!--\s*fit\s*-->"#, options: .caseInsensitive)
        for line in lines {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line)
                continue
            }
            if !inFence, let hre = headRE, let fre = fitRE {
                let ns = line as NSString
                if let m = hre.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
                   m.numberOfRanges > 2 {
                    let level = ns.substring(with: m.range(at: 1)).count
                    let raw = ns.substring(with: m.range(at: 2))
                    let rawNS = raw as NSString
                    let r = NSRange(location: 0, length: rawNS.length)
                    if fre.firstMatch(in: raw, range: r) != nil {
                        let cleaned = fre.stringByReplacingMatches(in: raw, range: r, withTemplate: "")
                            .trimmingCharacters(in: .whitespaces)
                        out.append("<h\(level) class=\"marp-fit\">\(inlineHTML(cleaned))</h\(level)>")
                        out.append("")
                        continue
                    }
                }
            }
            out.append(line)
        }
        markdown = out.joined(separator: "\n")
    }



    struct BackgroundSpec {
        let url: String
        let side: String?
        let percent: Int?
        let size: String?
        let vertical: Bool
    }


    /// Extract Marp `![bg ...](url)` lines from a slide and remove them.
    static func extractBackgroundImages(_ markdown: inout String) -> [BackgroundSpec] {
        let pattern = try! NSRegularExpression(pattern: #"^\s*!\[bg(?:\s+([^\]]*))?\]\(\s*([^)]+?)\s*\)\s*$"#)
        var specs: [BackgroundSpec] = []
        var out: [String] = []
        var inFence = false
        var fenceMarker = ""
        for line in markdown.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line)
                continue
            }
            if !inFence {
                let ns = line as NSString
                if let m = pattern.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                    let opts = m.range(at: 1).location == NSNotFound ? "" : ns.substring(with: m.range(at: 1))
                    let url = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                    specs.append(parseBackgroundOptions(opts, url: cleanCSSURL(url)))
                    continue
                }
            }
            out.append(line)
        }
        markdown = out.joined(separator: "\n")
        return specs
    }

    private static func parseBackgroundOptions(_ raw: String, url: String) -> BackgroundSpec {
        var side: String?
        var percent: Int?
        var size: String?
        var vertical = false
        for token in raw.split(whereSeparator: { $0 == " " || $0 == "\t" }) {
            let t = token.lowercased()
            if t == "left" || t == "right" {
                side = t
            } else if t.hasPrefix("left:") || t.hasPrefix("right:") {
                let parts = t.split(separator: ":")
                side = String(parts[0])
                if parts.count > 1, let n = Int(parts[1].replacingOccurrences(of: "%", with: "")) {
                    percent = min(90, max(10, n))
                }
            } else if t == "vertical" {
                vertical = true
            } else if ["cover", "contain", "fit", "auto"].contains(t) {
                size = t == "fit" ? "contain" : t
            } else if t.hasSuffix("%"), let _ = Int(t.dropLast()) {
                size = String(token)
            }
        }
        return BackgroundSpec(url: url, side: side, percent: percent, size: size, vertical: vertical)
    }

    private static func escapedCSSURL(_ url: String) -> String {
        url.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\"", with: "%22")
    }

    static func applyBackgroundImages(_ specs: [BackgroundSpec], to meta: inout [String: String]) -> String {
        func addClass(_ cls: String, to meta: inout [String: String]) {
            let existing = meta["class"] ?? ""
            if existing.split(separator: " ").map(String.init).contains(cls) { return }
            meta["class"] = existing.isEmpty ? cls : existing + " " + cls
        }
        guard !specs.isEmpty else { return "" }
        if specs.count == 1, specs[0].side == nil {
            let s = specs[0]
            meta["data-background-image"] = s.url
            meta["data-background-size"] = s.size ?? "cover"
            meta["data-background-position"] = "center"
            return ""
        }
        let hasSplit = specs.contains { $0.side != nil }
        let vertical = specs.contains { $0.vertical }
        let distinctSides = Set(specs.compactMap { $0.side })
        if hasSplit && distinctSides.count > 1 {
            // Both left and right panes (Marp split backgrounds).
            addClass("marp-has-bg", to: &meta)
            if vertical { addClass("marp-bg-vertical", to: &meta) }
            var paneHTML = ""
            var styles: [String] = []
            for side in ["left", "right"] {
                let group = specs.filter { $0.side == side }
                guard !group.isEmpty else { continue }
                let pct = group.compactMap { $0.percent }.last ?? 50
                let varName = side == "left" ? "--marp-split-left" : "--marp-split-right"
                styles.append("\(varName):\(pct)%")
                var images = ""
                for spec in group {
                    let bgURL = escapedCSSURL(spec.url)
                    let size = spec.size ?? "cover"
                    images += "<div class=\"marp-bg-image\" style=\"background-image:url('\(bgURL)');background-size:\(size)\"></div>"
                }
                paneHTML += "<div class=\"marp-bg-pane marp-bg-pane-\(side)\" style=\"top:0;bottom:0;\(side == "left" ? "left:0" : "right:0");width:var(\(varName));\">\(images)</div>"
            }
            if !styles.isEmpty {
                let existingStyle = meta["style"] ?? ""
                let varPart = styles.joined(separator: ";")
                meta["style"] = existingStyle.isEmpty ? varPart : existingStyle + ";" + varPart
            }
            return paneHTML
        }
        if hasSplit {
            let side = specs.reversed().compactMap { $0.side }.first ?? "left"
            let pct = specs.reversed().compactMap { $0.percent }.first ?? 50
            let chosen = specs.filter { $0.side == side || $0.side == nil }
            addClass("marp-bg-\(side)", to: &meta)
            addClass("marp-has-bg", to: &meta)
            if vertical { addClass("marp-bg-vertical", to: &meta) }
            let existingStyle = meta["style"] ?? ""
            let varPart = "--marp-split:\(pct)%"
            meta["style"] = existingStyle.isEmpty ? varPart : existingStyle + ";" + varPart
            var images = ""
            for spec in chosen {
                let bgURL = escapedCSSURL(spec.url)
                let size = spec.size ?? "cover"
                images += "<div class=\"marp-bg-image\" style=\"background-image:url('" + bgURL + "');background-size:\(size)\"></div>"
            }
            return "<div class=\"marp-bg-pane\">\(images)</div>"
        }
        addClass("marp-has-bg", to: &meta)
        if vertical { addClass("marp-bg-vertical", to: &meta) }
        var images = ""
        for spec in specs {
            let bgURL = escapedCSSURL(spec.url)
            let size = spec.size ?? "cover"
            images += "<div class=\"marp-bg-image\" style=\"background-image:url('" + bgURL + "');background-size:\(size)\"></div>"
        }
        return "<div class=\"marp-bg-pane marp-bg-full\">\(images)</div>"
    }


    private static func cleanCSSURL(_ value: String) -> String {
        var v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.hasPrefix("url("), v.hasSuffix(")") {
            v = String(v.dropFirst(4).dropLast()).trimmingCharacters(in: .whitespaces)
            if v.count >= 2, (v.hasPrefix("\"") || v.hasPrefix("'")),
               let first = v.first, v.hasSuffix(String(first)) {
                v = String(v.dropFirst().dropLast())
            }
        }
        return v
    }


}
