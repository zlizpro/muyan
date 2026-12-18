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
}
