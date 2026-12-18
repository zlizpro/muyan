import Foundation
import Yams

/// Read-only Slidev compatibility adapter (block frontmatter subset).
enum SlidevCompat {
    /// Slidev-style block frontmatter: a ```yaml block at the very beginning of
    /// slide content defines that slide's frontmatter. Lines are blanked so
    /// source line mapping stays stable.
    static func extractBlockFrontmatter(_ slideLines: inout [String]) -> [String: String]? {
        var start: Int?
        for (i, line) in slideLines.enumerated() {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.isEmpty { continue }
            if t == "```yaml" || t == "```yml" { start = i }
            break
        }
        guard let start else { return nil }
        var end: Int?
        for j in (start + 1)..<slideLines.count {
            if slideLines[j].trimmingCharacters(in: .whitespaces) == "```" { end = j; break }
        }
        guard let end else { return nil }
        let yaml = Array(slideLines[(start + 1)..<end]).joined(separator: "\n")
        guard let obj = try? Yams.load(yaml: yaml) as? [String: Any], !obj.isEmpty else { return nil }
        var out: [String: String] = [:]
        for (k, v) in obj { out[k] = stringify(v) }
        for i in start...end { slideLines[i] = "" }
        return out
    }

    private static func stringify(_ value: Any) -> String {
        if let s = value as? String { return s }
        if let b = value as? Bool { return b ? "true" : "false" }
        if let n = value as? NSNumber { return n.stringValue }
        if let arr = value as? [Any] { return arr.map { stringify($0) }.joined(separator: ", ") }
        if value is NSNull { return "" }
        return "\(value)"
    }
}
