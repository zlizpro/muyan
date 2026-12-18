import Foundation

/// Read-only Reveal legacy comment adapter (`<!-- .slide: ... -->`).
enum RevealLegacyCompat {
    /// `<!-- .slide: data-background="#000" -->` key/value pairs.
    static func parseSlideMeta(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        // Split key="a, b" pairs on commas outside quotes so CSS gradients and
        // multi-source media URLs keep their commas.
        var pairs: [String] = []
        var cur = ""
        var quote: Character?
        for ch in text {
            if let q = quote {
                cur.append(ch)
                if ch == q { quote = nil }
            } else if ch == "\"" || ch == "'" {
                quote = ch
                cur.append(ch)
            } else if ch == "," {
                pairs.append(cur)
                cur = ""
            } else {
                cur.append(ch)
            }
        }
        pairs.append(cur)
        for pair in pairs {
            let token = pair.trimmingCharacters(in: .whitespaces)
            guard !token.isEmpty else { continue }
            guard let eq = token.firstIndex(of: "=") else {
                // Valueless boolean attribute, e.g. `data-auto-animate`.
                out[token] = ""
                continue
            }
            let key = token[token.startIndex..<eq].trimmingCharacters(in: .whitespaces)
            var value = String(token[token.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if value.count >= 2, (value.first == "\"" || value.first == "'") {
                value = String(value.dropFirst().dropLast())
            }
            if !key.isEmpty {
                out[key] = value
            }
        }
        return out
    }

    /// Merge per-slide Reveal attributes (`<!-- .slide: key="value" -->`)
    /// for one slide. Passing nil/empty for a key removes it. Other comments
    /// (speaker notes) and the rest of the deck stay untouched.
    static func updateSlideMeta(slideIndex: Int, updates: [String: String?], in text: String) -> String {
        guard let src = MarkdownPipeline.slideSource(slideIndex, in: text) else { return text }
        let lines = src.components(separatedBy: "\n")
        var meta: [String: String] = [:]
        var metaLines: [Int] = []
        var i = 0
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("<!--"), t.hasSuffix("-->") else { break }
            let inner = String(t.dropFirst(4).dropLast(3)).trimmingCharacters(in: .whitespaces)
            if inner.hasPrefix(".slide:") {
                metaLines.append(i)
                for (k, v) in RevealLegacyCompat.parseSlideMeta(String(inner.dropFirst(8))) { meta[k] = v }
            }
            i += 1
        }
        for (k, v) in updates {
            if let v, !v.isEmpty { meta[k] = v } else { meta.removeValue(forKey: k) }
        }
        let metaLine: String? = meta.isEmpty ? nil : "<!-- .slide: " +
            meta.keys.sorted().map { "\($0)=\"\(meta[$0]!)\"" }.joined(separator: ", ") + " -->"
        var outLines: [String] = []
        var inserted = false
        for (idx, line) in lines.enumerated() {
            if metaLines.contains(idx) {
                if let ml = metaLine, !inserted {
                    outLines.append(ml)
                    inserted = true
                }
                continue
            }
            outLines.append(line)
        }
        if let ml = metaLine, !inserted { outLines.insert(ml, at: 0) }
        return MarkdownPipeline.replaceSlide(slideIndex, with: outLines.joined(separator: "\n"), in: text)
    }


}
