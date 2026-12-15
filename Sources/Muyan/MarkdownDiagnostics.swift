import Foundation

/// Lightweight, offline markdown checks shown in the editor status bar.
/// These catch the mistakes that are most likely to break a live talk.
struct MarkdownDiagnostic: Equatable {
    enum Severity { case warning, error }
    let line: Int
    let message: String
    let severity: Severity
}

enum MarkdownDiagnostics {
    static func check(text: String, baseURL: URL?) -> [MarkdownDiagnostic] {
        var out: [MarkdownDiagnostic] = []
        let lines = text.components(separatedBy: "\n")

        // 1. frontmatter fence balance + basic "key: value" shape
        if let first = lines.first, first.trimmingCharacters(in: .whitespaces) == "---" {
            var close: Int?
            for i in 1..<max(1, lines.count) {
                if lines[i].trimmingCharacters(in: .whitespaces) == "---" { close = i; break }
            }
            if let c = close {
                for i in 1..<c where !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                    let l = lines[i]
                    if !l.contains(":") && !l.hasPrefix(" ") && !l.hasPrefix("\t") && !l.hasPrefix("-") {
                        out.append(MarkdownDiagnostic(line: i + 1,
                                                       message: L10n.t("frontmatter 行缺少 key: value：\(l)", "Frontmatter line is missing key: value: \(l)"),
                                                       severity: .warning))
                    }
                }
            } else {
                // No closing fence: treat everything as frontmatter unless a
                // clear opening content line exists later; keep it simple.
                out.append(MarkdownDiagnostic(line: 1, message: L10n.t("frontmatter 缺少结束的 ---", "Frontmatter is missing its closing ---"), severity: .error))
            }
        }

        // 2. code fences (odd count = unclosed) and collect fence line ranges
        var inFence = false
        var fenceStart = 0
        var fencedLines = Set<Int>()
        for (i, l) in lines.enumerated() {
            let t = l.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                if inFence { inFence = false } else { inFence = true; fenceStart = i + 1 }
                fencedLines.insert(i)
            } else if inFence {
                fencedLines.insert(i)
            }
        }
        if inFence {
            out.append(MarkdownDiagnostic(line: fenceStart, message: L10n.t("代码围栏没有关闭", "Unclosed code fence"), severity: .error))
        }

        // 3. math dollars outside code fences: odd count
        var dollars = 0
        for (i, l) in lines.enumerated() where !fencedLines.contains(i) {
            let ns = l as NSString
            var escaped = false
            for j in 0..<ns.length {
                let ch = ns.character(at: j)
                if ch == 92 { escaped.toggle(); continue } // backslash
                if ch == 36 && !escaped { dollars += 1 }   // $
                escaped = false
            }
        }
        if dollars % 2 != 0 {
            out.append(MarkdownDiagnostic(line: lines.count, message: L10n.t("公式 $ 符号数量不成对", "Unbalanced $ math delimiters"), severity: .warning))
        }

        // 4. local image paths that do not exist
        if let base = baseURL {
            let pattern = try? NSRegularExpression(pattern: "!\\[[^\\]]*\\]\\(([^)\\s]+)")
            for (i, l) in lines.enumerated() where !fencedLines.contains(i) {
                guard let pattern else { continue }
                let ns = l as NSString
                let matches = pattern.matches(in: l, range: NSRange(location: 0, length: ns.length))
                for m in matches where m.numberOfRanges > 1 {
                    let raw = ns.substring(with: m.range(at: 1))
                    let path = raw.removingPercentEncoding ?? raw
                    if path.hasPrefix("http://") || path.hasPrefix("https://") || path.hasPrefix("data:") || path.hasPrefix("#") { continue }
                    let candidate = URL(fileURLWithPath: path, relativeTo: base).standardizedFileURL
                    if !FileManager.default.fileExists(atPath: candidate.path) {
                        out.append(MarkdownDiagnostic(line: i + 1,
                                                       message: L10n.t("图片不存在：\(path)", "Image not found: \(path)"),
                                                       severity: .warning))
                    }
                }
            }
        }

        return out
    }
}
