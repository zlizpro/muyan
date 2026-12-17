import Foundation

struct PreflightIssue {
    enum Severity: String { case error = "❌", warning = "⚠️", info = "ℹ️" }
    let severity: Severity
    let slide: Int?
    let message: String
}

/// Lightweight pre-export audit: empty slides, missing local images/links,
/// duplicate titles, and slides detected as overflowing the safe area.
enum DeckPreflight {
    static func check(text: String, fileURL: URL?, overflowSlides: Set<Int> = [], deck: MarkdownDeck? = nil) -> [PreflightIssue] {
        let parsed = deck ?? MarkdownPipeline.render(text: text)
        let baseDir = fileURL?.deletingLastPathComponent()
        var issues: [PreflightIssue] = []
        var seenTitles: [String: Int] = [:]

        for (idx, slide) in parsed.slides.enumerated() {
            let n = idx + 1
            let html = slide.html

            // 1. empty slide (strip style/aside/header/footer/tags)
            var plain = html
                .replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: "", options: .regularExpression)
                .replacingOccurrences(of: "<aside[\\s\\S]*?</aside>", with: "", options: .regularExpression)
                .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if plain.isEmpty { issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页没有可见内容")) }
            if plain.count > 180 {
                issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页文字较多（\(plain.count) 字），建议精简或拆分为两页"))
            }
            let bulletCount: Int = {
                guard let re = try? NSRegularExpression(pattern: #"<li[^>]*>"#, options: .caseInsensitive) else { return 0 }
                return re.numberOfMatches(in: html, range: NSRange(location: 0, length: (html as NSString).length))
            }()
            if bulletCount > 6 {
                issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页要点较多（\(bulletCount) 条），建议分页或合并"))
            }

            // 2. missing local images
            var imgSources: [String] = []
            if let re = try? NSRegularExpression(pattern: #"<img[^>]+src=["']([^"']+)["']"#, options: .caseInsensitive) {
                let ns = html as NSString
                imgSources += re.matches(in: html, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
            }
            if let bg = slide.meta["data-background-image"], !bg.isEmpty { imgSources.append(bg) }
            if let re = try? NSRegularExpression(pattern: #"background-image\s*:\s*url\(['"]?([^'")]+)"#) {
                let ns = html as NSString
                imgSources += re.matches(in: html, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
            }
            for src in Array(Set(imgSources)) {
                if isRemote(src) || src.hasPrefix("muyan-pdf:") || src.hasPrefix("/") { continue }
                if let baseDir {
                    let path = baseDir.appendingPathComponent(src).path
                    if !FileManager.default.fileExists(atPath: path) {
                        issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页图片不存在：\(src)"))
                    }
                }
            }

            // 2a-pre. tiny inline font sizes (readability reminder)
            if let fsRe = try? NSRegularExpression(pattern: #"font-size\s*:\s*([0-9.]+)\s*px"#, options: .caseInsensitive) {
                let fns = html as NSString
                var smallest = Double.greatestFiniteMagnitude
                for m in fsRe.matches(in: html, range: NSRange(location: 0, length: fns.length)) {
                    if let v = Double(fns.substring(with: m.range(at: 1))) { smallest = min(smallest, v) }
                }
                if smallest < 16 {
                    issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页存在较小字号（\(Int(smallest))px < 16px），可能影响投影可读性"))
                }
            }

            // 2a. images without alt text (accessibility reminder)
            if let imgRe = try? NSRegularExpression(pattern: #"<img\b[^>]*>"#, options: .caseInsensitive) {
                let ins = html as NSString
                for m in imgRe.matches(in: html, range: NSRange(location: 0, length: ins.length)) {
                    let tag = ins.substring(with: m.range)
                    if !tag.lowercased().contains("alt=") {
                        issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页图片缺少替代文字（alt）"))
                    }
                }
            }

            // 2b. missing local media + remote iframe reminder
            var mediaSources: [String] = []
            if let re = try? NSRegularExpression(pattern: #"<(?:video|audio|source)[^>]+src=["']([^"']+)["']"#, options: .caseInsensitive) {
                let ns = html as NSString
                mediaSources += re.matches(in: html, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range(at: 1)) }
            }
            if let bgVideo = slide.meta["data-background-video"], !bgVideo.isEmpty {
                mediaSources += bgVideo.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            }
            for src in Array(Set(mediaSources)) {
                if isRemote(src) || src.hasPrefix("muyan-pdf:") || src.hasPrefix("/") { continue }
                if let baseDir {
                    let path = baseDir.appendingPathComponent(src).path
                    if !FileManager.default.fileExists(atPath: path) {
                        issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页媒体文件不存在：\(src)"))
                    }
                }
            }
            if let bgIframe = slide.meta["data-background-iframe"], isRemote(bgIframe) {
                issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页使用在线背景 iframe，演示时需要联网：\(bgIframe)"))
            }
            if let vis = slide.visibility {
                if vis == "hidden" {
                    issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页设为隐藏（hidden），播放时会跳过"))
                } else if vis == "uncounted" {
                    issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页不计数（uncounted），不计入页码总数"))
                }
            }
            // 3. missing local links (from the slide's markdown source slice)
            if let start = MarkdownPipeline.slideStartOffset(idx, in: text) {
                let ns = text as NSString
                let end = idx + 1 < parsed.slides.count
                    ? (MarkdownPipeline.slideStartOffset(idx + 1, in: text) ?? ns.length)
                    : ns.length
                if start < end {
                    let slice = ns.substring(with: NSRange(location: start, length: end - start))
                    if let re = try? NSRegularExpression(pattern: #"(?<!!)\[[^\]]*\]\(([^)\s]+)"#) {
                        let sns = slice as NSString
                        for m in re.matches(in: slice, range: NSRange(location: 0, length: sns.length)) {
                            let target = sns.substring(with: m.range(at: 1))
                            if target.hasPrefix("#") || isRemote(target) || target.hasPrefix("mailto:") || target.hasPrefix("tel:") { continue }
                            if let baseDir {
                                let clean = target.components(separatedBy: "#").first ?? target
                                if clean.isEmpty { continue }
                                let path = baseDir.appendingPathComponent(clean).path
                                if !FileManager.default.fileExists(atPath: path) {
                                    issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页链接目标不存在：\(target)"))
                                }
                            }
                        }
                    }
                }
            }

            // 4. duplicate title
            if let re = try? NSRegularExpression(pattern: #"<h[1-6][^>]*>([\s\S]*?)</h[1-6]>"#, options: .caseInsensitive),
               let m = re.firstMatch(in: html, range: NSRange(location: 0, length: (html as NSString).length)) {
                let raw = (html as NSString).substring(with: m.range(at: 1))
                let title = raw.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty {
                    if title.count > 24 {
                        issues.append(PreflightIssue(severity: .info, slide: n, message: "第 \(n) 页标题较长（\(title.count) 字），建议控制在 24 字以内"))
                    }
                    if let first = seenTitles[title] {
                        issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页标题与第 \(first) 页重复：\(title)"))
                    } else {
                        seenTitles[title] = n
                    }
                }
            }

            // 5. detected overflow
            if overflowSlides.contains(idx) {
                issues.append(PreflightIssue(severity: .warning, slide: n, message: "第 \(n) 页内容可能溢出安全区（可尝试 autoScaling: true 或精简内容）"))
            }
        }
        if !parsed.slides.isEmpty && parsed.slides.allSatisfy({ $0.notes.allSatisfy { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } }) {
            issues.append(PreflightIssue(severity: .info, slide: nil, message: "整份演示还没有演讲者备注，可在每页写 <!-- 备注 -->"))
        }
        // Surface directive diagnostics (muyan strict errors, background conflicts, etc.)
        for d in parsed.diagnostics {
            let sev: PreflightIssue.Severity
            switch d.severity {
            case .error: sev = .error
            case .warning: sev = .warning
            case .info: sev = .info
            }
            let prefix = "[\(d.source.rawValue)]"
            let slide = d.slideIndex.map { $0 + 1 }
            let linePart = d.line.map { L10n.t(" 第\($0)行", " line \($0)") } ?? ""
            issues.append(PreflightIssue(severity: sev, slide: slide, message: "\(prefix) \(d.message)（\(d.key)\(linePart)）"))
        }
        return issues
    }

    private static func isRemote(_ s: String) -> Bool {
        let lower = s.lowercased()
        return lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("data:") || lower.hasPrefix("//")
    }

    static func reportText(_ issues: [PreflightIssue]) -> String {
        if issues.isEmpty { return "✅ 全部通过，没有发现明显问题。" }
        return issues.map { issue in "\(issue.severity.rawValue) \(issue.message)" }.joined(separator: "\n")
    }

}
