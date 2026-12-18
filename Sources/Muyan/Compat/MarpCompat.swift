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
}
