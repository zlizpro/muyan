import Foundation

/// Pure text-editing helpers for the markdown editor (unit-testable).
enum MarkdownEditing {

    // MARK: - wrapping

    struct WrapResult: Equatable {
        let text: String
        let selection: NSRange   // selection to restore after the edit
    }

    /// Wrap `range` with prefix/suffix. Empty selection inserts the pair and
    /// puts the caret between them.
    static func wrap(_ text: String, range: NSRange, prefix: String, suffix: String) -> WrapResult {
        let ns = text as NSString
        let selected = ns.substring(with: range)
        let replacement = prefix + selected + suffix
        let newText = ns.replacingCharacters(in: range, with: replacement)
        let caretLocation: Int
        if selected.isEmpty {
            caretLocation = range.location + (prefix as NSString).length
        } else {
            caretLocation = range.location + (prefix as NSString).length + (selected as NSString).length
        }
        return WrapResult(text: newText,
                          selection: NSRange(location: caretLocation, length: 0))
    }

    /// ⌘B — toggle-ish wrap (wraps selected text in `**`).
    static func bold(_ text: String, range: NSRange) -> WrapResult {
        wrap(text, range: range, prefix: "**", suffix: "**")
    }

    /// ⌘I — italic wrap.
    static func italic(_ text: String, range: NSRange) -> WrapResult {
        wrap(text, range: range, prefix: "*", suffix: "*")
    }

    /// ⌘/ — inline code.
    static func code(_ text: String, range: NSRange) -> WrapResult {
        wrap(text, range: range, prefix: "`", suffix: "`")
    }

    /// ⌘K — markdown link: `[selected](url)`; empty selection → `[](url)`.
    static func link(_ text: String, range: NSRange, url: String = "") -> WrapResult {
        let ns = text as NSString
        let selected = ns.substring(with: range)
        let replacement = "[\(selected)](\(url))"
        let newText = ns.replacingCharacters(in: range, with: replacement)
        // Put the caret inside the URL parens when the url is empty.
        let caret: Int
        if url.isEmpty {
            caret = range.location + 1 + (selected as NSString).length + 2
        } else {
            caret = range.location + (replacement as NSString).length
        }
        return WrapResult(text: newText, selection: NSRange(location: caret, length: 0))
    }

    // MARK: - list continuation

    private static let listPrefix = try! NSRegularExpression(
        pattern: "^(\\s*)((?:(?:[-*+])|(?:\\d+\\.))\\s+)(.*)$")

    /// What to insert after a newline on a list line.
    /// Returns nil when the line is not a list item.
    /// Returns "" when the item is empty (caller should clear the marker).
    /// Otherwise returns "\n<indent><marker>[next number] ".
    static func listContinuation(forLine line: String) -> String? {
        let ns = line as NSString
        guard let m = listPrefix.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        let indent = ns.substring(with: m.range(at: 1))
        let marker = ns.substring(with: m.range(at: 2))
        let content = ns.substring(with: m.range(at: 3))
        if content.trimmingCharacters(in: .whitespaces).isEmpty {
            return ""
        }
        var nextMarker = marker
        if let n = Int(marker.trimmingCharacters(in: .whitespaces).dropLast()) {
            nextMarker = "\(n + 1). "
        }
        return "\n" + indent + nextMarker
    }

    // MARK: - insertion templates

    static func table(rows: Int = 2, columns: Int = 3) -> String {
        let head = "| " + (1...columns).map { "列 \($0)" }.joined(separator: " | ") + " |"
        let sep = "|" + String(repeating: "---|", count: columns)
        let body = (1...max(1, rows)).map { _ in
            "| " + String(repeating: "  |", count: columns)
        }.joined(separator: "\n")
        return "\n" + head + "\n" + sep + "\n" + body + "\n"
    }

    static func mathBlock() -> String { "\n$$\n\n$$\n" }

    static func codeBlock(language: String) -> String {
        let lang = language.trimmingCharacters(in: .whitespaces)
        return "\n```" + lang + "\n\n```\n"
    }

    static func slideBreak() -> String { "\n---\n\n" }
    static func verticalSlideBreak() -> String { "\n--\n\n" }

    static func speakerNote() -> String { "\n<!-- 备注： -->\n" }

    static func imageMarkdown(path: String, alt: String = "") -> String {
        "![\(alt)](\(path))"
    }

    /// UTF-16 offset where 1-based `line` starts (clamped to text length).
    static func utf16Offset(ofLine line: Int, in text: String) -> Int {
        let ns = text as NSString
        var current = 1
        var i = 0
        while i < ns.length && current < line {
            if ns.character(at: i) == 10 { current += 1 }
            i += 1
        }
        return min(i, ns.length)
    }

    /// 1-based line number containing the UTF-16 offset.
    static func lineNumber(at offset: Int, in text: String) -> Int {
        let ns = text as NSString
        let loc = min(max(0, offset), ns.length)
        var line = 1
        var i = 0
        while i < loc {
            if ns.character(at: i) == 10 { line += 1 }
            i += 1
        }
        return line
    }

