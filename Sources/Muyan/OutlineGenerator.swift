import Foundation

/// Turns a simple text outline into Markdown slides.
/// Each non-empty, non-bullet line starts a new slide; lines starting with
/// "-", "*" or "+" become bullet items on the current slide.
enum OutlineGenerator {
    static func markdown(from outline: String) -> String {
        struct Draft { var title: String; var bullets: [String] }
        var drafts: [Draft] = []
        for raw in outline.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                let item = String(line.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                guard !item.isEmpty else { continue }
                if drafts.isEmpty { drafts.append(Draft(title: "", bullets: [])) }
                drafts[drafts.count - 1].bullets.append(item)
            } else {
                let title = line.hasPrefix("#") ? line.drop(while: { $0 == "#" }).trimmingCharacters(in: .whitespaces) : line
                drafts.append(Draft(title: title, bullets: []))
            }
        }
        guard !drafts.isEmpty else { return "" }
        var pages: [String] = []
        for d in drafts {
            var page = ""
            if !d.title.isEmpty { page += "## \(d.title)\n" }
            if !d.bullets.isEmpty {
                if !page.isEmpty { page += "\n" }
                page += d.bullets.map { "- \($0)" }.joined(separator: "\n") + "\n"
            }
            pages.append(page.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return pages.joined(separator: "\n\n---\n\n") + "\n"
    }

    static func append(to text: String, outline: String) -> String {
        let generated = markdown(from: outline)
        guard !generated.isEmpty else { return text }
        let base = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { return generated }
        return base + "\n\n---\n\n" + generated
    }
}
