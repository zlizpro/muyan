import Foundation

enum ComposerFieldKind: Equatable, Sendable {
    case line
    case paragraph
    case bullets
    case image
    case url
}

struct ComposerField: Equatable, Sendable {
    let id: String
    let labelZh: String
    let labelEn: String
    let kind: ComposerFieldKind
    let placeholderZh: String
    let placeholderEn: String
    var label: String { L10n.t(labelZh, labelEn) }
    var placeholder: String { L10n.t(placeholderZh, placeholderEn) }
}

enum ComposerValue: Equatable, Sendable {
    case text(String)
    case bullets([String])

    var text: String {
        switch self { case .text(let s): return s; case .bullets: return "" }
    }
    var bulletItems: [String] {
        switch self { case .bullets(let a): return a; case .text: return [] }
    }
}

struct ComposerDocument: Equatable, Sendable {
    var recipeID: String
    var prefix: String
    var fields: [ComposerField]
    var values: [String: ComposerValue]
    var extra: String

    func text(_ id: String) -> String { values[id]?.text ?? "" }
    func bullets(_ id: String) -> [String] { values[id]?.bulletItems ?? [] }
}

/// Parses a slide into beginner-friendly form fields and serializes the fields
/// back into canonical Markdown (muyan layout + ::: col columns). Anything the
/// form doesn't understand is kept in `extra` as raw Markdown.
enum SlideComposer {
    static func fields(for recipeID: String) -> [ComposerField] {
        func f(_ id: String, _ lzh: String, _ len: String, _ kind: ComposerFieldKind,
               _ pzh: String = "", _ pen: String = "") -> ComposerField {
            ComposerField(id: id, labelZh: lzh, labelEn: len, kind: kind, placeholderZh: pzh, placeholderEn: pen)
        }
        switch recipeID {
        case "default", "big-points":
            return [
                f("title", "页面标题", "Slide title", .line, "页面标题", "Slide Title"),
                f("bullets", "要点", "Bullet points", .bullets, "要点一", "Point one"),
            ]
        case "cover":
            return [
                f("title", "标题", "Title", .line, "标题", "Title"),
                f("subtitle", "副标题 / 演讲人", "Subtitle / speaker", .line, "副标题 / 演讲人", "Subtitle / Speaker"),
            ]
        case "section":
            return [
                f("title", "章节标题", "Section title", .line, "章节标题", "Section title"),
                f("subtitle", "简短说明", "Short lead-in", .line, "简短说明", "Short lead-in"),
            ]
        case "center", "intro", "statement":
            let labels: (String, String, String, String)
            switch recipeID {
            case "intro": labels = ("自我介绍", "Introduction", "姓名 / 角色 / 今天分享什么", "Name / Role / What you will cover")
            case "statement": labels = ("一句话观点", "One clear statement", "用一句有力量的话总结", "Make the point in one strong sentence")
            default: labels = ("居中标题", "Centered title", "一句话说明", "One line description")
            }
            return [
                f("title", "标题", "Title", .line, labels.0, labels.1),
                f("subtitle", "说明", "Description", .paragraph, labels.2, labels.3),
            ]
        case "end":
            return [
                f("title", "结束语", "Closing title", .line, "谢谢", "Thank you"),
                f("subtitle", "补充信息", "Additional line", .paragraph, "联系方式 / 提问时间", "Contact / Q&A"),
            ]
        case "fact":
            return [
                f("title", "大数字", "Big number", .line, "42%", "42%"),
                f("subtitle", "一句解释", "One-line explanation", .paragraph, "一句解释这个数字的话。", "One line explaining the number."),
            ]
        case "two-cols", "two-cols-header":
            return [
                f("title", "页面标题", "Slide title", .line, "页面标题", "Slide Title"),
                f("leftTitle", "左栏标题", "Left column title", .line, "左栏", "Left"),
                f("leftBullets", "左栏要点", "Left bullet points", .bullets, "要点一", "Point one"),
                f("rightTitle", "右栏标题", "Right column title", .line, "右栏", "Right"),
                f("rightBullets", "右栏要点", "Right bullet points", .bullets, "要点一", "Point one"),
            ]
        case "image-right", "image-left":
            return [
                f("title", "页面标题", "Slide title", .line, "页面标题", "Slide Title"),
                f("bullets", "要点", "Bullet points", .bullets, "要点一", "Point one"),
                f("imagePath", "图片路径", "Image path", .image, "assets/image.png", "assets/image.png"),
                f("imageCaption", "图片说明", "Image caption", .line, "图片说明", "Image caption"),
            ]
        case "quote":
            return [
                f("quote", "引用内容", "Quote", .paragraph, "一句值得记住的话", "A line worth remembering"),
                f("source", "出处", "Source", .line, "—— 出处", "— Source"),
            ]
        case "full":
            return [
                f("imagePath", "图片路径", "Image path", .image, "assets/full-bleed.jpg", "assets/full-bleed.jpg"),
                f("imageCaption", "图片说明", "Image caption", .line, "全屏图片", "Full-bleed image"),
            ]
        case "iframe":
            return [
                f("iframe", "网页地址（URL）", "Page URL", .url, "https://example.com", "https://example.com"),
            ]
        case "iframe-left", "iframe-right":
            return [
                f("title", "页面标题", "Slide title", .line, "页面标题", "Slide Title"),
                f("bullets", "要点", "Bullet points", .bullets, "要点一", "Point one"),
                f("iframe", "网页地址（URL）", "Page URL", .url, "https://example.com", "https://example.com"),
            ]
        default:
            return []
        }
    }

