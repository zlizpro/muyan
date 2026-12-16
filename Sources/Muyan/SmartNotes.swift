import Foundation

/// Local, deterministic "smart" helpers: speaker-note drafts and layout
/// hints derived from the rendered deck (no network / no external AI).
enum SmartNotes {
    static func draft(for deck: MarkdownDeck, title: String) -> String {
        var lines: [String] = ["# \(title) — 演讲备注草稿", ""]
        for (i, slide) in deck.slides.enumerated() {
            lines.append("## 第 \(i + 1) 页")
            if !slide.notes.isEmpty {
                lines.append(slide.notes.joined(separator: "\n\n"))
            } else {
                let info = outline(from: slide.html)
                if let t = info.title { lines.append("标题：\(t)") }
                if !info.points.isEmpty {
                    lines.append("要点：")
                    for p in info.points.prefix(6) { lines.append("- \(p)") }
                }
                lines.append("讲解提示：先点出本页主题，再按要点依次展开，最后用一句话总结。")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    private static func outline(from html: String) -> (title: String?, points: [String]) {
        var title: String?
        var points: [String] = []
        let flat = html
            .replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "<aside[\\s\\S]*?</aside>", with: "", options: .regularExpression)
        func texts(_ pattern: String) -> [String] {
            guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
            let ns = flat as NSString
            return re.matches(in: flat, range: NSRange(location: 0, length: ns.length)).map { m in
                let raw = ns.substring(with: m.range(at: 1))
                return raw.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .replacingOccurrences(of: "&amp;", with: "&")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
        }
        let headings = texts(#"<h[1-6][^>]*>([\s\S]*?)</h[1-6]>"#)
        if let first = headings.first(where: { !$0.isEmpty }) { title = first }
        for extra in headings where extra != title && !extra.isEmpty { points.append(extra) }
        for li in texts(#"<li[^>]*>([\s\S]*?)</li>"#) where !li.isEmpty { points.append(li) }
        for p in texts(#"<p[^>]*>([\s\S]*?)</p>"#) where !p.isEmpty { points.append(p) }
        return (title, points)
    }
}