    /// Save-time tidy-up: strip trailing whitespace, collapse 3+ blank lines
    /// to one, and end with exactly one newline. Frontmatter is untouched
    /// apart from the same whitespace rules.
    static func cleanup(_ text: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var lines = normalized.components(separatedBy: "\n")
        lines = lines.map { line in
            var out = line
            while let last = out.last, last == " " || last == "\t" { out.removeLast() }
            return out
        }
        var collapsed: [String] = []
        var blankRun = 0
        for line in lines {
            if line.isEmpty {
                blankRun += 1
                if blankRun > 1 { continue }
            } else {
                blankRun = 0
            }
            collapsed.append(line)
        }
        var out = collapsed.joined(separator: "\n")
        while out.hasSuffix("\n\n") { out.removeLast() }
        if !out.hasSuffix("\n") { out += "\n" }
        return out
    }

    /// Frontmatter completion candidates for the caret position. Returns nil
    /// when the caret is outside the YAML block (no completion UI then).
    static func frontmatterCompletions(
        in text: String, caretOffset: Int,
        themeIDs: [String], transitionIDs: [String]
    ) -> [String]? {
        let ns = text as NSString
        guard ns.length > 0 else { return nil }
        let loc = min(max(0, caretOffset), ns.length)
        // Frontmatter must start at the very beginning.
        guard ns.hasPrefix("---") else { return nil }
        let bodyStart = ns.range(of: "\n---", options: [], range: NSRange(location: 3, length: ns.length - 3))
        guard bodyStart.location != NSNotFound, loc <= bodyStart.location else { return nil }

        let lineRange = ns.lineRange(for: NSRange(location: loc, length: 0))
        let prefixLength = loc - lineRange.location
        let lineUpToCaret = ns.substring(with: NSRange(location: lineRange.location, length: max(0, prefixLength)))
        let line = lineUpToCaret.trimmingCharacters(in: .whitespaces)
        let indent = lineUpToCaret.prefix { $0 == " " || $0 == "\t" }.count

        // Inside a nested `muyan:` deck block? Walk previous frontmatter lines.
        var inMuyanDeck = false
        if lineRange.location > 0 {
            let before = ns.substring(with: NSRange(location: 0, length: lineRange.location))
            for prev in before.components(separatedBy: "\n").reversed() {
                let pt = prev.trimmingCharacters(in: .whitespaces)
                if pt.isEmpty { continue }
                let pIndent = prev.prefix { $0 == " " || $0 == "\t" }.count
                if pIndent == 0 {
                    inMuyanDeck = (pt == "muyan:")
                    break
                }
            }
        }
        if inMuyanDeck {
            if let colon = line.firstIndex(of: ":") {
                let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
                let valuePrefix = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces).lowercased()
                var pool: [String] = []
                if key == "size" {
                    pool = ["16:9", "4:3", "9:16", "1280x720"]
                } else if key == "theme" {
                    var ids = themeIDs
                    for extra in ["default", "gaia", "uncover"] where !ids.contains(extra) { ids.append(extra) }
                    pool = ids
                } else if key == "slidenumber" {
                    pool = ["c", "c/t", "true", "false"]
                } else if key == "autoanimate" {
                    pool = ["true", "false"]
                } else if let allowed = DirectiveRegistry.allowedValues(key, scope: .deck) {
                    pool = allowed
                } else if let d = DirectiveRegistry.def(key, scope: .deck), d.valueKind == .bool {
                    pool = ["true", "false"]
                }
                let filtered = pool.filter { $0.lowercased().hasPrefix(valuePrefix) }
                return filtered.isEmpty ? nil : filtered
            } else {
                let prefix = line.lowercased()
                let keys = DirectiveRegistry.defs(for: .deck)
                    .map { $0.id }
                    .map { "  \($0): " }
                    .filter { $0.trimmingCharacters(in: .whitespaces).lowercased().hasPrefix(prefix) }
                return keys.isEmpty ? nil : keys
            }
        }
        _ = indent