    static func newDocument(recipeID: String) -> ComposerDocument {
        let flds = fields(for: recipeID)
        var vals: [String: ComposerValue] = [:]
        for f in flds { vals[f.id] = f.kind == .bullets ? .bullets([]) : .text("") }
        return ComposerDocument(recipeID: recipeID, prefix: "", fields: flds, values: vals, extra: "")
    }

    // MARK: - Parsing

    private struct Chunk {
        var title = ""
        var paragraphs: [String] = []
        var bullets: [String] = []
        var images: [(String, String)] = []   // (alt, path)
        var quoteLines: [String] = []
        var iframeSrc = ""
        var leftovers: [String] = []
    }

    private static func trim(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespaces)
    }

    private static func parseImageLine(_ t: String) -> (String, String)? {
        guard t.hasPrefix("!["), let close = t.range(of: "]("), t.hasSuffix(")") else { return nil }
        let alt = String(t[t.index(t.startIndex, offsetBy: 2)..<close.lowerBound])
        let path = String(t[close.upperBound..<t.index(before: t.endIndex)])
        return (alt, path)
    }

    private static func extractAttr(_ name: String, from text: String) -> String? {
        guard let r = text.range(of: name + "=") else { return nil }
        let after = text[r.upperBound...]
        guard let q = after.first, q == "\"" || q == "'" else { return nil }
        let rest = after.dropFirst()
        guard let end = rest.firstIndex(of: q) else { return nil }
        return String(rest[..<end])
    }

    private static func parseChunk(_ body: String, takeTitle: Bool) -> Chunk {
        var c = Chunk()
        let lines = body.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        if takeTitle {
            while i < lines.count && trim(lines[i]).isEmpty { i += 1 }
            if i < lines.count, trim(lines[i]).hasPrefix("#") {
                let t = trim(lines[i])
                c.title = String(t.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
                i += 1
            }
        }
        while i < lines.count {
            let raw = lines[i]
            let t = trim(raw)
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = t.hasPrefix("```") ? "```" : "~~~"
                var block = [raw]
                i += 1
                while i < lines.count {
                    block.append(lines[i])
                    let done = trim(lines[i]).hasPrefix(marker)
                    i += 1
                    if done { break }
                }
                c.leftovers.append(block.joined(separator: "\n"))
                continue
            }
            if let img = parseImageLine(t) {
                c.images.append(img)
                i += 1
                continue
            }
            if t.hasPrefix("- ") || t.hasPrefix("* ") || t.hasPrefix("+ ") {
                while i < lines.count {
                    let tt = trim(lines[i])
                    guard tt.hasPrefix("- ") || tt.hasPrefix("* ") || tt.hasPrefix("+ ") else { break }
                    c.bullets.append(String(tt.dropFirst(2)).trimmingCharacters(in: .whitespaces))
                    i += 1
                }
                continue
            }
            if t.hasPrefix(">") {
                while i < lines.count {
                    let tt = trim(lines[i])
                    guard tt.hasPrefix(">") else { break }
                    var s = tt.dropFirst()
                    if s.hasPrefix(" ") { s = s.dropFirst() }
                    c.quoteLines.append(String(s))
                    i += 1
                }
                continue
            }
            if t.contains("<iframe") {
                if let src = extractAttr("src", from: t) { c.iframeSrc = src }
                c.leftovers.append(raw)
                i += 1
                continue
            }
            if t.hasPrefix(":::") {
                c.leftovers.append(raw)
                i += 1
                continue
            }
            var para: [String] = []
            while i < lines.count {
                let tt = trim(lines[i])
                if tt.isEmpty { break }
                if tt.hasPrefix("- ") || tt.hasPrefix("* ") || tt.hasPrefix("+ ") || tt.hasPrefix(">")
                    || parseImageLine(tt) != nil || tt.hasPrefix("```") || tt.hasPrefix("~~~")
                    || tt.contains("<iframe") || tt.hasPrefix(":::") { break }
                para.append(lines[i])
                i += 1
            }
            if !para.isEmpty { c.paragraphs.append(para.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)) }
            if i < lines.count && trim(lines[i]).isEmpty { i += 1 }
        }
        return c
    }

    private static func joinExtra(paragraphs: [String], leftovers: [String], images: [(String, String)] = []) -> String {
        var parts = leftovers
        parts.append(contentsOf: paragraphs)
        for (alt, path) in images { parts.append("![\(alt)](\(path))") }
        return parts.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n\n")
    }

    private static func splitTitle(_ body: String) -> (title: String, rest: String) {
        let lines = body.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        while i < lines.count && trim(lines[i]).isEmpty { i += 1 }
        guard i < lines.count, trim(lines[i]).hasPrefix("#") else { return ("", body) }
        let title = String(trim(lines[i]).drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
        let rest = Array(lines[(i + 1)...]).joined(separator: "\n")
        return (title, rest)
    }

    private static func parseColumnBlocks(_ rest: String) -> (cols: [[String]], outside: String)? {
        let lines = rest.components(separatedBy: "\n")
        var cols: [[String]] = []
        var outside: [String] = []
        var i = 0
        func isOpen(_ t: String) -> Bool {
            guard t.hasPrefix(":::") else { return false }
            let r = t.dropFirst(3).trimmingCharacters(in: .whitespaces).lowercased()
            return r == "col" || r == "column"
        }
        while i < lines.count {
            let t = trim(lines[i])
            if isOpen(t) {
                var j = i + 1
                var content: [String] = []
                var closed = false
                var inFence = false
                var fence = ""
                while j < lines.count {
                    let raw = lines[j]
                    let tt = trim(raw)
                    if inFence {
                        content.append(raw)
                        if tt.hasPrefix(fence) { inFence = false }
                        j += 1
                        continue
                    }
                    if tt.hasPrefix("```") || tt.hasPrefix("~~~") {
                        inFence = true; fence = tt.hasPrefix("```") ? "```" : "~~~"
                        content.append(raw); j += 1; continue
                    }
                    if tt == ":::" { closed = true; j += 1; break }
                    content.append(raw); j += 1
                }
                if closed {
                    cols.append(content)
                    i = j
                    continue
                }
            }
            outside.append(lines[i])
            i += 1
        }
        return cols.isEmpty ? nil : (cols, outside.joined(separator: "\n"))
    }

    private static func parseColumn(_ lines: [String]) -> (title: String, bullets: [String], extra: String) {
        var ls = lines
        var title = ""
        var k = 0
        while k < ls.count && trim(ls[k]).isEmpty { k += 1 }
        if k < ls.count {
            let t = trim(ls[k])
            if t.hasPrefix("**"), t.hasSuffix("**"), t.count > 4 {
                title = String(t.dropFirst(2).dropLast(2))
                ls.removeSubrange(0...k)
            } else if t.hasPrefix("#") {
                title = String(t.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
                ls.removeSubrange(0...k)
            }
        }
        let c = parseChunk(ls.joined(separator: "\n"), takeTitle: false)
        return (title, c.bullets, joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers, images: c.images))
    }

    static func parse(source: String, recipeID: String) -> ComposerDocument {
        let info = SlideLayoutRecipes.analyzeSlideSource(source)
        let flds = fields(for: recipeID)
        var vals: [String: ComposerValue] = [:]
        for f in flds { vals[f.id] = f.kind == .bullets ? .bullets([]) : .text("") }
        var extra = ""

        func put(_ id: String, _ s: String) { vals[id] = .text(s) }
        func putBullets(_ id: String, _ a: [String]) { vals[id] = .bullets(a) }

        if recipeID == "two-cols" || recipeID == "two-cols-header" {
            let (title, rest) = splitTitle(info.body)
            put("title", title)
            if let cols = parseColumnBlocks(rest) {
                let parsed = cols.cols.map(parseColumn)
                if parsed.indices.contains(0) {
                    put("leftTitle", parsed[0].title)
                    putBullets("leftBullets", parsed[0].bullets)
                    if !parsed[0].extra.isEmpty { extra += parsed[0].extra }
                }
                if parsed.indices.contains(1) {
                    put("rightTitle", parsed[1].title)
                    putBullets("rightBullets", parsed[1].bullets)
                    if !parsed[1].extra.isEmpty { extra += extra.isEmpty ? parsed[1].extra : "\n\n" + parsed[1].extra }
                }
                if parsed.count > 2 {
                    for p in parsed.dropFirst(2) {
                        let piece = [p.title.isEmpty ? "" : "**\(p.title)**", p.bullets.map { "- \($0)" }.joined(separator: "\n"), p.extra]
                            .filter { !$0.isEmpty }.joined(separator: "\n\n")
                        if !piece.isEmpty { extra += extra.isEmpty ? piece : "\n\n" + piece }
                    }
                }
                let outChunk = parseChunk(cols.outside, takeTitle: false)
                let outExtra = joinExtra(paragraphs: outChunk.paragraphs, leftovers: outChunk.leftovers, images: outChunk.images)
                if !outExtra.isEmpty { extra += extra.isEmpty ? outExtra : "\n\n" + outExtra }
            } else {
                let c = parseChunk(rest, takeTitle: false)
                extra = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers, images: c.images)
            }
            return ComposerDocument(recipeID: recipeID, prefix: info.prefix, fields: flds, values: vals, extra: extra)
        }

        let c = parseChunk(info.body, takeTitle: true)
        switch recipeID {
        case "default", "big-points":
            put("title", c.title)
            putBullets("bullets", c.bullets)
            extra = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers, images: c.images)
        case "cover", "section", "center", "intro", "statement", "end", "fact":
            put("title", c.title)
            put("subtitle", c.paragraphs.first ?? "")
            extra = joinExtra(paragraphs: Array(c.paragraphs.dropFirst()), leftovers: c.leftovers + c.quoteLines, images: c.images)
            if !c.bullets.isEmpty {
                let b = c.bullets.map { "- \($0)" }.joined(separator: "\n")
                extra = extra.isEmpty ? b : extra + "\n\n" + b
            }
        case "image-right", "image-left":
            put("title", c.title)
            putBullets("bullets", c.bullets)
            if let img = c.images.first {
                put("imageCaption", img.0)
                put("imagePath", img.1)
            }
            extra = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers, images: Array(c.images.dropFirst()))
        case "quote":
            var ql = c.quoteLines
            var source = ""
            if let idx = ql.firstIndex(where: { $0.hasPrefix("——") || $0.hasPrefix("—") }) {
                source = ql[idx].trimmingCharacters(in: CharacterSet(charactersIn: " —"))
                ql.removeSubrange(idx...)
            }
            put("quote", ql.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.joined(separator: "\n"))
            put("source", source)
            var qExtra: [String] = []
            if !c.title.isEmpty { qExtra.append("# " + c.title) }
            if !c.bullets.isEmpty { qExtra.append(c.bullets.map { "- " + $0 }.joined(separator: "\n")) }
            let qBase = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers, images: c.images)
            if !qBase.isEmpty { qExtra.append(qBase) }
            extra = qExtra.joined(separator: "\n\n")
        case "full":
            if let img = c.images.first {
                put("imageCaption", img.0)
                put("imagePath", img.1)
            }
            var fExtra: [String] = []
            if !c.title.isEmpty { fExtra.append("# " + c.title) }
            if !c.bullets.isEmpty { fExtra.append(c.bullets.map { "- " + $0 }.joined(separator: "\n")) }
            let fBase = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers, images: Array(c.images.dropFirst()))
            if !fBase.isEmpty { fExtra.append(fBase) }
            extra = fExtra.joined(separator: "\n\n")
        case "iframe":
            put("iframe", c.iframeSrc)
            var iExtra: [String] = []
            if !c.title.isEmpty { iExtra.append("# " + c.title) }
            if !c.bullets.isEmpty { iExtra.append(c.bullets.map { "- " + $0 }.joined(separator: "\n")) }
            let iBase = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers.filter { !$0.contains("<iframe") }, images: c.images)
            if !iBase.isEmpty { iExtra.append(iBase) }
            extra = iExtra.joined(separator: "\n\n")
        case "iframe-left", "iframe-right":
            put("title", c.title)
            putBullets("bullets", c.bullets)
            put("iframe", c.iframeSrc)
            extra = joinExtra(paragraphs: c.paragraphs, leftovers: c.leftovers.filter { !$0.contains("<iframe") }, images: c.images)
        default:
            extra = info.body
        }
        return ComposerDocument(recipeID: recipeID, prefix: info.prefix, fields: flds, values: vals, extra: extra)
    }

    // MARK: - Migration when applying a new layout

    /// Re-shape an existing page into a new layout without dropping its text.
    /// Mappable content becomes form fields; anything unmapped is kept in
    /// `extra` so the user can review it in the Arrange panel.
    static func migrate(source: String, from oldRecipe: String, to newRecipe: String,
                        newPrefix: String? = nil) -> ComposerDocument {
        let old = parse(source: source, recipeID: oldRecipe)
        var new = newDocument(recipeID: newRecipe)
        new.prefix = newPrefix ?? old.prefix
        var consumed = Set<String>()

        let oldTitle = old.text("title")
        let oldSubtitle = old.text("subtitle")
        let oldBullets = old.bullets("bullets")
        let oldLeftTitle = old.text("leftTitle")
        let oldLeftBullets = old.bullets("leftBullets")
        let oldRightTitle = old.text("rightTitle")
        let oldRightBullets = old.bullets("rightBullets")
        let oldQuote = old.text("quote")
        let oldSource = old.text("source")
        var oldImagePath = old.text("imagePath")
        var oldImageCaption = old.text("imageCaption")
        var oldIframe = old.text("iframe")
        var oldExtra = old.extra

        func pullImage(from text: String) -> (String, String, String)? {
            var lines = text.components(separatedBy: "\n")
            for (i, line) in lines.enumerated() {
                if let img = parseImageLine(trim(line)) {
                    lines.remove(at: i)
                    return (img.0, img.1, lines.joined(separator: "\n"))
                }
            }
            return nil
        }
        func pullIframe(from text: String) -> (String, String)? {
            var lines = text.components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where line.contains("<iframe") {
                if let src = extractAttr("src", from: line) {
                    lines.remove(at: i)
                    return (src, lines.joined(separator: "\n"))
                }
            }
            return nil
        }
        if oldImagePath.isEmpty, let p = pullImage(from: oldExtra) {
            oldImageCaption = p.0
            oldImagePath = p.1
            oldExtra = p.2
        }
        if oldIframe.isEmpty, let p = pullIframe(from: oldExtra) {
            oldIframe = p.0
            oldExtra = p.1
        }

        let newIDs = Set(new.fields.map { $0.id })
        var allBullets = oldBullets
        if allBullets.isEmpty { allBullets = oldLeftBullets + oldRightBullets }

        if newIDs.contains("title") {
            if !oldTitle.isEmpty { new.values["title"] = .text(oldTitle); consumed.insert("title") }
        }
        let targetHasBullets = newIDs.contains("bullets")
        if newIDs.contains("subtitle") {
            if !oldSubtitle.isEmpty {
                new.values["subtitle"] = .text(oldSubtitle); consumed.insert("subtitle")
            } else if !targetHasBullets && !allBullets.isEmpty {
                new.values["subtitle"] = .text(allBullets.joined(separator: " · "))
                if !oldBullets.isEmpty { consumed.insert("bullets") } else {
                    consumed.insert("leftBullets"); consumed.insert("rightBullets")
                }
            } else if !oldQuote.isEmpty {
                new.values["subtitle"] = .text(oldQuote); consumed.insert("quote")
            }
        }
        if newIDs.contains("bullets") {
            var items = allBullets
            if items.isEmpty && !oldSubtitle.isEmpty {
                items = [oldSubtitle]; consumed.insert("subtitle")
            }
            if items.isEmpty && !oldQuote.isEmpty {
                items = oldQuote.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                consumed.insert("quote")
                if !oldSource.isEmpty { consumed.insert("source") }
            }
            if !items.isEmpty {
                new.values["bullets"] = .bullets(items)
                if !oldBullets.isEmpty { consumed.insert("bullets") } else if !oldLeftBullets.isEmpty || !oldRightBullets.isEmpty {
                    consumed.insert("leftBullets"); consumed.insert("rightBullets")
                }
            }
        }
        if newIDs.contains("leftBullets") {
            var left = oldLeftBullets, right = oldRightBullets
            if oldLeftBullets.isEmpty && oldRightBullets.isEmpty && !oldBullets.isEmpty {
                let mid = (oldBullets.count + 1) / 2
                left = Array(oldBullets.prefix(mid))
                right = Array(oldBullets.dropFirst(mid))
                consumed.insert("bullets")
            } else if !oldLeftBullets.isEmpty || !oldRightBullets.isEmpty {
                consumed.insert("leftBullets"); consumed.insert("rightBullets")
            }
            new.values["leftBullets"] = .bullets(left)
            new.values["rightBullets"] = .bullets(right)
        }
        if newIDs.contains("leftTitle"), !oldLeftTitle.isEmpty {
            new.values["leftTitle"] = .text(oldLeftTitle); consumed.insert("leftTitle")
        }
        if newIDs.contains("rightTitle"), !oldRightTitle.isEmpty {
            new.values["rightTitle"] = .text(oldRightTitle); consumed.insert("rightTitle")
        }
        if newIDs.contains("imagePath"), !oldImagePath.isEmpty {
            new.values["imagePath"] = .text(oldImagePath); consumed.insert("imagePath")
            if !oldImageCaption.isEmpty && newIDs.contains("imageCaption") {
                new.values["imageCaption"] = .text(oldImageCaption); consumed.insert("imageCaption")
            }
        }
        if newIDs.contains("iframe"), !oldIframe.isEmpty {
            new.values["iframe"] = .text(oldIframe); consumed.insert("iframe")
        }
        if newIDs.contains("quote") {
            if !oldQuote.isEmpty {
                new.values["quote"] = .text(oldQuote); consumed.insert("quote")
                if !oldSource.isEmpty && newIDs.contains("source") {
                    new.values["source"] = .text(oldSource); consumed.insert("source")
                }
            } else if !oldSubtitle.isEmpty {
                new.values["quote"] = .text(oldSubtitle); consumed.insert("subtitle")
            } else if !oldTitle.isEmpty {
                new.values["quote"] = .text(oldTitle); consumed.insert("title")
            } else if !allBullets.isEmpty {
                new.values["quote"] = .text(allBullets.joined(separator: "\n"))
                if !oldBullets.isEmpty { consumed.insert("bullets") } else {
                    consumed.insert("leftBullets"); consumed.insert("rightBullets")
                }
            }
        }
        if newIDs.contains("source"), !oldSource.isEmpty {
            new.values["source"] = .text(oldSource); consumed.insert("source")
        }

        var leftovers: [String] = []
        if !oldExtra.isEmpty { leftovers.append(oldExtra) }
        if !oldTitle.isEmpty && !consumed.contains("title") { leftovers.append("# " + oldTitle) }
        if !oldSubtitle.isEmpty && !consumed.contains("subtitle") { leftovers.append(oldSubtitle) }
        if !oldLeftTitle.isEmpty && !consumed.contains("leftTitle") { leftovers.append("**" + oldLeftTitle + "**") }
        if !oldLeftBullets.isEmpty && !consumed.contains("leftBullets") {
            leftovers.append(oldLeftBullets.map { "- " + $0 }.joined(separator: "\n"))
        }
        if !oldRightTitle.isEmpty && !consumed.contains("rightTitle") { leftovers.append("**" + oldRightTitle + "**") }
        if !oldRightBullets.isEmpty && !consumed.contains("rightBullets") {
            leftovers.append(oldRightBullets.map { "- " + $0 }.joined(separator: "\n"))
        }
        if !oldBullets.isEmpty && !consumed.contains("bullets") {
            leftovers.append(oldBullets.map { "- " + $0 }.joined(separator: "\n"))
        }
        if !oldQuote.isEmpty && !consumed.contains("quote") {
            leftovers.append(oldQuote.components(separatedBy: "\n").map { "> " + $0 }.joined(separator: "\n"))
        }
        if !oldSource.isEmpty && !consumed.contains("source") { leftovers.append("> —— " + oldSource) }
        if !oldImagePath.isEmpty && !consumed.contains("imagePath") {
            let alt = oldImageCaption.isEmpty ? L10n.t("图片", "Image") : oldImageCaption
            leftovers.append("![\(alt)](\(oldImagePath))")
        }
        if !oldIframe.isEmpty && !consumed.contains("iframe") {
            leftovers.append("<iframe src=\"\(oldIframe)\" title=\"Embedded page\"></iframe>")
        }
        new.extra = leftovers.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .joined(separator: "\n\n")
        return new
    }

    // MARK: - Serialization

    static func serialize(_ doc: ComposerDocument) -> String {
        func val(_ id: String) -> String { doc.values[id]?.text.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" }
        func bullets(_ id: String) -> [String] {
            (doc.values[id]?.bulletItems ?? []).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        }
        func bulletBlock(_ items: [String]) -> String {
            items.map { "- \($0)" }.joined(separator: "\n")
        }
        func imageBlock(_ path: String, _ caption: String) -> String {
            guard !path.isEmpty else { return "" }
            let alt = caption.isEmpty ? L10n.t("图片", "Image") : caption
            return "![\(alt)](\(path))"
        }
        func columnsBlock(_ leftTitle: String, _ left: [String], _ rightTitle: String, _ right: [String]) -> String {
            func col(_ title: String, _ items: [String]) -> String {
                var lines: [String] = ["::: col"]
                if !title.isEmpty { lines.append("**\(title)**"); lines.append("") }
                let b = bulletBlock(items)
                if !b.isEmpty { lines.append(b) }
                lines.append(":::")
                return lines.joined(separator: "\n")
            }
            return col(leftTitle, left) + "\n\n" + col(rightTitle, right)
        }

        var out: [String] = []
        switch doc.recipeID {
        case "default", "big-points":
            if !val("title").isEmpty { out.append("## " + val("title")) }
            let b = bulletBlock(bullets("bullets")); if !b.isEmpty { out.append(b) }
        case "cover", "section", "center", "intro", "end":
            if !val("title").isEmpty { out.append("# " + val("title")) }
            if !val("subtitle").isEmpty { out.append(val("subtitle")) }
        case "statement":
            if !val("title").isEmpty { out.append("## " + val("title")) }
            if !val("subtitle").isEmpty { out.append(val("subtitle")) }
        case "fact":
            if !val("title").isEmpty { out.append("## " + val("title")) }
            if !val("subtitle").isEmpty { out.append(val("subtitle")) }
        case "two-cols", "two-cols-header":
            if !val("title").isEmpty { out.append("## " + val("title")) }
            out.append(columnsBlock(val("leftTitle"), bullets("leftBullets"), val("rightTitle"), bullets("rightBullets")))
        case "image-right", "image-left":
            if !val("title").isEmpty { out.append("## " + val("title")) }
            let b = bulletBlock(bullets("bullets")); if !b.isEmpty { out.append(b) }
            let img = imageBlock(val("imagePath"), val("imageCaption")); if !img.isEmpty { out.append(img) }
        case "quote":
            let q = val("quote")
            if !q.isEmpty {
                let qLines = q.components(separatedBy: "\n").map { "> " + $0 }.joined(separator: "\n")
                if !val("source").isEmpty {
                    out.append(qLines + "\n>\n> " + val("source"))
                } else {
                    out.append(qLines)
                }
            }
        case "full":
            let img = imageBlock(val("imagePath"), val("imageCaption")); if !img.isEmpty { out.append(img) }
        case "iframe":
            let src = val("iframe")
            if !src.isEmpty { out.append("<iframe src=\"\(src)\" title=\"Embedded page\"></iframe>") }
        case "iframe-left", "iframe-right":
            let src = val("iframe")
            let iframe = src.isEmpty ? "" : "<iframe src=\"\(src)\" title=\"Embedded page\"></iframe>"
            if doc.recipeID == "iframe-left" {
                if !iframe.isEmpty { out.append(iframe) }
                if !val("title").isEmpty { out.append("## " + val("title")) }
                let b = bulletBlock(bullets("bullets")); if !b.isEmpty { out.append(b) }
            } else {
                if !val("title").isEmpty { out.append("## " + val("title")) }
                let b = bulletBlock(bullets("bullets")); if !b.isEmpty { out.append(b) }
                if !iframe.isEmpty { out.append(iframe) }
            }
        default:
            break
        }
        let body = out.filter { !$0.isEmpty }.joined(separator: "\n\n")
        var full = body
        let extra = doc.extra.trimmingCharacters(in: .whitespacesAndNewlines)
        if !extra.isEmpty { full = full.isEmpty ? extra : full + "\n\n" + extra }
        if doc.prefix.isEmpty { return full }
        if full.isEmpty { return doc.prefix }
        return doc.prefix + "\n\n" + full
    }
}
