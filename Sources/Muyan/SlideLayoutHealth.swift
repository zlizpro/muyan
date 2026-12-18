import Foundation

struct SlideLayoutIssue: Equatable {
    enum Severity { case info, warning }
    let severity: Severity
    let zh: String
    let en: String
    var text: String { L10n.t(zh, en) }
}

enum SlideLayoutHealth {
    static func issues(document: ComposerDocument, overflow: Bool = false) -> [SlideLayoutIssue] {
        var out: [SlideLayoutIssue] = []
        let title = document.text("title").trimmingCharacters(in: .whitespacesAndNewlines)
        let subtitle = document.text("subtitle")
        let quote = document.text("quote")
        let bullets = document.bullets("bullets")
        let left = document.bullets("leftBullets")
        let right = document.bullets("rightBullets")
        let allBullets = bullets.isEmpty ? left + right : bullets
        let hasImageField = document.fields.contains { $0.id == "imagePath" }
        let imagePath = document.text("imagePath").trimmingCharacters(in: .whitespacesAndNewlines)

        if overflow {
            out.append(.init(severity: .warning,
                             zh: "内容可能溢出安全区，建议开启自动缩放或精简内容",
                             en: "Content may overflow the safe area; enable auto-scaling or shorten it"))
        }
        if allBullets.count > 5 {
            out.append(.init(severity: .warning,
                             zh: "要点偏多（\(allBullets.count) 条），建议拆页或合并",
                             en: "Too many points (\(allBullets.count)); split or merge them"))
        }
        if document.fields.contains(where: { $0.id == "leftBullets" }) {
            let l = left.count, r = right.count
            if (l == 0) != (r == 0) || abs(l - r) >= 3 {
                out.append(.init(severity: .info,
                                 zh: "左右栏内容不平衡，建议左右各放 2–3 条",
                                 en: "Left and right columns are unbalanced; aim for 2–3 points each"))
            }
        }
        if hasImageField && imagePath.isEmpty {
            out.append(.init(severity: .warning,
                             zh: "当前版式需要一张图片，请选择图片或在排版面板填写图片路径",
                             en: "This layout needs an image; choose one or fill the image path"))
        } else if hasImageField && !imagePath.isEmpty && document.fields.contains(where: { $0.id == "imageCaption" })
                    && document.text("imageCaption").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            out.append(.init(severity: .info,
                             zh: "图片还没有说明文字（会显示为图片下方图注）",
                             en: "The image has no caption yet (shown below the image)"))
        }
        if document.fields.contains(where: { $0.id == "quote" }) && quote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            out.append(.init(severity: .info,
                             zh: "金句页还没有引用内容，建议只保留一句核心观点",
                             en: "The quote slide has no quote yet; keep one key line"))
        }
        if document.fields.contains(where: { $0.id == "title" }) && title.isEmpty && !allBullets.isEmpty {
            out.append(.init(severity: .info,
                             zh: "页面还缺少标题",
                             en: "This slide is missing a title"))
        }
        let textLength = (title.count + subtitle.count + quote.count + allBullets.joined().count)
        if textLength > 180 {
            out.append(.init(severity: .info,
                             zh: "文字偏多（\(textLength) 字），建议精简或拆成两页",
                             en: "Text is dense (\(textLength) chars); shorten or split the slide"))
        }
        return out
    }

    /// Trim whitespace / collapse excessive blank lines without deleting content.
    static func tidy(_ document: ComposerDocument) -> ComposerDocument {
        var d = document
        func cleanText(_ s: String) -> String {
            let lines = s.replacingOccurrences(of: "\r\n", with: "\n")
                .components(separatedBy: "\n")
                .map { line -> String in
                    var l = line
                    while l.last == " " || l.last == "\t" { l.removeLast() }
                    return l
                }
            var out: [String] = []
            var blanks = 0
            for l in lines {
                if l.trimmingCharacters(in: .whitespaces).isEmpty {
                    blanks += 1
                    if blanks > 2 { continue }
                    out.append("")
                } else {
                    blanks = 0
                    out.append(l)
                }
            }
            return out.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        for f in d.fields {
            switch f.kind {
            case .bullets:
                let items = (d.values[f.id]?.bulletItems ?? [])
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                d.values[f.id] = .bullets(items)
            case .line, .url, .image:
                let s = d.values[f.id]?.text ?? ""
                d.values[f.id] = .text(s.trimmingCharacters(in: .whitespacesAndNewlines))
            case .paragraph:
                let s = d.values[f.id]?.text ?? ""
                d.values[f.id] = .text(cleanText(s))
            }
        }
        d.extra = cleanText(d.extra)
        return d
    }
}