        if let colon = line.firstIndex(of: ":") {
            let key = String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let valuePrefix = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces).lowercased()
            let pool: [String]
            switch key {
            case "theme":
                var ids = themeIDs
                for extra in ["default", "gaia", "uncover"] where !ids.contains(extra) { ids.append(extra) }
                pool = ids
            case "transition": pool = transitionIDs + ["none"]
            case "slidenumber": pool = ["c", "c/t", "h/v", "h/v c/t"]
            case "paginate": pool = ["true", "false"]
            case "marp": pool = ["true"]
            case "math": pool = ["katex", "mathjax"]
            case "headingdivider": pool = ["1", "2", "3", "4", "5", "6"]
            case "autoscaling": pool = ["true", "false"]
            case "navigationmode": pool = ["default", "linear", "grid"]
            case "transitionspeed": pool = ["default", "fast", "slow"]
            case "showslidenumber": pool = ["all", "speaker", "print"]
            case "mousewheel", "loop", "progress", "rtl", "shuffle", "autoplaymedia", "preloadiframes", "autoanimateunmatched":
                pool = ["true", "false"]
            case "autoanimateduration": pool = ["0.5", "0.8", "1", "1.5"]
            case "autoanimateeasing": pool = ["ease", "linear", "ease-out", "ease-in-out", "cubic-bezier(0.2, 0.8, 0.2, 1)"]
            case "codetheme": pool = ["monokai", "zenburn"]
            case "arrowmode": pool = ["standard", "split"]
            case "width", "height": pool = []
            case "size": pool = ["16:9", "4:3", "9:16", "1280x720"]
            default: pool = []
            }
            let filtered = pool.filter { $0.lowercased().hasPrefix(valuePrefix) }
            return filtered.isEmpty ? nil : filtered
        } else {
            let keys = ["theme: ", "transition: ", "slideNumber: ", "paginate: ",
                        "marp: ", "header: ", "footer: ", "headingDivider: ",
                        "math: ", "style: ", "autoScaling: ",
                        "navigationMode: ", "transitionSpeed: ", "mouseWheel: ",
                        "loop: ", "progress: ", "showSlideNumber: ",
                        "autoPlayMedia: ", "preloadIframes: ",
                        "autoAnimateDuration: ", "autoAnimateEasing: ", "autoAnimateUnmatched: ",
                        "codeTheme: ", "width: ", "height: ", "arrowMode: ", "muyan: "]
            let filtered = keys.filter { $0.lowercased().hasPrefix(line.lowercased()) }
            return filtered.isEmpty ? nil : filtered
        }
    }

    /// Completions inside a ```muyan fenced block (keys, enum values, nested
    /// background/autoAnimate/layers keys) driven by DirectiveRegistry.
    static func muyanCompletions(in text: String, caretOffset: Int) -> [String]? {
        let ns = text as NSString
        let loc = min(max(0, caretOffset), ns.length)
        var pos = 0
        var inMuyan = false
        var blockLines: [String] = []
        var currentLine = ""
        var currentLineStart = 0
        while pos <= loc && pos < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: pos, length: 0))
            let line = ns.substring(with: lineRange)
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            if !inMuyan {
                if trimmed == "```muyan" { inMuyan = true; blockLines = [] }
            } else if trimmed == "```" {
                inMuyan = false; blockLines = []
            } else {
                if loc >= lineRange.location && loc <= NSMaxRange(lineRange) {
                    let prefixLen = min(loc - lineRange.location, lineRange.length)
                    currentLine = (line as NSString).substring(to: prefixLen)
                    currentLineStart = lineRange.location
                    break
                }
                blockLines.append(line)
            }
            pos = NSMaxRange(lineRange)
        }
        guard inMuyan else { return nil }
        _ = currentLineStart

        // Find indentation / parent mapping for nested scopes.
        let rawLine = currentLine.trimmingCharacters(in: .newlines)
        let indent = rawLine.prefix { $0 == " " || $0 == "\t" }.count
        var scope: DirectiveScope = .slide
        if indent > 0 {
            // Walk back to the nearest less-indented key ending in ":".
            for prev in blockLines.reversed() {
                let p = prev.trimmingCharacters(in: .newlines)
                if p.trimmingCharacters(in: .whitespaces).isEmpty { continue }
                let pi = p.prefix { $0 == " " || $0 == "\t" }.count
                if pi < indent {
                    let pk = p.trimmingCharacters(in: .whitespaces).lowercased()
                    if pk.hasPrefix("background:") { scope = .background }
                    else if pk.hasPrefix("autoanimate:") { scope = .autoAnimate }
                    else if pk.hasPrefix("layers:") { scope = .layers }
                    break
                }
            }
        }
        let content = String(rawLine.dropFirst(indent))
        if let colon = content.firstIndex(of: ":") {
            let key = String(content[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()
            let valuePrefix = String(content[content.index(after: colon)...]).trimmingCharacters(in: .whitespaces).lowercased()
            var pool: [String] = []
            if let allowed = DirectiveRegistry.allowedValues(key, scope: scope) {
                pool = allowed
            } else if let d = DirectiveRegistry.def(key, scope: scope), d.valueKind == .bool {
                pool = ["true", "false"]
            } else if key == "enabled" || key == "unmatched" || key == "restart" {
                pool = ["true", "false"]
            }
            let filtered = pool.filter { $0.lowercased().hasPrefix(valuePrefix) }
            return filtered.isEmpty ? nil : filtered
        } else {
            let prefix = content.lowercased()
            let keys = DirectiveRegistry.defs(for: scope).map { $0.id }
                .filter { $0 != "version" || scope == .slide }
                .map { "\($0): " }
                .filter { $0.lowercased().hasPrefix(prefix) }
            return keys.isEmpty ? nil : keys
        }
    }

    /// Friendly display label for completion candidates, keeping the literal
    /// syntax visible in parentheses for discoverability.
    static func friendlyCompletionTitle(_ candidate: String) -> String {
        let t = candidate.trimmingCharacters(in: .whitespaces)
        let map: [String: (String, String)] = [
            "autoScaling:": ("自动缩放 · autoScaling", "Auto-scaling · autoScaling"),
            "_autoScaling:": ("仅本页自动缩放 · _autoScaling", "This-slide auto-scaling · _autoScaling"),
            "class:": ("样式类（后续页生效）· class", "Style class (carries forward) · class"),
            "_class:": ("仅本页样式类 · _class", "This-slide style class · _class"),
            "backgroundColor:": ("背景色（后续页生效）· backgroundColor", "Background color (carries forward) · backgroundColor"),
            "_backgroundColor:": ("仅本页背景色 · _backgroundColor", "This-slide background color · _backgroundColor"),
            "backgroundImage:": ("背景图（后续页生效）· backgroundImage", "Background image (carries forward) · backgroundImage"),
            "_backgroundImage:": ("仅本页背景图 · _backgroundImage", "This-slide background image · _backgroundImage"),
            "backgroundSize:": ("背景尺寸 · backgroundSize", "Background size · backgroundSize"),
            "_backgroundSize:": ("仅本页背景尺寸 · _backgroundSize", "This-slide background size · _backgroundSize"),
            "backgroundPosition:": ("背景位置 · backgroundPosition", "Background position · backgroundPosition"),
            "backgroundRepeat:": ("背景重复 · backgroundRepeat", "Background repeat · backgroundRepeat"),
            "transition:": ("换页动画（后续页生效）· transition", "Slide transition (carries forward) · transition"),
            "_transition:": ("仅本页换页动画 · _transition", "This-slide transition · _transition"),
            "header:": ("页眉（后续页生效）· header", "Header (carries forward) · header"),
            "_header:": ("仅本页页眉 · _header", "This-slide header · _header"),
            "footer:": ("页脚（后续页生效）· footer", "Footer (carries forward) · footer"),
            "_footer:": ("仅本页页脚 · _footer", "This-slide footer · _footer"),
            "paginate:": ("页码显示 · paginate", "Show page numbers · paginate"),
            "_paginate:": ("仅本页页码 · _paginate", "This-slide page numbers · _paginate"),
            "style:": ("全局 CSS 样式 · style", "Global CSS style · style"),
            "_style:": ("仅本页 CSS · _style", "This-slide CSS · _style"),
            "color:": ("文字颜色（后续页生效）· color", "Text color (carries forward) · color"),
            "_color:": ("仅本页文字颜色 · _color", "This-slide text color · _color"),
            "true": ("开启（true）", "On (true)"),
            "false": ("关闭（false）", "Off (false)"),
            "slide": ("平移 · slide", "Slide · slide"),
            "fade": ("淡入 · fade", "Fade · fade"),
            "zoom": ("缩放 · zoom", "Zoom · zoom"),
            "convex": ("凸面 · convex", "Convex · convex"),
            "concave": ("凹面 · concave", "Concave · concave"),
            "none": ("无动画 · none", "None · none"),
            "c": ("当前页 · c", "Current slide · c"),
            "c/t": ("当前页 / 总页数 · c/t", "Current / total · c/t"),
            "h/v": ("横向 / 纵向索引 · h/v", "Horizontal / vertical index · h/v"),
            "h/v c/t": ("横竖索引 + 页码 · h/v c/t", "Index + page numbers · h/v c/t"),
            "katex": ("KaTeX 公式 · katex", "KaTeX math · katex"),
            "mathjax": ("MathJax 公式 · mathjax", "MathJax math · mathjax"),
            "lead": ("内容居中 · lead", "Centered content · lead"),
            "theme: gaia": ("主题：Gaia 暖米色 · theme: gaia", "Theme: Gaia warm cream · theme: gaia"),
            "theme: default": ("主题：Default 白底蓝标题 · theme: default", "Theme: Default white & blue · theme: default"),
            "theme: uncover": ("主题：Uncover 炭黑 · theme: uncover", "Theme: Uncover charcoal · theme: uncover"),
            "transition: fade": ("换页动画：淡入 · transition: fade", "Transition: Fade · transition: fade"),
            "transition: slide": ("换页动画：平移 · transition: slide", "Transition: Slide · transition: slide"),
            "paginate: true": ("显示页码 · paginate: true", "Show page numbers · paginate: true"),
            "autoScaling: true": ("内容自动缩放 · autoScaling: true", "Auto-fit content · autoScaling: true"),
            "navigationMode:": ("导航模式 · navigationMode", "Navigation mode · navigationMode"),
            "transitionSpeed:": ("换页速度 · transitionSpeed", "Transition speed · transitionSpeed"),
            "mouseWheel:": ("鼠标滚轮翻页 · mouseWheel", "Mouse wheel navigation · mouseWheel"),
            "loop:": ("循环播放 · loop", "Loop presentation · loop"),
            "progress:": ("显示进度条 · progress", "Show progress bar · progress"),
            "showSlideNumber:": ("显示页码范围 · showSlideNumber", "Where to show slide numbers · showSlideNumber"),
            "autoPlayMedia:": ("进入页面自动播放媒体 · autoPlayMedia", "Autoplay media on slide entry · autoPlayMedia"),
            "preloadIframes:": ("预加载 iframe · preloadIframes", "Preload iframes · preloadIframes"),
            "autoAnimateDuration:": ("自动动画时长（秒）· autoAnimateDuration", "Auto-Animate duration (s) · autoAnimateDuration"),
            "autoAnimateEasing:": ("自动动画缓动 · autoAnimateEasing", "Auto-Animate easing · autoAnimateEasing"),
            "autoAnimateUnmatched:": ("未匹配元素自动动画 · autoAnimateUnmatched", "Auto-Animate unmatched elements · autoAnimateUnmatched"),
            "codeTheme:": ("代码高亮主题 · codeTheme", "Code highlight theme · codeTheme"),
            "width:": ("画布宽度 · width", "Canvas width · width"),
            "height:": ("画布高度 · height", "Canvas height · height"),
            "arrowMode:": ("方向键模式 · arrowMode", "Arrow key mode · arrowMode"),
            "marp: true": ("启用 Marp 语法 · marp: true", "Enable Marp syntax · marp: true"),
            "headingDivider: 2": ("按二级标题自动分页 · headingDivider: 2", "Auto-split at H2 · headingDivider: 2"),
            "slideNumber: c/t": ("页码：当前页 / 总页数 · slideNumber: c/t", "Page numbers: current / total · slideNumber: c/t"),
            "math: katex": ("公式：KaTeX · math: katex", "Math: KaTeX · math: katex"),
        ]
        let bareKey = t.hasSuffix(":") ? String(t.dropLast()).trimmingCharacters(in: .whitespaces) : t
        func originTag() -> String? {
            for scope in [DirectiveScope.slide, .deck, .background, .autoAnimate, .layers] {
                if let d = DirectiveRegistry.def(bareKey, scope: scope) {
                    return d.origin == .muyan ? L10n.t("幕演扩展", "Muyan") : L10n.t("Reveal 原生", "Reveal")
                }
            }
            return nil
        }
        if let pair = map[t] {
            let base = L10n.t(pair.0, pair.1)
            if let tag = originTag() { return base + " · " + tag }
            return base
        }
        for scope in [DirectiveScope.slide, .deck, .background, .autoAnimate, .layers] {
            if let d = DirectiveRegistry.def(bareKey, scope: scope) {
                let base = d.localizedDetail.isEmpty ? d.localizedTitle : "\(d.localizedTitle) · \(d.localizedDetail)"
                let tag = d.origin == .muyan ? L10n.t("幕演扩展", "Muyan") : L10n.t("Reveal 原生", "Reveal")
                return L10n.isZh ? "\(base)（\(d.id)）· \(tag)" : "\(base) (\(d.id)) · \(tag)"
            }
        }
        let themes: [String: (String, String)] = [
            "black": ("Black · 深色", "Black · dark"),
            "white": ("White · 浅色", "White · light"),
            "beige": ("Beige · 米色", "Beige · warm paper"),
            "night": ("Night · 夜色", "Night · soft dark gray"),
            "moon": ("Moon · 青蓝深底", "Moon · teal on dark"),
            "sky": ("Sky · 清透浅蓝", "Sky · airy light blue"),
            "serif": ("Serif · 衬线", "Serif · bookish"),
            "simple": ("Simple · 极简", "Simple · minimal"),
            "league": ("League · 暗灰", "League · gothic dark"),
            "blood": ("Blood · 深红", "Blood · dramatic red"),
            "solarized": ("Solarized · 暖米黄", "Solarized · warm cream"),
            "default": ("Default · 白底蓝标题", "Default · white with blue headings"),
            "gaia": ("Gaia · 暖米色", "Gaia · warm cream"),
            "uncover": ("Uncover · 炭黑", "Uncover · charcoal"),
        ]
        if let theme = themes[t] {
            let desc = L10n.t(theme.0, theme.1)
            return L10n.isZh ? desc + "（" + t + "）" : desc + " (" + t + ")"
        }
        return t
    }

    struct ContextualSlash {
        let range: NSRange
        let candidates: [String]
        let detail: String
    }

    /// Context-aware slash completion: inside frontmatter, Marp directive
    /// comments, or image background syntax, offer values/snippets that fit
    /// the text before the caret.
    static func contextualSlash(in text: String, caretOffset: Int,
                                themeIDs: [String], transitionIDs: [String]) -> ContextualSlash? {
        let ns = text as NSString
        let loc = min(max(0, caretOffset), ns.length)
        guard loc > 0 else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: loc, length: 0))
        let lineStart = lineRange.location
        let prefix = ns.substring(with: NSRange(location: lineStart, length: loc - lineStart)) as NSString
        var slash = -1
        var scan = prefix.length - 1
        while scan >= 0 {
            if prefix.character(at: scan) == 47 { slash = scan; break }
            scan -= 1
        }
        guard slash >= 0 else { return nil }
        let query = prefix.substring(from: slash + 1)
        guard !query.contains(" "), !query.contains("\t"), !query.contains("/") else { return nil }
        let beforeSlash = prefix.substring(to: slash) as NSString
        let slashAbs = lineStart + slash

        func valueCandidates(for rawKey: String) -> (values: [String], detail: String)? {
            let key = rawKey.hasPrefix("_") ? String(rawKey.dropFirst()) : rawKey
            switch key.lowercased() {
            case "theme":
                return (themeIDs, L10n.t("主题（theme）", "Theme (theme)"))
            case "transition":
                var list = transitionIDs
                if !list.contains("none") { list.append("none") }
                return (list, L10n.t("换页动画（transition）", "Transition (transition)"))
            case "slidenumber":
                return (["c", "c/t", "h/v", "h/v c/t"], L10n.t("页码格式（slideNumber）", "Slide number (slideNumber)"))
            case "paginate", "autoscaling":
                return (["true", "false"], L10n.t("开关（true=开启 false=关闭）", "On/off (true / false)"))
            case "marp":
                return (["true"], L10n.t("启用 Marp 语法（marp）", "Enable Marp syntax (marp)"))
            case "math":
                return (["katex"], L10n.t("公式引擎（math）", "Math engine (math)"))
            case "headingdivider":
                return (["1", "2", "3", "4", "5", "6"], L10n.t("按标题级别自动分页（headingDivider）", "Auto split at heading level (headingDivider)"))
            case "class":
                return (["lead"], L10n.t("样式类（class）", "Class (class)"))
            default:
                return nil
            }
        }
        func valuesAfterColon() -> ContextualSlash? {
            let cr = beforeSlash.range(of: ":", options: .backwards)
            guard cr.location != NSNotFound else { return nil }
            var key = beforeSlash.substring(to: cr.location).trimmingCharacters(in: .whitespaces)
            if let open = key.range(of: "<!--") { key = String(key[open.upperBound...]).trimmingCharacters(in: .whitespaces) }
            guard let pool = valueCandidates(for: key) else { return nil }
            let q = query.lowercased()
            let cands = Array(Set(pool.values)).filter { $0.lowercased().hasPrefix(q) }
            guard !cands.isEmpty else { return nil }
            var valueStart = cr.location + 1
            while valueStart < beforeSlash.length {
                let c = beforeSlash.character(at: valueStart)
                if c == 32 || c == 9 { valueStart += 1 } else { break }
            }
            let start = lineStart + valueStart
            return ContextualSlash(range: NSRange(location: start, length: loc - start),
                                   candidates: cands.sorted(), detail: pool.detail)
        }

        // 1. YAML frontmatter
        let beforeCaret = ns.substring(to: loc)
        if beforeCaret.hasPrefix("---") {
            let close = ns.range(of: "\n---", options: [], range: NSRange(location: min(3, ns.length), length: max(0, ns.length - 3)))
            if close.location != NSNotFound, loc <= close.location {
                if beforeSlash.range(of: ":", options: .backwards).location != NSNotFound {
                    return valuesAfterColon()
                }
                if beforeSlash.trimmingCharacters(in: .whitespaces).isEmpty {
                    let snippets = [
                        "theme: gaia", "theme: default", "theme: uncover",
                        "transition: fade", "transition: slide", "paginate: true",
                        "autoScaling: true", "marp: true", "headingDivider: 2",
                        "slideNumber: c/t", "math: katex",
                    ]
                    let q = query.lowercased()
                    let cands = snippets.filter { q.isEmpty || $0.lowercased().contains(q) }
                    guard !cands.isEmpty else { return nil }
                    return ContextualSlash(range: NSRange(location: lineStart, length: loc - lineStart),
                                           candidates: cands, detail: L10n.t("frontmatter 快捷插入", "Frontmatter quick insert"))
                }
                return nil
            }
        }

        // 2. Inside an open HTML comment (Marp directive)
        let beforeCaretNs = beforeCaret as NSString
        let openRange = beforeCaretNs.range(of: "<!--", options: .backwards)
        guard openRange.location != NSNotFound else { return nil }
        let closeRange = beforeCaretNs.range(of: "-->", options: .backwards)
        if closeRange.location != NSNotFound, closeRange.location > openRange.location { return nil }
        if beforeSlash.range(of: ":", options: .backwards).location != NSNotFound {
            return valuesAfterColon()
        }
        let cleaned = beforeSlash.replacingOccurrences(of: "<!--", with: "")
            .trimmingCharacters(in: .whitespaces)
        if cleaned.isEmpty {
            let afterLine = ns.substring(with: NSRange(location: loc, length: max(0, NSMaxRange(lineRange) - loc)))
            let suffix = afterLine.contains("-->") ? "" : " -->"
            let base = ["_class: lead", "_transition: fade", "_backgroundColor: #0f172a",
                        "autoScaling: true",
                        L10n.t("header: 页眉文字", "header: Header text"),
                        L10n.t("footer: 页脚文字", "footer: Footer text")]
            let q = query.lowercased()
            let cands = base.map { $0 + suffix }.filter { q.isEmpty || $0.lowercased().contains(q) }
            guard !cands.isEmpty else { return nil }
            return ContextualSlash(range: NSRange(location: slashAbs, length: loc - slashAbs),
                                   candidates: cands, detail: L10n.t("Marp 指令快捷插入（含闭合 -->）", "Marp directive quick insert"))
        }
        return nil
    }

    struct DirectiveCompletion {
        let range: NSRange
        let candidates: [String]
        let detail: String
    }

    /// Completion inside an HTML comment for Marp-style slide directives.
    static func marpDirectiveCompletions(
        in text: String, caretOffset: Int, transitionIDs: [String]
    ) -> DirectiveCompletion? {
        let ns = text as NSString
        let loc = min(max(0, caretOffset), ns.length)
        guard loc > 0 else { return nil }
        let beforeNs = ns.substring(to: loc) as NSString
        let openRange = beforeNs.range(of: "<!--", options: .backwards)
        guard openRange.location != NSNotFound else { return nil }
        let closeRange = beforeNs.range(of: "-->", options: .backwards)
        if closeRange.location != NSNotFound, closeRange.location > openRange.location { return nil }
        let comment = beforeNs.substring(from: openRange.upperBound)
        if comment.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(".slide") { return nil }
        let cns = comment as NSString
        let nlRange = cns.range(of: "\n", options: .backwards)
        let lineStart = nlRange.location == NSNotFound ? 0 : nlRange.location + 1
        let line = cns.substring(from: lineStart)
        let lineNs = line as NSString
        var lead = 0
        while lead < lineNs.length {
            let c = lineNs.character(at: lead)
            if c == 32 || c == 9 { lead += 1 } else { break }
        }
        let trimmed = lineNs.substring(from: lead)
        guard !trimmed.isEmpty, !trimmed.contains("-->") else { return nil }
        let base = openRange.upperBound
        let colonRange = lineNs.range(of: ":")
        if colonRange.location != NSNotFound,
           lineNs.substring(to: colonRange.location).contains("<!--") == false {
            let colon = colonRange.location
            let key = lineNs.substring(to: colon).trimmingCharacters(in: .whitespacesAndNewlines)
            let baseKey = key.hasPrefix("_") ? String(key.dropFirst()) : key
            var valueStart = colon + 1
            while valueStart < lineNs.length {
                let c = lineNs.character(at: valueStart)
                if c == 32 || c == 9 { valueStart += 1 } else { break }
            }
            let prefix = lineNs.substring(from: valueStart).trimmingCharacters(in: .whitespaces).lowercased()
            let pool: [String]
            switch baseKey {
            case "transition": pool = transitionIDs + ["none"]
            case "paginate": pool = ["true", "false"]
            case "autoScaling": pool = ["true", "false"]
            case "class": pool = ["lead"]
            default: pool = []
            }
            let filtered = pool.filter { $0.lowercased().hasPrefix(prefix) }
            guard !filtered.isEmpty else { return nil }
            let range = NSRange(location: base + lineStart + valueStart, length: lineNs.length - valueStart)
            return DirectiveCompletion(range: range, candidates: filtered,
                                       detail: L10n.t("Marp 指令值（true=开启 false=关闭）", "Marp value (true = on, false = off)"))
        }
        let prefix = trimmed.trimmingCharacters(in: .whitespaces).lowercased()
        guard !prefix.isEmpty else { return nil }
        let keys = [
            "class", "backgroundColor", "backgroundImage", "backgroundSize",
            "backgroundPosition", "backgroundRepeat", "transition", "header",
            "footer", "paginate", "style", "color", "autoScaling",
            "_class", "_backgroundColor", "_backgroundImage", "_backgroundSize",
            "_backgroundPosition", "_backgroundRepeat", "_transition",
            "_header", "_footer", "_paginate", "_style", "_color", "_autoScaling",
        ]
        let cands = keys.filter { $0.lowercased().hasPrefix(prefix) }.map { $0 + ": " }
        guard !cands.isEmpty else { return nil }
        let range = NSRange(location: base + lineStart + lead, length: lineNs.length - lead)
        return DirectiveCompletion(range: range, candidates: cands,
                                   detail: L10n.t("Marp 指令（下划线开头仅当前页）", "Marp directive (_ = this slide only)"))
    }

    // MARK: - smart paste / line formatting

    /// Convert tab-separated spreadsheet cells into a GFM table.
    /// Returns nil when the text doesn't look like a 2+ column, 2+ row table.
    static func markdownTable(fromTSV raw: String) -> String? {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
            .filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard lines.count >= 2 else { return nil }
        let rows = lines.map { line in
            line.components(separatedBy: "\t").map {
                $0.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "|", with: "\\|")
            }
        }
        guard let cols = rows.map({ $0.count }).max(), cols >= 2,
              rows.filter({ $0.count >= 2 }).count >= 2 else { return nil }
        func format(_ cells: [String]) -> String {
            let padded = (0..<cols).map { i -> String in
                guard i < cells.count, !cells[i].isEmpty else { return " " }
                return cells[i]
            }
            return "| " + padded.joined(separator: " | ") + " |"
        }
        var out: [String] = [format(rows[0]), "| " + Array(repeating: "---", count: cols).joined(separator: " | ") + " |"]
        for r in rows.dropFirst() { out.append(format(r)) }
        return out.joined(separator: "\n")
    }

    private static func removingHeadingPrefix(_ line: String) -> (String, Bool) {
        let ns = line as NSString
        var i = 0
        while i < ns.length && ns.character(at: i) == 32 { i += 1 }
        var hashes = 0
        while i + hashes < ns.length && ns.character(at: i + hashes) == 35 { hashes += 1 }
        var j = i + hashes
        if hashes >= 1 && hashes <= 6 && j < ns.length && ns.character(at: j) == 32 {
            j += 1
            let rest = ns.substring(from: j)
            return (String(repeating: " ", count: i) + rest, true)
        }
        return (line, false)
    }

    /// Toggle a line prefix (heading `# `, `- `, `> `) on all selected lines.
    static func toggleLinePrefix(_ text: String, range: NSRange, prefix: String) -> WrapResult {
        let ns = text as NSString
        let lineRange = ns.lineRange(for: range)
        let block = ns.substring(with: lineRange)
        var parts = block.components(separatedBy: "\n")
        var trailingNewline = false
        if parts.last == "" { trailingNewline = true; parts.removeLast() }
        let nonEmpty = parts.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        let isHeading = prefix.hasPrefix("#")
        var allHave = !nonEmpty.isEmpty
        for l in nonEmpty {
            if isHeading {
                // Exact heading level: "# t" has prefix "# " but not "## ".
                let trimmed = String(l.drop(while: { $0 == " " }))
                if !trimmed.hasPrefix(prefix) { allHave = false }
            } else if !l.hasPrefix(prefix) { allHave = false }
        }
        let newParts: [String] = parts.map { l in
            if l.trimmingCharacters(in: .whitespaces).isEmpty { return l }
            if allHave {
                if isHeading { return removingHeadingPrefix(l).0 }
                return String(l.dropFirst(prefix.count))
            } else {
                if isHeading { return prefix + removingHeadingPrefix(l).0 }
                if l.hasPrefix(prefix) { return l }
                return prefix + l
            }
        }
        var joined = newParts.joined(separator: "\n")
        if trailingNewline { joined += "\n" }
        let newText = ns.replacingCharacters(in: lineRange, with: joined)
        return WrapResult(text: newText, selection: NSRange(location: lineRange.location, length: (joined as NSString).length))
    }

    /// Re-pad a markdown table around `offset` so every column lines up.
    static func formatTable(at offset: Int, in text: String) -> WrapResult? {
        let ns = text as NSString
        let loc = min(offset, ns.length)
        func contentLine(_ lr: NSRange) -> String {
            var len = lr.length
            while len > 0 {
                let c = ns.character(at: lr.location + len - 1)
                if c == 10 || c == 13 { len -= 1 } else { break }
            }
            return ns.substring(with: NSRange(location: lr.location, length: len))
        }
        var lr = ns.lineRange(for: NSRange(location: loc, length: 0))
        guard contentLine(lr).trimmingCharacters(in: .whitespaces).hasPrefix("|") else { return nil }
        var blockStart = lr.location
        var blockEnd = lr.location + lr.length
        // expand up
        while blockStart > 0 {
            let prev = ns.lineRange(for: NSRange(location: blockStart - 1, length: 0))
            if prev.location < blockStart, contentLine(prev).trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                blockStart = prev.location
            } else { break }
        }
        // expand down
        while blockEnd < ns.length {
            let next = ns.lineRange(for: NSRange(location: blockEnd, length: 0))
            if next.location == blockEnd, contentLine(next).trimmingCharacters(in: .whitespaces).hasPrefix("|") {
                blockEnd = next.location + next.length
            } else { break }
        }
        let block = ns.substring(with: NSRange(location: blockStart, length: blockEnd - blockStart))
        var lines = block.components(separatedBy: "\n")
        var trailingNewline = false
        if lines.last == "" { trailingNewline = true; lines.removeLast() }
        func cells(_ line: String) -> [String] {
            var trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("|") { trimmed.removeFirst() }
            if trimmed.hasSuffix("|") { trimmed.removeLast() }
            return trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        }
        let rows = lines.map(cells)
        guard let cols = rows.map({ $0.count }).max(), cols >= 1 else { return nil }
        let isSep: (String) -> Bool = { c in
            let t = c.replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").trimmingCharacters(in: .whitespaces)
            return t.isEmpty && c.contains("-")
        }
        var widths = Array(repeating: 3, count: cols)
        var sepIndex: Int?
        for (ri, r) in rows.enumerated() {
            if r.allSatisfy(isSep) && r.contains(where: { $0.contains("-") }) { sepIndex = ri; continue }
            for ci in 0..<cols where ci < r.count {
                widths[ci] = max(widths[ci], min(42, r[ci].count))
            }
        }
        func pad(_ s: String, _ w: Int) -> String {
            s.count >= w ? s : s + String(repeating: " ", count: w - s.count)
        }
        var out: [String] = []
        let sepRow = "| " + (0..<cols).map { String(repeating: "-", count: widths[$0]) }.joined(separator: " | ") + " |"
        for (ri, r) in rows.enumerated() {
            if sepIndex == nil && ri == 0 {
                out.append("| " + (0..<cols).map { ci in pad(ci < r.count ? r[ci] : "", widths[ci]) }.joined(separator: " | ") + " |")
                out.append(sepRow)
                continue
            }
            if ri == sepIndex { out.append(sepRow); continue }
            out.append("| " + (0..<cols).map { ci in pad(ci < r.count ? r[ci] : "", widths[ci]) }.joined(separator: " | ") + " |")
        }
        var joined = out.joined(separator: "\n")
        if trailingNewline { joined += "\n" }
        let newText = ns.replacingCharacters(in: NSRange(location: blockStart, length: blockEnd - blockStart), with: joined)
        return WrapResult(text: newText, selection: NSRange(location: blockStart, length: (joined as NSString).length))
    }

    // MARK: - status metrics

    /// Word count: CJK characters count individually, Latin runs count as words.
    static func wordCount(_ text: String) -> Int {
        var count = 0
        var inLatinWord = false
        for scalar in text.unicodeScalars {
            let v = scalar.value
            let isCJK = (0x4E00...0x9FFF).contains(v) || (0x3400...0x4DBF).contains(v)
                || (0x3040...0x30FF).contains(v)      // kana
            if isCJK {
                count += 1
                inLatinWord = false
            } else if CharacterSet.alphanumerics.contains(scalar) {
                if !inLatinWord { count += 1 }
                inLatinWord = true
            } else {
                inLatinWord = false
            }
        }
        return count
    }
}
