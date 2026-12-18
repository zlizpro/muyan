import CMarkGFM
import Foundation
import Yams

/// One slide as rendered by the pipeline: per-slide HTML plus
/// presenter notes extracted from HTML comments.
public struct Slide: Encodable, Sendable, Equatable {
    public let html: String
    public let notes: [String]
    /// Slide-level attributes from `<!-- .slide: key="value" -->` comments.
    public let meta: [String: String]
    /// True when this slide was separated by `--`: it nests vertically
    /// under the previous top-level slide.
    public let vertical: Bool
    public let layerTop: String?
    public let layerBottom: String?

    public init(html: String, notes: [String] = [], meta: [String: String] = [:], vertical: Bool = false,
                layerTop: String? = nil, layerBottom: String? = nil) {
        self.html = html
        self.notes = notes
        self.meta = meta
        self.vertical = vertical
        self.layerTop = layerTop
        self.layerBottom = layerBottom
    }

    /// Reveal `data-visibility="hidden" | "uncounted"` (slide-level meta).
    public var visibility: String? {
        meta["data-visibility"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
    public var isHidden: Bool { visibility == "hidden" }
    public var isUncounted: Bool { visibility == "uncounted" }
}

/// A parsed deck: Reveal configuration (from YAML frontmatter) + slides.
public struct MarkdownDeck: Encodable, Sendable, Equatable {
    public var config: [String: EncodableAny]
    public var slides: [Slide]
    public var diagnostics: [DirectiveDiagnostic]

    public init(config: [String: EncodableAny], slides: [Slide], diagnostics: [DirectiveDiagnostic] = []) {
        self.config = config
        self.slides = slides
        self.diagnostics = diagnostics
    }

    /// Reveal canvas aspect ratio from frontmatter `width` / `height`
    /// (defaults to 16:9 when omitted or invalid).
    public var aspectRatio: Double {
        func num(_ key: String) -> Double? {
            guard let v = config[key]?.value else { return nil }
            if let d = v as? Double { return d }
            if let i = v as? Int { return Double(i) }
            if let n = v as? NSNumber { return n.doubleValue }
            if let s = v as? String { return Double(s.trimmingCharacters(in: .whitespaces)) }
            return nil
        }
        guard let w = num("width"), let h = num("height"), w > 0, h > 0 else {
            return 16.0 / 9.0
        }
        let ratio = w / h
        return min(max(ratio, 0.25), 5.0)
    }

    /// 1-based current/total page numbers with `data-visibility` slides
    /// excluded from the presentation count (uncounted/hidden).
    public func countedPageInfo(for index: Int) -> (current: Int, total: Int) {
        var total = 0
        var current = 0
        for (i, slide) in slides.enumerated() {
            guard !slide.isUncounted, !slide.isHidden else {
                // Vertical sub-slides share their parent page's number.
                if i <= index && slide.vertical && current == 0 { current = max(1, total) }
                continue
            }
            if slide.vertical {
                if i <= index { current = max(current, total) }
                continue
            }
            total += 1
            if i <= index { current = total }
        }
        if total == 0 { return (1, 1) }
        return (max(1, min(current, total)), total)
    }
}

public enum MarkdownPipeline {
    /// Options: CMARK_OPT_UNSAFE keeps raw HTML (notes asides pass through),
    /// CMARK_OPT_HARDBREAKS makes single newlines into <br> (GFM behaviour,
    /// what slide copy expects), CMARK_OPT_SOURCEPOS emits data-sourcepos
    /// attributes for later editor↔preview scroll sync.
    private static let cmarkOptions: Int32 = CMARK_OPT_UNSAFE
        | CMARK_OPT_HARDBREAKS
        | CMARK_OPT_SOURCEPOS

    private static let gfmExtensionNames = ["strikethrough", "table", "tagfilter", "autolink"]

    static let marpLocalDirectiveKeys: Set<String> = [
        "class", "layout", "backgroundColor", "backgroundImage", "backgroundSize",
        "backgroundPosition", "backgroundRepeat", "color", "transition",
        "header", "footer", "paginate", "style", "autoScaling",
    ]
    static let marpGlobalDirectiveKeys: Set<String> = [
        "marp", "layout", "paginate", "header", "footer", "headingDivider", "style", "math",
        "backgroundColor", "color", "backgroundGradient",
    ]
    private static let marpThemeMap = ["default": "default", "gaia": "gaia", "uncover": "uncover"]
    static let marpTransitionSet: Set<String> = ["none", "fade", "slide", "convex", "concave", "zoom"]

    /// Parse a markdown deck: YAML frontmatter (Yams) + `---` separators
    /// (3+ dashes on their own line) + HTML comments (`<!-- ... -->` →
    /// presenter notes; `<!-- .slide: ... -->` → per-slide meta;
    /// Marp-style directives → Reveal attributes/header/footer/style).
    public static func render(text: String, baseURL: URL? = nil) -> MarkdownDeck {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")

        var cursor = 0
        var config: [String: Any] = [:]
        var diagnostics: [DirectiveDiagnostic] = []
        if lines.first == "---" {
            if let end = lines.enumerated().dropFirst().first(where: { $0.element == "---" })?.offset {
                let yamlLines = Array(lines[1..<end])
                do {
                    let parsed = try Yams.load(yaml: yamlLines.joined(separator: "\n"))
                    config = (parsed as? [String: Any]) ?? [:]
                } catch {
                    config = [:]
                }
                cursor = end + 1
            }
        }

        var muyanDeck: MuyanDeckSpec?
        if let rawMuyan = config.removeValue(forKey: "muyan") {
            muyanDeck = MuyanDirectiveParser.parseDeck(rawMuyan, diagnostics: &diagnostics)
        }
        if let md = muyanDeck {
            let topLevel = Set(config.keys)
            for k in md.configFields.keys.sorted() where topLevel.contains(k) {
                diagnostics.append(.init(severity: .warning, source: .muyan, key: k,
                                         message: L10n.t("顶层 frontmatter 和 muyan 块同时设置了 \(k)，以 muyan 块为准",
                                                         "both top-level frontmatter and the muyan block set \(k); the muyan block wins")))
            }
            for (k, v) in md.configFields { config[k] = v }
            if let gt = md.globalTop, !gt.isEmpty { config["globalTop"] = gt }
            if let gb = md.globalBottom, !gb.isEmpty { config["globalBottom"] = gb }
            for (k, v) in md.advanced { config[k] = v }
        }
        var globalTopLayer = ""
        var globalBottomLayer = ""
        if let v = config.removeValue(forKey: "globalTop") { globalTopLayer = Self.directiveString(v) }
        if let v = config.removeValue(forKey: "globalBottom") { globalBottomLayer = Self.directiveString(v) }
        if let gl = config.removeValue(forKey: "globalLayers") as? [String: Any] {
            if let t = gl["top"] { globalTopLayer = Self.directiveString(t) }
            if let b = gl["bottom"] { globalBottomLayer = Self.directiveString(b) }
        }

        // ── Marp global directives in frontmatter ────────────────────────
        var marpGlobal: [String: String] = [:]
        for key in Self.marpGlobalDirectiveKeys {
            if let val = config.removeValue(forKey: key) {
                marpGlobal[key] = Self.directiveString(val)
            }
        }
        if let rawTheme = config["theme"] as? String,
           let mapped = Self.marpThemeMap[rawTheme.lowercased()] {
            config["theme"] = mapped
        }
        if marpGlobal["marp"] != nil, config["theme"] == nil {
            config["theme"] = "white"
        }
        if let pag = marpGlobal["paginate"], config["slideNumber"] == nil {
            let on = ["true", "1", "yes"].contains(pag.lowercased())
            config["slideNumber"] = on ? "c/t" : false
        }

        var bodyLines = Array(lines[cursor...])
        let headingLevels = Self.parseHeadingDivider(marpGlobal["headingDivider"])
        if !headingLevels.isEmpty {
            bodyLines = Self.applyHeadingDivider(lines: bodyLines, levels: headingLevels)
        }

        // Split the body on separator lines: `---` (3+ dashes) starts a new
        // horizontal slide; `--` (exactly 2) starts a vertical sub-slide
        // nested under the current horizontal slide.
        var splitSlides: [(lines: [String], vertical: Bool)] = []
        var current: [String] = []
        var currentVertical = false
        for line in bodyLines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let isDashes = trimmed.first == "-" && trimmed.count >= 2 && trimmed.allSatisfy { $0 == "-" }
            if isDashes {
                splitSlides.append((current, currentVertical))
                current = []
                currentVertical = (trimmed.count == 2)
            } else {
                current.append(line)
            }
        }
        splitSlides.append((current, currentVertical))

        let muyanListPolicy = muyanDeck?.marpListFragments ?? "auto"
        let muyanDefaultsFlat = muyanDeck?.defaultsFlat ?? [:]
        var slidesOut: [Slide] = []
        var carriedLocal: [String: String] = [:]
        if let gl = marpGlobal["layout"], !gl.isEmpty { carriedLocal["layout"] = gl }
        if let gc = marpGlobal["backgroundColor"], !gc.isEmpty { carriedLocal["backgroundColor"] = gc }
        if let gcol = marpGlobal["color"], !gcol.isEmpty { carriedLocal["color"] = gcol }
        if let gg = marpGlobal["backgroundGradient"], !gg.isEmpty { carriedLocal["backgroundGradient"] = gg }
        let globalHeader = marpGlobal["header"] ?? ""
        let globalFooter = marpGlobal["footer"] ?? ""
        let globalStyle = marpGlobal["style"] ?? ""
        var didInjectGlobalStyle = false
        for (raw, vertical) in splitSlides {
            // Drop leading/trailing empty lines; a slide that is left empty
            // (e.g. trailing separator) is skipped.
            var slideLines = raw
            while let first = slideLines.first, first.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                slideLines.removeFirst()
            }
            while let last = slideLines.last, last.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                slideLines.removeLast()
            }
            if slideLines.isEmpty { continue }

            let comments = Self.extractLeadingComments(&slideLines)
            var notes: [String] = []
            var explicitMeta: [String: String] = [:]
            var spot: [String: String] = [:]
            for comment in comments {
                let t = comment.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !t.isEmpty else { continue }
                if t.hasPrefix(".slide:") {
                    let parsed = Self.parseSlideMeta(String(t.dropFirst(8)))
                    for (k, v) in parsed { explicitMeta[k] = v }
                    continue
                }
                if let dirs = Self.parseMarpDirectiveComment(comment) {
                    Self.updateDirectiveState(dirs, carried: &carriedLocal, spot: &spot)
                } else {
                    notes.append(t)
                }
            }
            let muyanResult = MuyanDirectiveParser.extractSlideBlockResult(from: &slideLines, slideIndex: slidesOut.count,
                                                                           diagnostics: &diagnostics)
            var muyanSlide = muyanResult.spec
            if muyanResult.blockFound, muyanSlide == nil {
                // Half-edited YAML: keep showing/presenting with the last valid
                // directives for this slide instead of dropping them abruptly.
                if let cached = MuyanDirectiveParser.lastValidSlide(baseURL: baseURL, slideIndex: slidesOut.count) {
                    muyanSlide = cached
                    diagnostics.append(.init(severity: .info, source: .muyan, key: "muyan",
                                             slideIndex: slidesOut.count,
                                             message: "muyan block temporarily invalid; using last valid directives"))
                }
            } else if let valid = muyanSlide, muyanResult.blockFound {
                MuyanDirectiveParser.rememberValidSlide(baseURL: baseURL, slideIndex: slidesOut.count, spec: valid)
            }
            if let mn = muyanSlide?.notes, !mn.isEmpty { notes.append(mn) }
            var blockFM: [String: String] = [:]
            if let fm = Self.extractBlockFrontmatter(&slideLines) { blockFM = fm }
            var markdown = slideLines.joined(separator: "\n")
            for dirs in Self.extractInlineMarpDirectives(&markdown) {
                Self.updateDirectiveState(dirs, carried: &carriedLocal, spot: &spot)
            }
            let bgSpecs = Self.extractBackgroundImages(&markdown)
            var scopedStyles: [String] = []
            Self.extractScopedStyles(&markdown, into: &scopedStyles)
            let effective = carriedLocal.merging(spot) { _, spotValue in spotValue }
            var meta: [String: String] = explicitMeta
            var directives = SlideDirectives()
            if !muyanDefaultsFlat.isEmpty { directives.mergeBlock(muyanDefaultsFlat) }
            directives.mergeMarp(effective)
            directives.mergeReveal(explicitMeta)
            directives.mergeBlock(blockFM)
            if let sm = muyanSlide { directives.mergeBlock(sm.flat) }
            directives.apply(to: &meta)
            // Drop invalid per-slide transition values inherited raw from .slide.
            for key in ["data-transition", "data-background-transition"] {
                if let raw = meta[key], SlideDirectives.validTransition(raw).isEmpty {
                    meta.removeValue(forKey: key)
                }
            }
            // data-background-gradient is not implemented by Reveal 4.3.1;
            // render it as our own full-bleed layer instead.
            let gradientSpec = meta.removeValue(forKey: "data-background-gradient") ?? ""
            let layerTopRaw = muyanSlide?.layersTop ?? blockFM["slideTop"] ?? muyanDeck?.defaultsLayersTop ?? globalTopLayer
            let layerBottomRaw = muyanSlide?.layersBottom ?? blockFM["slideBottom"] ?? muyanDeck?.defaultsLayersBottom ?? globalBottomLayer
            let layerTopHTML = Self.inlineMarkdownHTML(layerTopRaw)
            let layerBottomHTML = Self.inlineMarkdownHTML(layerBottomRaw)
            Self.transformIconShortcodes(&markdown)
            Self.transformColumns(&markdown)
            Self.transformFitHeadings(&markdown)
            let codeBlockAttrs = Self.transformCodeFences(&markdown, baseURL: baseURL)
            let shouldFragmentLists: Bool
            if let mode = muyanSlide?.listMode {
                shouldFragmentLists = (mode == "steps")
            } else if let defaultMode = muyanDeck?.defaultsListMode {
                shouldFragmentLists = (defaultMode == "steps")
            } else {
                switch muyanListPolicy {
                case "always": shouldFragmentLists = true
                case "off": shouldFragmentLists = false
                default: shouldFragmentLists = muyanSlide?.hasBlock != true
                }
            }
            if shouldFragmentLists { Self.transformFragmentLists(&markdown) }
            let scopeClass = "marp-scope-\(slidesOut.count)"
            if !scopedStyles.isEmpty { Self.addClass(scopeClass, to: &meta) }
            let bgPaneHTML = Self.applyBackgroundImages(bgSpecs, to: &meta)

            var html = Self.cmarkToHTML(markdown)
            Self.transformImageFigures(&html)
            if !gradientSpec.isEmpty {
                Self.addClass("muyan-has-gradient", to: &meta)
                let safe = gradientSpec
                    .replacingOccurrences(of: "&", with: "&amp;")
                    .replacingOccurrences(of: "\"", with: "&quot;")
                    .replacingOccurrences(of: "<", with: "&lt;")
                html = "<div class=\"muyan-bg-gradient\" style=\"background:\(safe)\"></div>" + html
            }
            if !codeBlockAttrs.isEmpty {
                html = Self.applyCodeBlockAttrs(codeBlockAttrs, to: html)
                html = Self.applyCodeGroups(to: html)
            }
            if !scopedStyles.isEmpty {
                let css = scopedStyles.map { Self.scopeCSS($0, scope: scopeClass) }.joined(separator: "\n")
                html = "<style>\(css)</style>" + html
            }
            if let localStyle = effective["style"], !localStyle.isEmpty, localStyle != globalStyle {
                html = "<style>\(localStyle)</style>" + html
            }
            if !bgPaneHTML.isEmpty {
                html = bgPaneHTML + html
            }
            let inlineNotes = Self.extractNoteComments(from: markdown)
            if !inlineNotes.isEmpty { notes.append(contentsOf: inlineNotes) }
            let header = effective["header"] ?? globalHeader
            let footer = effective["footer"] ?? globalFooter
            if !header.isEmpty {
                html = "<div class=\"marp-header\">\(Self.inlineMarkdownHTML(header))</div>" + html
            }
            if !footer.isEmpty {
                html += "<div class=\"marp-footer\">\(Self.inlineMarkdownHTML(footer))</div>"
            }
            if !didInjectGlobalStyle, !globalStyle.isEmpty {
                html = "<style>\(globalStyle)</style>" + html
                didInjectGlobalStyle = true
            }
            slidesOut.append(Slide(html: Self.injectNotes(html: html, notes: notes), notes: notes, meta: meta,
                                   vertical: vertical && !slidesOut.isEmpty,
                                   layerTop: layerTopHTML.isEmpty ? nil : layerTopHTML,
                                   layerBottom: layerBottomHTML.isEmpty ? nil : layerBottomHTML))
        }

        let baseDeck = MarkdownDeck(config: Self.toEncodable(config), slides: slidesOut, diagnostics: diagnostics)
        let finalSlides: [Slide] = baseDeck.slides.enumerated().map { (i, slide) in
            let info = baseDeck.countedPageInfo(for: i)
            func renderLayer(_ raw: String?) -> String? {
                guard let raw else { return nil }
                let filled = raw
                    .replacingOccurrences(of: "{{page}}", with: "\(info.current)")
                    .replacingOccurrences(of: "{{total}}", with: "\(info.total)")
                return filled
            }
            let top = renderLayer(slide.layerTop)
            let bottom = renderLayer(slide.layerBottom)
            var html = slide.html
            if let top { html = "<div class=\"muyan-layer muyan-layer-top\">\(top)</div>" + html }
            if let bottom { html += "<div class=\"muyan-layer muyan-layer-bottom\">\(bottom)</div>" }
            return Slide(html: html, notes: slide.notes, meta: slide.meta, vertical: slide.vertical,
                         layerTop: slide.layerTop, layerBottom: slide.layerBottom)
        }
        return MarkdownDeck(config: baseDeck.config, slides: finalSlides, diagnostics: baseDeck.diagnostics)
    }

    /// Extract all leading HTML comments, including multi-line Marp blocks.
    private static func extractLeadingComments(_ slideLines: inout [String]) -> [String] {
        var comments: [String] = []
        while let firstLine = slideLines.first {
            let trimmed = firstLine.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("<!--"), let open = firstLine.range(of: "<!--") else { break }
            var endLine: Int?
            var closeRange: Range<String.Index>?
            for idx in 0..<slideLines.count {
                if let r = slideLines[idx].range(of: "-->") {
                    endLine = idx
                    closeRange = r
                    break
                }
            }
            guard let ei = endLine, let cr = closeRange else { break }
            if ei == 0 {
                let content = String(firstLine[open.upperBound..<cr.lowerBound])
                let remainder = String(firstLine[cr.upperBound...])
                slideLines.removeFirst()
                if !remainder.trimmingCharacters(in: .whitespaces).isEmpty {
                    slideLines.insert(remainder, at: 0)
                    comments.append(content)
                    break
                }
                comments.append(content)
            } else {
                var parts: [String] = [String(firstLine[open.upperBound...])]
                for i in 1..<ei { parts.append(slideLines[i]) }
                parts.append(String(slideLines[ei][..<cr.lowerBound]))
                let remainder = String(slideLines[ei][cr.upperBound...])
                slideLines.removeFirst(ei + 1)
                comments.append(parts.joined(separator: "\n"))
                if !remainder.trimmingCharacters(in: .whitespaces).isEmpty {
                    slideLines.insert(remainder, at: 0)
                    break
                }
            }
        }
        return comments
    }

    private static func updateDirectiveState(_ dirs: [String: String],
                                             carried: inout [String: String],
                                             spot: inout [String: String]) {
        for (rawKey, val) in dirs {
            let isSpot = rawKey.hasPrefix("_")
            let key = isSpot ? String(rawKey.dropFirst()) : rawKey
            guard marpLocalDirectiveKeys.contains(key) else { continue }
            if isSpot {
                spot[key] = val
            } else {
                carried[key] = val
                spot.removeValue(forKey: key)
            }
        }
    }

    /// Find Marp directive comments anywhere in a slide body, remove them
    /// from the markdown, and return their parsed dictionaries in order.
    private static func extractInlineMarpDirectives(_ markdown: inout String) -> [[String: String]] {
        var out: [[String: String]] = []
        var searchStart = markdown.startIndex
        while let open = markdown[searchStart...].range(of: "<!--") {
            guard let close = markdown[open.upperBound...].range(of: "-->") else { break }
            let inner = String(markdown[open.upperBound..<close.lowerBound])
            if inner.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix(".slide:") {
                searchStart = close.upperBound
                continue
            }
            guard let dirs = parseMarpDirectiveComment(inner) else {
                searchStart = close.upperBound
                continue
            }
            out.append(dirs)
            markdown.removeSubrange(open.lowerBound..<close.upperBound)
            searchStart = open.lowerBound
        }
        return out
    }

    private struct BackgroundSpec {
        let url: String
        let side: String?
        let percent: Int?
        let size: String?
        let vertical: Bool
    }

    /// Marp fitting header: `# <!-- fit --> Long title` → `<h1 class="marp-fit">…</h1>`
    /// (the template JS shrinks the heading to fit one line).
    private static func transformFitHeadings(_ markdown: inout String) {
        let lines = markdown.components(separatedBy: "\n")
        var out: [String] = []
        var inFence = false
        var fenceMarker = ""
        let headRE = try? NSRegularExpression(pattern: #"^(#{1,6})\s+(.+)$"#)
        let fitRE = try? NSRegularExpression(pattern: #"<!--\s*fit\s*-->"#, options: .caseInsensitive)
        for line in lines {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line)
                continue
            }
            if !inFence, let hre = headRE, let fre = fitRE {
                let ns = line as NSString
                if let m = hre.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
                   m.numberOfRanges > 2 {
                    let level = ns.substring(with: m.range(at: 1)).count
                    let raw = ns.substring(with: m.range(at: 2))
                    let rawNS = raw as NSString
                    let r = NSRange(location: 0, length: rawNS.length)
                    if fre.firstMatch(in: raw, range: r) != nil {
                        let cleaned = fre.stringByReplacingMatches(in: raw, range: r, withTemplate: "")
                            .trimmingCharacters(in: .whitespaces)
                        out.append("<h\(level) class=\"marp-fit\">\(inlineMarkdownHTML(cleaned))</h\(level)>")
                        out.append("")
                        continue
                    }
                }
            }
            out.append(line)
        }
        markdown = out.joined(separator: "\n")
    }

    /// Convert Marp fragmented lists (`* item` / `1) item`) into Reveal
    /// fragment lists. Skips fenced code blocks and preserves inline markdown.
    /// Replace `:icon-name:` shortcodes (outside code fences and inline code)
    /// with bundled inline SVG.
    private static func transformIconShortcodes(_ markdown: inout String) {
        guard let re = try? NSRegularExpression(pattern: ":([a-z0-9-]+):") else { return }
        let lines = markdown.components(separatedBy: "\n")
        var out: [String] = []
        var inFence = false
        var fenceMarker = ""
        for line in lines {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line); continue
            }
            if inFence { out.append(line); continue }
            let parts = line.components(separatedBy: "`")
            var rebuilt: [String] = []
            for (idx, part) in parts.enumerated() {
                if idx % 2 == 1 { rebuilt.append(part); continue }
                let ns = part as NSString
                let matches = re.matches(in: part, range: NSRange(location: 0, length: ns.length))
                if matches.isEmpty { rebuilt.append(part); continue }
                var seg = ""
                var cursor = 0
                for m in matches {
                    let name = ns.substring(with: m.range(at: 1))
                    seg += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
                    if let svg = MuyanIcons.svg(named: name) { seg += svg }
                    else { seg += ns.substring(with: m.range) }
                    cursor = m.range.location + m.range.length
                }
                seg += ns.substring(with: NSRange(location: cursor, length: ns.length - cursor))
                rebuilt.append(seg)
            }
            out.append(rebuilt.joined(separator: "`"))
        }
        markdown = out.joined(separator: "\n")
    }

    private final class FragmentListNode {
        let marker: String
        let content: String
        var children: [FragmentListNode] = []
        init(marker: String, content: String) {
            self.marker = marker
            self.content = content
        }
    }

    // MARK: - Two/multi-column container syntax (: : : col ... : : :)

    /// Wrap standalone Markdown images that carry alt text in a figure with a
    /// real `<figcaption>`. Images without alt text stay as plain paragraphs.
    static func transformImageFigures(_ html: inout String) {
        guard let re = try? NSRegularExpression(pattern: "<p[^>]*>\\s*(<img\\s+[^>]*>)\\s*</p>", options: [.caseInsensitive]) else { return }
        let ns = html as NSString
        let matches = re.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return }
        var out = html
        for m in matches.reversed() {
            let imgTag = ns.substring(with: m.range(at: 1))
            guard let altRange = imgTag.range(of: "alt=\"([^\"]*)\"", options: .regularExpression) else { continue }
            let altAttr = String(imgTag[altRange])
            let alt = altAttr
                .replacingOccurrences(of: "alt=\"", with: "")
                .replacingOccurrences(of: "\"", with: "")
                .trimmingCharacters(in: .whitespaces)
            guard !alt.isEmpty else { continue }
            let replacement = "<figure class=\"muyan-figure\">\(imgTag)<figcaption>\(alt)</figcaption></figure>"
            if let r = Range(m.range, in: out) {
                out.replaceSubrange(r, with: replacement)
            }
        }
        html = out
    }

    private static func isColumnOpen(_ trimmed: String) -> Bool {
        guard trimmed.hasPrefix(":::") else { return false }
        let rest = trimmed.dropFirst(3).trimmingCharacters(in: .whitespaces).lowercased()
        return rest == "col" || rest == "column"
    }

    /// Convert adjacent `::: col ... :::` fenced blocks into a CSS grid.
    /// Markdown inside each column still renders normally. Code fences are
    /// left untouched, and malformed blocks fall back to literal text.
    static func transformColumns(_ markdown: inout String) {
        let lines = markdown.components(separatedBy: "\n")
        var out: [String] = []
        var i = 0

        func parseColumns(at start: Int) -> ([[String]], Int)? {
            var idx = start
            var cols: [[String]] = []
            while idx < lines.count {
                let t = lines[idx].trimmingCharacters(in: .whitespaces)
                guard isColumnOpen(t) else { break }
                idx += 1
                var content: [String] = []
                var foundClose = false
                var inFence = false
                var fenceMarker = ""
                while idx < lines.count {
                    let raw = lines[idx]
                    let tt = raw.trimmingCharacters(in: .whitespaces)
                    if inFence {
                        content.append(raw)
                        if tt.hasPrefix(fenceMarker) { inFence = false }
                        idx += 1
                        continue
                    }
                    if tt.hasPrefix("```") || tt.hasPrefix("~~~") {
                        inFence = true
                        fenceMarker = tt.hasPrefix("```") ? "```" : "~~~"
                        content.append(raw)
                        idx += 1
                        continue
                    }
                    if tt == ":::" {
                        foundClose = true
                        idx += 1
                        break
                    }
                    content.append(raw)
                    idx += 1
                }
                guard foundClose else { return nil }
                cols.append(content)
                var j = idx
                while j < lines.count && lines[j].trimmingCharacters(in: .whitespaces).isEmpty { j += 1 }
                if j < lines.count && isColumnOpen(lines[j].trimmingCharacters(in: .whitespaces)) {
                    idx = j
                } else {
                    break
                }
            }
            return cols.isEmpty ? nil : (cols, idx)
        }

        while i < lines.count {
            let raw = lines[i]
            let t = raw.trimmingCharacters(in: .whitespaces)
            if isColumnOpen(t), let (cols, end) = parseColumns(at: i) {
                let n = cols.count
                out.append("<div class=\"muyan-cols\" style=\"grid-template-columns: repeat(\(n), minmax(0, 1fr));\">")
                for col in cols {
                    let content = col.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                    out.append("<div class=\"muyan-col\">")
                    out.append("")
                    if !content.isEmpty {
                        out.append(contentsOf: content.components(separatedBy: "\n"))
                        out.append("")
                    }
                    out.append("</div>")
                }
                out.append("</div>")
                i = end
                continue
            }
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = t.hasPrefix("```") ? "```" : "~~~"
                out.append(raw)
                i += 1
                while i < lines.count {
                    out.append(lines[i])
                    let done = lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(marker)
                    i += 1
                    if done { break }
                }
                continue
            }
            out.append(raw)
            i += 1
        }
        markdown = out.joined(separator: "\n")
    }

    private static func transformFragmentLists(_ markdown: inout String) {
        let lines = markdown.components(separatedBy: "\n")
        guard let re = try? NSRegularExpression(pattern: #"^(\s*)([-*+]|\d+[.)])\s+(.+)$"#) else { return }
        var out: [String] = []
        var i = 0
        var inFence = false
        var fenceMarker = ""
        func match(_ line: String) -> (indent: String, indentCount: Int, marker: String, content: String)? {
            let ns = line as NSString
            guard let m = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) else { return nil }
            let indent = ns.substring(with: m.range(at: 1))
            let count = indent.reduce(0) { $0 + ($1 == "\t" ? 4 : 1) }
            let rawMarker = ns.substring(with: m.range(at: 2))
            let normalized = rawMarker.first?.isNumber == true ? "1)" : "*"
            return (indent, count, normalized, ns.substring(with: m.range(at: 3)))
        }
        func render(_ nodes: [FragmentListNode]) -> String {
            var html = ""
            var idx = 0
            while idx < nodes.count {
                let marker = nodes[idx].marker
                let tag = marker == "1)" ? "ol" : "ul"
                var group: [FragmentListNode] = []
                while idx < nodes.count, nodes[idx].marker == marker {
                    group.append(nodes[idx])
                    idx += 1
                }
                html += "<\(tag) class=\"marp-fragment-list\">"
                for node in group {
                    var inner = inlineMarkdownHTML(node.content)
                    if !node.children.isEmpty { inner += render(node.children) }
                    html += "<li class=\"fragment\">\(inner)</li>"
                }
                html += "</\(tag)>"
            }
            return html
        }
        while i < lines.count {
            let line = lines[i]
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line)
                i += 1
                continue
            }
            if !inFence, let first = match(line) {
                var roots: [FragmentListNode] = []
                var stack: [(indent: Int, node: FragmentListNode)] = []
                var j = i
                let baseIndent = first.indentCount
                while j < lines.count {
                    let nextTrim = lines[j].trimmingCharacters(in: .whitespaces)
                    if nextTrim.hasPrefix("```") || nextTrim.hasPrefix("~~~") { break }
                    guard let m = match(lines[j]), m.indentCount >= baseIndent else { break }
                    let node = FragmentListNode(marker: m.marker, content: m.content)
                    while let top = stack.last, top.indent >= m.indentCount {
                        stack.removeLast()
                    }
                    if let parent = stack.last {
                        parent.node.children.append(node)
                    } else {
                        roots.append(node)
                    }
                    stack.append((m.indentCount, node))
                    j += 1
                }
                out.append(render(roots))
                out.append("")
                i = j
                continue
            }
            out.append(line)
            i += 1
        }
        markdown = out.joined(separator: "\n")
    }

    /// Parse fence info like `ts maxHeight=320 lineNumbers src=./a.ts#L1-L10 group=api`
    /// and apply src inclusion; custom attrs are removed from the info string
    /// and later applied to cmark's `<code>` tag.
    private static func transformCodeFences(_ markdown: inout String, baseURL: URL?) -> [[String: String]] {
        let lines = markdown.components(separatedBy: "\n")
        var out: [String] = []
        var attrsQueue: [[String: String]] = []
        var i = 0
        while i < lines.count {
            let line = lines[i]
            let t = line.trimmingCharacters(in: .whitespaces)
            guard let fenceChar = t.first, (fenceChar == "`" || fenceChar == "~"), t.count >= 3 else {
                out.append(line); i += 1; continue
            }
            let fenceLen = t.prefix(while: { $0 == fenceChar }).count
            guard fenceLen >= 3 else { out.append(line); i += 1; continue }
            let info = String(t.dropFirst(fenceLen)).trimmingCharacters(in: .whitespaces)
            let parts = info.split(whereSeparator: { $0 == " " || $0 == "\t" }).map(String.init)
            let lang = parts.first ?? ""
            var attrs: [String: String] = [:]
            for token in parts.dropFirst() {
                if token == "lineNumbers" || token == "linenumbers" {
                    attrs["lineNumbers"] = ""
                } else if token.hasPrefix("{") && token.hasSuffix("}") && token.count > 2 {
                    // Slidev-style magic line highlight: ```ts {1-2|3|5}
                    attrs["lineNumbers"] = String(token.dropFirst().dropLast())
                } else if let eq = token.firstIndex(of: "=") {
                    let k = String(token[..<eq])
                    var v = String(token[token.index(after: eq)...])
                    if v.count >= 2, (v.hasPrefix("\"") || v.hasPrefix("'")), v.hasSuffix(String(v.first!)) {
                        v = String(v.dropFirst().dropLast())
                    }
                    switch k {
                    case "maxHeight": attrs["maxHeight"] = v
                    case "lineNumbers": attrs["lineNumbers"] = v
                    case "src": attrs["src"] = v
                    case "group": attrs["group"] = v
                    case "title": attrs["title"] = v
                    default: break
                    }
                }
            }
            // Find closing fence.
            var j = i + 1
            var body: [String] = []
            var closed = false
            while j < lines.count {
                let candidate = lines[j].trimmingCharacters(in: .whitespaces)
                if candidate.count >= fenceLen, candidate.allSatisfy({ $0 == fenceChar }) {
                    closed = true; break
                }
                body.append(lines[j]); j += 1
            }
            if attrs.isEmpty {
                out.append(contentsOf: lines[i...(closed ? j : lines.count - 1)])
                // Keep one queue entry per code fence so applyCodeBlockAttrs
                // indexes match even when plain blocks precede attributed ones.
                attrsQueue.append([:])
                i = closed ? j + 1 : lines.count
                continue
            }
            if let src = attrs["src"], !src.isEmpty {
                body = Self.loadLocalCodeSnippet(src, baseURL: baseURL)
            }
            let openFence = String(repeating: String(fenceChar), count: fenceLen) + (lang.isEmpty ? "" : lang)
            out.append(openFence)
            out.append(contentsOf: body)
            if closed { out.append(lines[j]) }
            attrsQueue.append(attrs)
            i = closed ? j + 1 : lines.count
        }
        markdown = out.joined(separator: "\n")
        return attrsQueue
    }

    private static func loadLocalCodeSnippet(_ spec: String, baseURL: URL?) -> [String] {
        var pathPart = spec
        var rangeSpec: String?
        if let hash = spec.firstIndex(of: "#") {
            pathPart = String(spec[..<hash])
            rangeSpec = String(spec[spec.index(after: hash)...])
        }
        guard let baseURL, !pathPart.hasPrefix("/") else {
            return ["// 找不到本地代码文件（需要相对路径，基于文档目录）: \(spec)", "// Local code file not found (use a relative path): \(spec)"]
        }
        let baseDir = baseURL.deletingLastPathComponent().standardizedFileURL
        let target = baseDir.appendingPathComponent(pathPart).standardizedFileURL
        guard target.path.hasPrefix(baseDir.path + "/"), target.path != baseDir.path else {
            return ["// 不允许访问文档目录之外的文件: \(spec)", "// Refusing to read outside the document folder: \(spec)"]
        }
        guard let content = try? String(contentsOf: target, encoding: .utf8) else {
            return ["// 找不到本地代码文件: \(spec)", "// Local code file not found: \(spec)"]
        }
        var lines = content.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        if lines.last == "" { lines.removeLast() }
        if let rangeSpec {
            func bound(_ sub: Substring) -> Int? {
                let cleaned = sub.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "L", with: "")
                    .replacingOccurrences(of: "l", with: "")
                return Int(cleaned)
            }
            let bounds = rangeSpec.split(separator: "-")
            if let a = bounds.first.flatMap({ bound($0) }) {
                let b = bounds.count > 1 ? (bound(bounds[1]) ?? a) : a
                let lo = max(0, a - 1), hi = min(lines.count - 1, max(lo, b - 1))
                if lo <= hi { lines = Array(lines[lo...hi]) } else { lines = [] }
            }
        }
        return lines
    }

    /// Group `<pre><code data-code-group="name">` blocks into a tabbed UI.
    private static func applyCodeGroups(to html: String) -> String {
        guard let re = try? NSRegularExpression(pattern: "(?s)<pre[^>]*><code[^>]*data-code-group=\"([^\"]+)\"[^>]*>.*?</code></pre>", options: []) else { return html }
        let ns = html as NSString
        let matches = re.matches(in: html, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return html }
        func groupOf(_ tag: String) -> String {
            guard let r = tag.range(of: "data-code-group=\"") else { return "" }
            let rest = tag[r.upperBound...]
            guard let end = rest.firstIndex(of: "\"") else { return "" }
            return String(rest[..<end])
        }
        var byGroup: [String: [NSTextCheckingResult]] = [:]
        for m in matches { byGroup[groupOf(ns.substring(with: m.range)), default: []].append(m) }
        var firstMatchIndex: [String: Int] = [:]
        for (group, list) in byGroup { if let f = list.first { firstMatchIndex[group] = f.range.location } }
        var out = ""
        var cursor = 0
        for m in matches {
            let tag = ns.substring(with: m.range)
            let group = groupOf(tag)
            out += ns.substring(with: NSRange(location: cursor, length: m.range.location - cursor))
            if firstMatchIndex[group] == m.range.location, let list = byGroup[group], list.count > 1 {
                var tabs = "<div class=\"muyan-code-tabs\" data-group=\"\(escapeHTML(group))\"><div class=\"muyan-code-tab-bar\">"
                var panels = ""
                for (idx, block) in list.enumerated() {
                    let blockTag = ns.substring(with: block.range)
                    var label = "代码"
                    if let r = blockTag.range(of: "data-code-title=\"") {
                        let rest = blockTag[r.upperBound...]
                        if let e = rest.firstIndex(of: "\"") { label = String(rest[..<e]) }
                    } else if let r = blockTag.range(of: "class=\"language-") {
                        let rest = blockTag[r.upperBound...]
                        if let e = rest.firstIndex(of: "\"") { label = String(rest[..<e]) }
                    }
                    let active = idx == 0 ? " active" : ""
                    tabs += "<button type=\"button\" class=\"muyan-code-tab-btn\(active)\" onclick=\"MuyanCodeTabs.select(this,\(idx))\">\(escapeHTML(label))</button>"
                    panels += "<div class=\"muyan-code-tab-panel\(active)\">\(blockTag)</div>"
                }
                tabs += "</div>" + panels + "</div>"
                out += tabs
            }
            cursor = m.range.location + m.range.length
        }
        out += ns.substring(with: NSRange(location: cursor, length: ns.length - cursor))
        return out
    }

    private static func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
         .replacingOccurrences(of: "<", with: "&lt;")
         .replacingOccurrences(of: ">", with: "&gt;")
         .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func applyCodeBlockAttrs(_ queue: [[String: String]], to html: String) -> String {
        guard let re = try? NSRegularExpression(pattern: "<pre(?: [^>]*)?><code(?: [^>]*)?>") else { return html }
        let ns = html as NSString
        let matches = re.matches(in: html, range: NSRange(location: 0, length: ns.length))
        var result = html
        for (idx, m) in matches.enumerated().reversed() where idx < queue.count {
            let attrs = queue[idx]
            var additions = ""
            if let lv = attrs["lineNumbers"] {
                if lv.isEmpty { additions += " data-line-numbers" }
                else { additions += " data-line-numbers=\"\(lv.replacingOccurrences(of: "\"", with: ""))\"" }
            }
            if let mh = attrs["maxHeight"], let n = Int(mh), n > 0 {
                additions += " style=\"display:block;max-height:\(n)px;overflow:auto;\""
            }
            if let g = attrs["group"], !g.isEmpty {
                additions += " data-code-group=\"\(g.replacingOccurrences(of: "\"", with: ""))\""
            }
            if let t = attrs["title"], !t.isEmpty {
                additions += " data-code-title=\"\(t.replacingOccurrences(of: "\"", with: ""))\""
            }
            guard !additions.isEmpty else { continue }
            var tag = ns.substring(with: m.range)
            tag = String(tag.dropLast()) + additions + ">"
            result = (result as NSString).replacingCharacters(in: m.range, with: tag)
        }
        return result
    }

    /// Slidev-style block frontmatter: a ```yaml block at the very beginning of
    /// slide content defines that slide's frontmatter. Lines are blanked so
    /// source line mapping stays stable.
    private static func extractBlockFrontmatter(_ slideLines: inout [String]) -> [String: String]? {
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
        for (k, v) in obj { out[k] = directiveString(v) }
        for i in start...end { slideLines[i] = "" }
        return out
    }

    private static func addClass(_ cls: String, to meta: inout [String: String]) {
        let existing = meta["class"] ?? ""
        if existing.split(separator: " ").map(String.init).contains(cls) { return }
        meta["class"] = existing.isEmpty ? cls : existing + " " + cls
    }

    /// Extract Marp `![bg ...](url)` lines from a slide and remove them.
    private static func extractBackgroundImages(_ markdown: inout String) -> [BackgroundSpec] {
        let pattern = try! NSRegularExpression(pattern: #"^\s*!\[bg(?:\s+([^\]]*))?\]\(\s*([^)]+?)\s*\)\s*$"#)
        var specs: [BackgroundSpec] = []
        var out: [String] = []
        var inFence = false
        var fenceMarker = ""
        for line in markdown.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                out.append(line)
                continue
            }
            if !inFence {
                let ns = line as NSString
                if let m = pattern.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) {
                    let opts = m.range(at: 1).location == NSNotFound ? "" : ns.substring(with: m.range(at: 1))
                    let url = ns.substring(with: m.range(at: 2)).trimmingCharacters(in: .whitespaces)
                    specs.append(parseBackgroundOptions(opts, url: cleanCSSURL(url)))
                    continue
                }
            }
            out.append(line)
        }
        markdown = out.joined(separator: "\n")
        return specs
    }

    private static func parseBackgroundOptions(_ raw: String, url: String) -> BackgroundSpec {
        var side: String?
        var percent: Int?
        var size: String?
        var vertical = false
        for token in raw.split(whereSeparator: { $0 == " " || $0 == "\t" }) {
            let t = token.lowercased()
            if t == "left" || t == "right" {
                side = t
            } else if t.hasPrefix("left:") || t.hasPrefix("right:") {
                let parts = t.split(separator: ":")
                side = String(parts[0])
                if parts.count > 1, let n = Int(parts[1].replacingOccurrences(of: "%", with: "")) {
                    percent = min(90, max(10, n))
                }
            } else if t == "vertical" {
                vertical = true
            } else if ["cover", "contain", "fit", "auto"].contains(t) {
                size = t == "fit" ? "contain" : t
            } else if t.hasSuffix("%"), let _ = Int(t.dropLast()) {
                size = String(token)
            }
        }
        return BackgroundSpec(url: url, side: side, percent: percent, size: size, vertical: vertical)
    }

    private static func escapedCSSURL(_ url: String) -> String {
        url.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
            .replacingOccurrences(of: "\"", with: "%22")
    }

    private static func applyBackgroundImages(_ specs: [BackgroundSpec], to meta: inout [String: String]) -> String {
        guard !specs.isEmpty else { return "" }
        if specs.count == 1, specs[0].side == nil {
            let s = specs[0]
            meta["data-background-image"] = s.url
            meta["data-background-size"] = s.size ?? "cover"
            meta["data-background-position"] = "center"
            return ""
        }
        let hasSplit = specs.contains { $0.side != nil }
        let vertical = specs.contains { $0.vertical }
        let distinctSides = Set(specs.compactMap { $0.side })
        if hasSplit && distinctSides.count > 1 {
            // Both left and right panes (Marp split backgrounds).
            addClass("marp-has-bg", to: &meta)
            if vertical { addClass("marp-bg-vertical", to: &meta) }
            var paneHTML = ""
            var styles: [String] = []
            for side in ["left", "right"] {
                let group = specs.filter { $0.side == side }
                guard !group.isEmpty else { continue }
                let pct = group.compactMap { $0.percent }.last ?? 50
                let varName = side == "left" ? "--marp-split-left" : "--marp-split-right"
                styles.append("\(varName):\(pct)%")
                var images = ""
                for spec in group {
                    let bgURL = escapedCSSURL(spec.url)
                    let size = spec.size ?? "cover"
                    images += "<div class=\"marp-bg-image\" style=\"background-image:url('\(bgURL)');background-size:\(size)\"></div>"
                }
                paneHTML += "<div class=\"marp-bg-pane marp-bg-pane-\(side)\" style=\"top:0;bottom:0;\(side == "left" ? "left:0" : "right:0");width:var(\(varName));\">\(images)</div>"
            }
            if !styles.isEmpty {
                let existingStyle = meta["style"] ?? ""
                let varPart = styles.joined(separator: ";")
                meta["style"] = existingStyle.isEmpty ? varPart : existingStyle + ";" + varPart
            }
            return paneHTML
        }
        if hasSplit {
            let side = specs.reversed().compactMap { $0.side }.first ?? "left"
            let pct = specs.reversed().compactMap { $0.percent }.first ?? 50
            let chosen = specs.filter { $0.side == side || $0.side == nil }
            addClass("marp-bg-\(side)", to: &meta)
            addClass("marp-has-bg", to: &meta)
            if vertical { addClass("marp-bg-vertical", to: &meta) }
            let existingStyle = meta["style"] ?? ""
            let varPart = "--marp-split:\(pct)%"
            meta["style"] = existingStyle.isEmpty ? varPart : existingStyle + ";" + varPart
            var images = ""
            for spec in chosen {
                let bgURL = escapedCSSURL(spec.url)
                let size = spec.size ?? "cover"
                images += "<div class=\"marp-bg-image\" style=\"background-image:url('" + bgURL + "');background-size:\(size)\"></div>"
            }
            return "<div class=\"marp-bg-pane\">\(images)</div>"
        }
        addClass("marp-has-bg", to: &meta)
        if vertical { addClass("marp-bg-vertical", to: &meta) }
        var images = ""
        for spec in specs {
            let bgURL = escapedCSSURL(spec.url)
            let size = spec.size ?? "cover"
            images += "<div class=\"marp-bg-image\" style=\"background-image:url('" + bgURL + "');background-size:\(size)\"></div>"
        }
        return "<div class=\"marp-bg-pane marp-bg-full\">\(images)</div>"
    }

    private static func extractScopedStyles(_ markdown: inout String, into styles: inout [String]) {
        let pattern = try! NSRegularExpression(pattern: #"<style\s+scoped[^>]*>(.*?)</style>"#,
                                               options: [.caseInsensitive, .dotMatchesLineSeparators])
        let ns = markdown as NSString
        let matches = pattern.matches(in: markdown, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return }
        var result = markdown as NSString
        for m in matches.reversed() {
            if m.numberOfRanges > 1 { styles.insert(result.substring(with: m.range(at: 1)), at: 0) }
            result = result.replacingCharacters(in: m.range, with: "") as NSString
        }
        markdown = result as String
    }

    private static func scopeCSS(_ css: String, scope: String) -> String {
        scopeRuleList(css, scope: scope)
    }

    /// Scope selectors while preserving grouping at-rules (@media/@supports)
    /// and leaving @keyframes/@font-face bodies untouched.
    private static func scopeRuleList(_ css: String, scope: String) -> String {
        let ns = css as NSString
        var out = ""
        var cursor = 0
        func nextSpecial(from start: Int) -> (index: Int, char: unichar)? {
            var i = start
            while i < ns.length {
                let c = ns.character(at: i)
                if c == 123 || c == 59 || c == 125 { return (i, c) } // { ; }
                if c == 47 && i + 1 < ns.length && ns.character(at: i + 1) == 42 { // /*
                    let commentEnd = ns.range(of: "*/", options: [], range: NSRange(location: i + 2, length: ns.length - i - 2))
                    if commentEnd.location != NSNotFound { i = NSMaxRange(commentEnd); continue }
                    break
                }
                i += 1
            }
            return nil
        }
        while cursor < ns.length {
            guard let hit = nextSpecial(from: cursor) else {
                out += ns.substring(from: cursor)
                break
            }
            if hit.char == 59 { // declaration / at-rule ending with ;
                out += ns.substring(with: NSRange(location: cursor, length: hit.index - cursor + 1))
                cursor = hit.index + 1
                continue
            }
            if hit.char == 125 { // stray }
                out += ns.substring(with: NSRange(location: cursor, length: hit.index - cursor + 1))
                cursor = hit.index + 1
                continue
            }
            let prelude = ns.substring(with: NSRange(location: cursor, length: hit.index - cursor))
            // Find matching }
            var depth = 1
            var j = hit.index + 1
            while j < ns.length && depth > 0 {
                let c = ns.character(at: j)
                if c == 123 { depth += 1 }
                else if c == 125 { depth -= 1 }
                j += 1
            }
            guard depth == 0 else {
                out += ns.substring(from: cursor)
                break
            }
            let inner = ns.substring(with: NSRange(location: hit.index + 1, length: j - hit.index - 2))
            let trimmed = prelude.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.hasPrefix("@media") || trimmed.hasPrefix("@supports") || trimmed.hasPrefix("@container") || trimmed.hasPrefix("@layer") {
                out += prelude + "{" + scopeRuleList(inner, scope: scope) + "}"
            } else if trimmed.hasPrefix("@keyframes") || trimmed.hasPrefix("@-webkit-keyframes")
                        || trimmed.hasPrefix("@font-face") || trimmed.hasPrefix("@page")
                        || trimmed.hasPrefix("@property") || trimmed.hasPrefix("@import")
                        || trimmed.hasPrefix("@charset") {
                out += prelude + "{" + inner + "}"
            } else {
                out += scopeSelectors(prelude, scope: scope) + "{" + inner + "}"
            }
            cursor = j
        }
        return out
    }

    private static func scopeSelectors(_ prelude: String, scope: String) -> String {
        return prelude
            .split(separator: ",")
            .map { sel -> String in
                let t = sel.trimmingCharacters(in: .whitespacesAndNewlines)
                if t == "section" { return ".reveal section.\(scope)" }
                if t == ":root" { return ".reveal section.\(scope)" }
                if t.hasPrefix("section") {
                    let rest = String(t.dropFirst(7))
                    if rest.isEmpty || rest.hasPrefix(".") || rest.hasPrefix(":") || rest.hasPrefix("#") || rest.hasPrefix(" ") || rest.hasPrefix(">") {
                        return ".reveal section.\(scope)" + rest
                    }
                }
                return ".reveal section.\(scope) " + t
            }
            .joined(separator: ", ")
    }

    /// Parse a Marp directive comment body (YAML) into string values. Returns
    /// nil when the comment doesn't look like a directive (plain notes).
    static func parseMarpDirectiveComment(_ comment: String) -> [String: String]? {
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
            return marpLocalDirectiveKeys.contains(base)
        }.count
        guard knownCount > 0 else { return nil }
        var out: [String: String] = [:]
        for (k, v) in obj {
            out[k] = directiveString(v)
        }
        return out
    }

    private static func directiveString(_ value: Any) -> String {
        if let s = value as? String { return s }
        if let b = value as? Bool { return b ? "true" : "false" }
        if let n = value as? NSNumber { return n.stringValue }
        if let arr = value as? [Any] { return arr.map { directiveString($0) }.joined(separator: ", ") }
        if value is NSNull { return "" }
        return "\(value)"
    }

    private static func cleanCSSURL(_ value: String) -> String {
        var v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.hasPrefix("url("), v.hasSuffix(")") {
            v = String(v.dropFirst(4).dropLast()).trimmingCharacters(in: .whitespaces)
            if v.count >= 2, (v.hasPrefix("\"") || v.hasPrefix("'")),
               let first = v.first, v.hasSuffix(String(first)) {
                v = String(v.dropFirst().dropLast())
            }
        }
        return v
    }

    private static func inlineMarkdownHTML(_ text: String) -> String {
        var h = Self.cmarkToHTML(text).trimmingCharacters(in: .whitespacesAndNewlines)
        h = h.replacingOccurrences(of: "<p(?: [^>]*)?>", with: "", options: .regularExpression)
        h = h.replacingOccurrences(of: "</p>", with: "", options: .regularExpression)
        return h.trimmingCharacters(in: .newlines).replacingOccurrences(of: "\n", with: " ")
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

    private static func headingLevel(_ line: String) -> Int? {
        let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
        let hashes = trimmed.prefix(while: { $0 == "#" })
        guard (1...6).contains(hashes.count) else { return nil }
        let rest = trimmed.dropFirst(hashes.count)
        guard let next = rest.first, next == " " || next == "\t" else { return nil }
        return hashes.count
    }

    private static func applyHeadingDivider(lines: [String], levels: Set<Int>) -> [String] {
        var out: [String] = []
        var inFence = false
        var fenceMarker = ""
        var hasContent = false
        for line in lines {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence {
                    inFence = true
                    fenceMarker = marker
                } else if marker == fenceMarker {
                    inFence = false
                }
                out.append(line)
                hasContent = true
                continue
            }
            if !inFence, let level = headingLevel(line), levels.contains(level) {
                if hasContent {
                    out.append("---")
                    hasContent = false
                }
            }
            out.append(line)
            if !t.isEmpty { hasContent = true }
        }
        return out
    }

    /// Rewrite selected keys of the leading YAML frontmatter, preserving
    /// everything else (keys, comments, body). Creates the block when the
    /// file has none. Used by the "theme & transition" switcher.
    public static func updateFrontmatter(in text: String, updates: [String: String]) -> String {
        guard !updates.isEmpty else { return text }
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var lines = normalized.components(separatedBy: "\n")
        var remaining = updates

        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            // Existing block: patch matching "key:" lines, append the rest.
            var i = 1
            while i < close {
                let line = lines[i]
                let key = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init)?
                    .trimmingCharacters(in: .whitespaces) ?? ""
                if let newValue = remaining[key] {
                    lines[i] = "\(key): \(newValue)"
                    remaining.removeValue(forKey: key)
                }
                i += 1
            }
            if !remaining.isEmpty {
                // keep insertion order stable for readability
                let adds = remaining.keys.sorted().map { "\($0): \(remaining[$0]!)" }
                lines.insert(contentsOf: adds, at: close)
            }
        } else {
            let adds = updates.keys.sorted().map { "\($0): \(updates[$0]!)" }
            lines.insert(contentsOf: ["---"] + adds + ["---", ""], at: 0)
        }
        return lines.joined(separator: "\n")
    }

    static func hasMuyanDeckBlock(in text: String) -> Bool {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        guard lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) else { return false }
        return (1..<close).contains { lines[$0].trimmingCharacters(in: .whitespaces) == "muyan:" }
    }

    /// Update fields inside the document's `muyan:` frontmatter block.
    static func updateMuyanDeckFields(in text: String, updates: [String: String]) -> String {
        guard !updates.isEmpty else { return text }
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var lines = normalized.components(separatedBy: "\n")
        guard lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) else {
            return text
        }
        guard let mi = (1..<close).first(where: { lines[$0].trimmingCharacters(in: .whitespaces) == "muyan:" }) else {
            return text
        }
        var end = mi + 1
        while end < close {
            let l = lines[end]
            if l.hasPrefix(" ") || l.hasPrefix("\t") || l.trimmingCharacters(in: .whitespaces).isEmpty { end += 1 }
            else { break }
        }
        for key in updates.keys.sorted() {
            let value = updates[key]!
            let needsQuote = key == "size" || value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
            let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
            let newLine = "  \(key): \(rendered)"
            var replaced = false
            if end > mi + 1 {
                for i in (mi + 1)..<end {
                    let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
                    if trimmed.hasPrefix("\(key):") || trimmed == "\(key):" {
                        lines[i] = newLine
                        replaced = true
                    }
                }
            }
            if !replaced {
                var insertAt = end
                while insertAt > mi + 1 && lines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty { insertAt -= 1 }
                lines.insert(newLine, at: insertAt)
                end += 1
                let hasVersion = (mi + 1) < end && lines[(mi + 1)..<end].contains { $0.trimmingCharacters(in: .whitespaces).hasPrefix("version:") }
                if !hasVersion {
                    lines.insert("  version: 1", at: mi + 1)
                    end += 1
                }
            }
        }
        return lines.joined(separator: "\n")
    }

    /// Update deck config preferring the canonical `muyan:` block when present,
    /// falling back to top-level frontmatter for legacy documents / keys.
    static func updateDeckConfig(in text: String, updates: [String: String]) -> String {
        var upd = updates
        if upd["slideNumber"] == "" { upd["slideNumber"] = "false" }
        guard hasMuyanDeckBlock(in: text) else {
            return updateFrontmatter(in: text, updates: upd)
        }
        if upd["width"] != nil || upd["height"] != nil {
            // Derive current size from the document if caller changes only one axis.
            let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
            let lines = normalized.components(separatedBy: "\n")
            var w = 1280, h = 720
            for line in lines.dropFirst() {
                let t = line.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("width:") { if let v = Int(t.dropFirst(6).trimmingCharacters(in: .whitespaces)) { w = v } }
                if t.hasPrefix("height:") { if let v = Int(t.dropFirst(7).trimmingCharacters(in: .whitespaces)) { h = v } }
            }
            if let sw = upd["width"], let v = Int(sw) { w = v }
            if let sh = upd["height"], let v = Int(sh) { h = v }
            upd.removeValue(forKey: "width"); upd.removeValue(forKey: "height")
            upd["size"] = "\(w)x\(h)"
        }
        if upd["slideNumber"] == "" { upd["slideNumber"] = "false" }
        let supported: Set<String> = MuyanDirectiveParser.deckKeys.subtracting(["version", "globalLayers", "defaults", "advanced"])
        var inside: [String: String] = [:]
        var outside: [String: String] = [:]
        for (k, v) in upd {
            if supported.contains(k) { inside[k] = v } else { outside[k] = v }
        }
        var out = text
        if !outside.isEmpty { out = updateFrontmatter(in: out, updates: outside) }
        if !inside.isEmpty { out = updateMuyanDeckFields(in: out, updates: inside) }
        return out
    }

    /// Slide content ranges (first..last content line, separators excluded).
    private static func slideGroups(in lines: [String], bodyStart: Int) -> [Range<Int>] {
        func isSep(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.first == "-" && t.count >= 2 && t.allSatisfy { $0 == "-" }
        }
        var groups: [Range<Int>] = []
        var start = bodyStart
        var hasContent = false
        for li in bodyStart..<lines.count {
            if isSep(lines[li]) {
                if hasContent { groups.append(start..<li) }
                start = li + 1
                hasContent = false
            } else if !lines[li].trimmingCharacters(in: .whitespaces).isEmpty {
                hasContent = true
            }
        }
        if hasContent { groups.append(start..<lines.count) }
        return groups.map { range in
            var lo = range.lowerBound
            var hi = range.upperBound
            while lo < hi, lines[lo].trimmingCharacters(in: .whitespaces).isEmpty { lo += 1 }
            while hi > lo, lines[hi - 1].trimmingCharacters(in: .whitespaces).isEmpty { hi -= 1 }
            return lo..<hi
        }
    }

    private static func splitForEdit(_ text: String) -> (lines: [String], bodyStart: Int) {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        var bodyStart = 0
        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            bodyStart = close + 1
        }
        return (lines, bodyStart)
    }

    /// Source of one slide (separators excluded) — for the in-talk page editor.
    public static func slideSource(_ index: Int, in text: String) -> String? {
        let (lines, bodyStart) = splitForEdit(text)
        let groups = slideGroups(in: lines, bodyStart: bodyStart)
        guard groups.indices.contains(index) else { return nil }
        return lines[groups[index]].joined(separator: "\n")
    }

    /// Replace ONLY that slide's block; frontmatter, separators and every
    /// other slide stay byte-identical.
    public static func replaceSlide(_ index: Int, with newSource: String, in text: String) -> String {
        let (lines, bodyStart) = splitForEdit(text)
        let groups = slideGroups(in: lines, bodyStart: bodyStart)
        guard groups.indices.contains(index) else { return text }
        let range = groups[index]
        var replacement = newSource.replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n")
        while let first = replacement.first, first.trimmingCharacters(in: .whitespaces).isEmpty {
            replacement.removeFirst()
        }
        while let last = replacement.last, last.trimmingCharacters(in: .whitespaces).isEmpty {
            replacement.removeLast()
        }
        let kept = Array(lines[0..<range.lowerBound]) + replacement + Array(lines[range.upperBound...])
        var out = kept.joined(separator: "\n")
        let hadTrailingNewline = text.hasSuffix("\n")
        while out.hasSuffix("\n") { out.removeLast() }
        return hadTrailingNewline ? out + "\n" : out
    }

    /// True when a slide starts (after blank lines / HTML comments) with a
    /// closed ```muyan block.
    static func slideHasMuyanBlock(_ index: Int, in text: String) -> Bool {
        guard let src = slideSource(index, in: text) else { return false }
        let lines = src.components(separatedBy: "\n")
        var i = 0
        var inComment = false
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            if inComment {
                if t.contains("-->") { inComment = false }
                i += 1; continue
            }
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("<!--") {
                if !t.contains("-->") { inComment = true }
                i += 1; continue
            }
            return t == "```muyan"
        }
        return false
    }

    private static func muyanBlockLineRange(in lines: [String]) -> (open: Int, close: Int)? {
        var i = 0
        var inComment = false
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            if inComment {
                if t.contains("-->") { inComment = false }
                i += 1; continue
            }
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("<!--") {
                if !t.contains("-->") { inComment = true }
                i += 1; continue
            }
            guard t == "```muyan" else { return nil }
            var j = i + 1
            while j < lines.count {
                if lines[j].trimmingCharacters(in: .whitespaces) == "```" { return (i, j) }
                j += 1
            }
            return nil
        }
        return nil
    }

    /// Update/remove one scalar field in the target slide's ```muyan block.
    static func updateMuyanSlideField(slideIndex: Int, key: String, value: String?, in text: String) -> String {
        guard let src = slideSource(slideIndex, in: text) else { return text }
        var lines = src.components(separatedBy: "\n")
        guard let r = muyanBlockLineRange(in: lines) else { return text }
        var body = Array(lines[(r.open + 1)..<r.close])
        var replaced = false
        var kept: [String] = []
        for line in body {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("\(key):") || t == "\(key):" {
                if let value, !replaced {
                    let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
                    let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
                    kept.append("\(key): \(rendered)")
                    replaced = true
                }
                // skip old line(s) for this scalar key
                continue
            }
            kept.append(line)
        }
        if !replaced, let value {
            let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
            let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
            kept.insert("\(key): \(rendered)", at: 0)
        }
        body = kept
        lines = Array(lines[0...(r.open)]) + body + Array(lines[r.close...])
        return replaceSlide(slideIndex, with: lines.joined(separator: "\n"), in: text)
    }

    /// Resolve a `background:` mapping that writes more than one of
    /// color/image/gradient by keeping the highest-priority one
    /// (gradient > image > color) and removing the shadowed simple lines.
    static func fixMuyanBackgroundConflicts(in text: String) -> String {
        var lines = text.components(separatedBy: "\n")
        var inMuyan = false
        var remove = Set<Int>()
        var i = 0
        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            if trimmed == "```muyan" { inMuyan = true; i += 1; continue }
            if inMuyan && trimmed == "```" { inMuyan = false; i += 1; continue }
            guard inMuyan else { i += 1; continue }
            if trimmed == "background:" {
                let bgIndent = lines[i].prefix { $0 == " " || $0 == "\t" }.count
                var entries: [(key: String, idx: Int)] = []
                var childIndent: Int?
                var j = i + 1
                while j < lines.count {
                    let l = lines[j]
                    let t = l.trimmingCharacters(in: .whitespaces)
                    if t.isEmpty { j += 1; continue }
                    let ind = l.prefix { $0 == " " || $0 == "\t" }.count
                    if ind <= bgIndent || t.hasPrefix("```") { break }
                    if childIndent == nil { childIndent = ind }
                    if ind == childIndent, let colon = t.firstIndex(of: ":") {
                        let k = t[..<colon].trimmingCharacters(in: .whitespaces)
                        if k == "color" || k == "image" || k == "gradient" {
                            entries.append((k, j))
                        }
                    }
                    j += 1
                }
                if entries.count > 1 {
                    let hasGradient = entries.contains { $0.key == "gradient" }
                    let hasImage = entries.contains { $0.key == "image" }
                    let keep = hasGradient ? "gradient" : (hasImage ? "image" : "color")
                    for e in entries where e.key != keep { remove.insert(e.idx) }
                }
                i = j
                continue
            }
            i += 1
        }
        guard !remove.isEmpty else { return text }
        let out = lines.enumerated().filter { !remove.contains($0.offset) }.map(\.element)
        return out.joined(separator: "\n")
    }

    /// Quote unquoted `size: 16:9` / `size: 1280x720` lines inside the deck
    /// `muyan:` frontmatter block. Returns the same string when nothing changes.
    static func fixMuyanSizeQuotes(in text: String) -> String {
        var lines = text.components(separatedBy: "\n")
        guard lines.first?.trimmingCharacters(in: .whitespaces) == "---" else { return text }
        var end = -1
        for i in 1..<lines.count where lines[i].trimmingCharacters(in: .whitespaces) == "---" { end = i; break }
        guard end > 0 else { return text }
        var muyanStart = -1
        for i in 1..<end where lines[i].trimmingCharacters(in: .whitespaces) == "muyan:" { muyanStart = i; break }
        guard muyanStart >= 0 else { return text }
        var changed = false
        var i = muyanStart + 1
        while i < end {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty && !line.hasPrefix(" ") && !line.hasPrefix("\t") { break }
            if let colon = trimmed.firstIndex(of: ":") {
                let key = trimmed[..<colon].trimmingCharacters(in: .whitespaces)
                if key == "size" {
                    var raw = trimmed[trimmed.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                    var comment = ""
                    if let hash = raw.firstIndex(of: "#"), !raw.hasPrefix("\"") && !raw.hasPrefix("'") {
                        comment = " " + raw[hash...].trimmingCharacters(in: .whitespaces)
                        raw = raw[..<hash].trimmingCharacters(in: .whitespaces)
                    }
                    let quoted = raw.hasPrefix("\"") || raw.hasPrefix("'") || raw.hasPrefix("[") || raw.hasPrefix("{")
                    if !quoted, raw.range(of: #"^[0-9]+([:xX])[0-9]+$"#, options: .regularExpression) != nil {
                        let indent = line.prefix { $0 == " " || $0 == "\t" }
                        lines[i] = "\(indent)size: \"\(raw)\"\(comment)"
                        changed = true
                    }
                }
            }
            i += 1
        }
        return changed ? lines.joined(separator: "\n") : text
    }

    /// Replace gradient accent values in Muyan/legacy directives with a new
    /// gradient (used by one-click style presets). Body content is untouched.
    static func replaceGradientAccents(in text: String, with gradient: String) -> String {
        guard !gradient.isEmpty else { return text }
        let escaped = gradient.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        var lines = text.components(separatedBy: "\n")
        var inFence = false
        for i in lines.indices {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed == "```muyan" { inFence = true; continue }
            if inFence && trimmed == "```" { inFence = false; continue }
            let indent = String(line.prefix { $0 == " " || $0 == "\t" })
            if inFence && trimmed.hasPrefix("gradient:") {
                lines[i] = "\(indent)gradient: \"\(escaped)\""
                continue
            }
            if trimmed.hasPrefix("backgroundGradient:") || trimmed.hasPrefix("data-background-gradient:") {
                let key = trimmed.hasPrefix("backgroundGradient:") ? "backgroundGradient" : "data-background-gradient"
                lines[i] = "\(indent)\(key): \"\(escaped)\""
                continue
            }
            if line.contains("data-background-gradient=") {
                var l = line
                if let r = l.range(of: #"data-background-gradient="[^"]*""#, options: .regularExpression) {
                    l.replaceSubrange(r, with: "data-background-gradient=\"\(escaped)\"")
                } else if let r = l.range(of: #"data-background-gradient='[^']*'"#, options: .regularExpression) {
                    l.replaceSubrange(r, with: "data-background-gradient=\"\(escaped)\"")
                }
                lines[i] = l
            }
        }
        return lines.joined(separator: "\n")
    }

    /// Enable Muyan autoScaling on a slide, inserting a minimal `muyan` block
    /// when the slide has no directive block yet. Used by preflight's one-click fix.
    static func setAutoScaling(slideIndex: Int, enabled: Bool = true, in text: String) -> String {
        let value = enabled ? "true" : "false"
        if slideHasMuyanBlock(slideIndex, in: text) {
            return updateMuyanSlideField(slideIndex: slideIndex, key: "autoScaling", value: value, in: text)
        }
        if slideHasBlockYaml(slideIndex, in: text) {
            return updateBlockYamlField(slideIndex: slideIndex, key: "autoScaling", value: value, in: text)
        }
        guard let src = slideSource(slideIndex, in: text) else { return text }
        let block = "```muyan\nautoScaling: \(value)\n```\n\n" + src
        return replaceSlide(slideIndex, with: block, in: text)
    }

    /// True when a slide starts (after blanks/comments) with a ```yaml / ```yml
    /// block (Slidev-compatible block frontmatter).
    static func slideHasBlockYaml(_ index: Int, in text: String) -> Bool {
        guard let src = slideSource(index, in: text) else { return false }
        let lines = src.components(separatedBy: "\n")
        var i = 0
        var inComment = false
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            if inComment { if t.contains("-->") { inComment = false }; i += 1; continue }
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("<!--") { if !t.contains("-->") { inComment = true }; i += 1; continue }
            return t == "```yaml" || t == "```yml"
        }
        return false
    }

    private static func blockYamlLineRange(in lines: [String]) -> (open: Int, close: Int)? {
        var i = 0
        var inComment = false
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            if inComment { if t.contains("-->") { inComment = false }; i += 1; continue }
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("<!--") { if !t.contains("-->") { inComment = true }; i += 1; continue }
            guard t == "```yaml" || t == "```yml" else { return nil }
            var j = i + 1
            while j < lines.count {
                if lines[j].trimmingCharacters(in: .whitespaces) == "```" { return (i, j) }
                j += 1
            }
            return nil
        }
        return nil
    }

    static func updateBlockYamlField(slideIndex: Int, key: String, value: String?, in text: String) -> String {
        guard let src = slideSource(slideIndex, in: text) else { return text }
        var lines = src.components(separatedBy: "\n")
        guard let r = blockYamlLineRange(in: lines) else { return text }
        let body = Array(lines[(r.open + 1)..<r.close])
        var kept: [String] = []
        var replaced = false
        for line in body {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("\(key):") || t == "\(key):" {
                if let value, !replaced {
                    let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
                    let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
                    kept.append("\(key): \(rendered)")
                    replaced = true
                }
                continue
            }
            kept.append(line)
        }
        if !replaced, let value {
            let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
            let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
            kept.insert("\(key): \(rendered)", at: 0)
        }
        lines = Array(lines[0...(r.open)]) + kept + Array(lines[r.close...])
        return replaceSlide(slideIndex, with: lines.joined(separator: "\n"), in: text)
    }

    static func updateBlockYamlBackground(slideIndex: Int, colorHex: String?, gradient: String?, in text: String) -> String {
        guard let src = slideSource(slideIndex, in: text) else { return text }
        var lines = src.components(separatedBy: "\n")
        guard let r = blockYamlLineRange(in: lines) else { return text }
        let body = Array(lines[(r.open + 1)..<r.close])
        var kept: [String] = []
        var skipping = false
        for line in body {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("background:") || t.hasPrefix("backgroundGradient:") { skipping = true; continue }
            if skipping {
                if line.hasPrefix(" ") || line.hasPrefix("\t") { continue }
                if t.isEmpty { continue }
                skipping = false
            }
            kept.append(line)
        }
        var newBg: [String] = []
        if let gradient, !gradient.isEmpty {
            let safe = gradient.replacingOccurrences(of: "\"", with: "\\\"")
            newBg = ["backgroundGradient: \"\(safe)\""]
        } else if let colorHex, !colorHex.isEmpty {
            newBg = ["background: \"\(colorHex.replacingOccurrences(of: "\"", with: "\\\""))\""]
        }
        lines = Array(lines[0...(r.open)]) + newBg + kept + Array(lines[r.close...])
        return replaceSlide(slideIndex, with: lines.joined(separator: "\n"), in: text)
    }

    /// Replace the slide's `background:` template with a color or gradient
    /// (nil/empty clears it). Works on canonical ```muyan blocks.
    static func updateMuyanSlideBackground(slideIndex: Int, colorHex: String?, gradient: String?, in text: String) -> String {
        guard let src = slideSource(slideIndex, in: text) else { return text }
        var lines = src.components(separatedBy: "\n")
        guard let r = muyanBlockLineRange(in: lines) else { return text }
        let body = Array(lines[(r.open + 1)..<r.close])
        var kept: [String] = []
        var skipping = false
        for line in body {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("background:") { skipping = true; continue }
            if skipping {
                if line.hasPrefix(" ") || line.hasPrefix("\t") { continue }
                if t.isEmpty { continue }
                skipping = false
            }
            kept.append(line)
        }
        var newBg: [String] = []
        if let gradient, !gradient.isEmpty {
            let safe = gradient.replacingOccurrences(of: "\"", with: "\\\"")
            newBg = ["background:", "  gradient: \"\(safe)\""]
        } else if let colorHex, !colorHex.isEmpty {
            newBg = ["background: \"\(colorHex.replacingOccurrences(of: "\"", with: "\\\""))\""]
        }
        let newBody = newBg + kept
        lines = Array(lines[0...(r.open)]) + newBody + Array(lines[r.close...])
        return replaceSlide(slideIndex, with: lines.joined(separator: "\n"), in: text)
    }

    /// Duplicate a slide's source block right after itself (frontmatter untouched).
    public static func duplicateSlide(at index: Int, in text: String) -> String {
        let (lines, bodyStart) = splitForEdit(text)
        let groups = slideGroups(in: lines, bodyStart: bodyStart)
        guard groups.indices.contains(index) else { return text }
        let src = Array(lines[groups[index]])
        guard !src.isEmpty else { return text }
        var out = lines
        let insertAt = groups[index].upperBound
        out.insert(contentsOf: ["", "---", ""] + src, at: insertAt)
        return out.joined(separator: "\n")
    }

    /// Delete one slide (and its adjacent separator); never deletes the last slide.
    public static func deleteSlide(at index: Int, in text: String) -> String {
        let (lines, bodyStart) = splitForEdit(text)
        let groups = slideGroups(in: lines, bodyStart: bodyStart)
        guard groups.count > 1, groups.indices.contains(index) else { return text }
        var out = lines
        if index < groups.count - 1 {
            let start = groups[index].lowerBound
            let end = groups[index + 1].lowerBound
            out.removeSubrange(start..<end)
        } else {
            let start = groups[index - 1].upperBound
            let end = groups[index].upperBound
            out.removeSubrange(start..<end)
        }
        return out.joined(separator: "\n")
    }

    /// Merge per-slide Reveal attributes (`<!-- .slide: key="value" -->`)
    /// for one slide. Passing nil/empty for a key removes it. Other comments
    /// (speaker notes) and the rest of the deck stay untouched.
    public static func updateSlideMeta(slideIndex: Int, updates: [String: String?], in text: String) -> String {
        guard let src = slideSource(slideIndex, in: text) else { return text }
        let lines = src.components(separatedBy: "\n")
        var meta: [String: String] = [:]
        var metaLines: [Int] = []
        var i = 0
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("<!--"), t.hasSuffix("-->") else { break }
            let inner = String(t.dropFirst(4).dropLast(3)).trimmingCharacters(in: .whitespaces)
            if inner.hasPrefix(".slide:") {
                metaLines.append(i)
                for (k, v) in parseSlideMeta(String(inner.dropFirst(8))) { meta[k] = v }
            }
            i += 1
        }
        for (k, v) in updates {
            if let v, !v.isEmpty { meta[k] = v } else { meta.removeValue(forKey: k) }
        }
        let metaLine: String? = meta.isEmpty ? nil : "<!-- .slide: " +
            meta.keys.sorted().map { "\($0)=\"\(meta[$0]!)\"" }.joined(separator: ", ") + " -->"
        var outLines: [String] = []
        var inserted = false
        for (idx, line) in lines.enumerated() {
            if metaLines.contains(idx) {
                if let ml = metaLine, !inserted {
                    outLines.append(ml)
                    inserted = true
                }
                continue
            }
            outLines.append(line)
        }
        if let ml = metaLine, !inserted { outLines.insert(ml, at: 0) }
        return replaceSlide(slideIndex, with: outLines.joined(separator: "\n"), in: text)
    }

    /// Reorder slides: move group `from` so it sits at index `to` in the new
    /// order. Frontmatter is preserved; separators are normalized to `---`.
    public static func moveSlide(from: Int, to: Int, in text: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        func isSep(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.first == "-" && t.count >= 2 && t.allSatisfy { $0 == "-" }
        }
        var bodyStart = 0
        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            bodyStart = close + 1
        }
        var groups: [Range<Int>] = []
        var start = bodyStart
        var hasContent = false
        for li in bodyStart..<lines.count {
            if isSep(lines[li]) {
                if hasContent { groups.append(start..<li) }
                start = li + 1
                hasContent = false
            } else if !lines[li].trimmingCharacters(in: .whitespaces).isEmpty {
                hasContent = true
            }
        }
        if hasContent { groups.append(start..<lines.count) }
        guard groups.indices.contains(from), from != to else { return text }

        var blocks: [String] = groups.map { range in
            var lo = range.lowerBound
            var hi = range.upperBound
            while lo < hi, lines[lo].trimmingCharacters(in: .whitespaces).isEmpty { lo += 1 }
            while hi > lo, lines[hi - 1].trimmingCharacters(in: .whitespaces).isEmpty { hi -= 1 }
            return lines[lo..<hi].joined(separator: "\n")
        }
        let moved = blocks.remove(at: from)
        let target = max(0, min(blocks.count, to))
        blocks.insert(moved, at: target)

        let prefix = lines[0..<bodyStart].joined(separator: "\n")
        let body = blocks.joined(separator: "\n\n---\n\n")
        return prefix + "\n" + body + "\n"
    }

    /// Per-slide outline: first heading (or first text line) + the UTF-16
    /// offset of that slide's first content line (for click-to-jump).
    public static func slideTitles(in text: String) -> [(title: String, offset: Int)] {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        func isSep(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.first == "-" && t.count >= 2 && t.allSatisfy { $0 == "-" }
        }
        var starts: [Int] = []
        var pos = 0
        for line in lines {
            starts.append(pos)
            pos += (line as NSString).length + 1
        }
        var bodyStart = 0
        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            bodyStart = close + 1
        }
        var out: [(String, Int)] = []
        var groupLines: [String] = []
        var groupFirstLine: Int?

        func flush() {
            guard let first = groupFirstLine else { return }
            var title = ""
            for raw in groupLines {
                let t = raw.trimmingCharacters(in: .whitespaces)
                if t.isEmpty || t.hasPrefix("<!--") { continue }
                if t.hasPrefix("#") {
                    title = String(t.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
                    break
                }
                if title.isEmpty { title = t }
            }
            if title.count > 28 { title = String(title.prefix(28)) + "…" }
            out.append((title.isEmpty ? "—" : title, starts[first]))
        }

        for li in bodyStart..<lines.count {
            if isSep(lines[li]) {
                flush()
                groupLines = []
                groupFirstLine = nil
            } else {
                if groupFirstLine == nil, !lines[li].trimmingCharacters(in: .whitespaces).isEmpty {
                    groupFirstLine = li
                }
                groupLines.append(lines[li])
            }
        }
        flush()
        return out
    }

    /// UTF-16 offset of the first CONTENT line of slide `index` — matches
    /// the line numbering cmark used for that slide's `data-sourcepos`
    /// (leading blank lines are trimmed before rendering).
    public static func slideStartOffset(_ index: Int, in text: String) -> Int? {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")
        func isSep(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.first == "-" && t.count >= 2 && t.allSatisfy { $0 == "-" }
        }
        var starts: [Int] = []
        var pos = 0
        for line in lines {
            starts.append(pos)
            pos += (line as NSString).length + 1
        }
        var bodyStart = 0
        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            bodyStart = close + 1
        }
        var found = 0
        var firstContent: Int?
        for li in bodyStart..<lines.count {
            if isSep(lines[li]) {
                if let fc = firstContent {
                    if found == index { return starts[fc] }
                    found += 1
                    firstContent = nil
                }
            } else if firstContent == nil, !lines[li].trimmingCharacters(in: .whitespaces).isEmpty {
                firstContent = li
            }
        }
        if let fc = firstContent, found == index { return starts[fc] }
        return nil
    }

    /// Set (or clear, when `note` is empty) the speaker note of one slide.
    /// Replaces the first single-line `<!-- ... -->` comment inside that
    /// slide's group, or appends one; the rest of the document is untouched.
    public static func updateNote(in text: String, slideIndex: Int, note: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        var lines = normalized.components(separatedBy: "\n")

        func isSeparatorLine(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.first == "-" && t.count >= 2 && t.allSatisfy { $0 == "-" }
        }
        var bodyStart = 0
        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            bodyStart = close + 1
        }

        // Collect non-empty slide groups (same rules as render()).
        var groups: [Range<Int>] = []
        var start = bodyStart
        var hasContent = false
        for li in bodyStart..<lines.count {
            if isSeparatorLine(lines[li]) {
                if hasContent { groups.append(start..<li) }
                start = li + 1
                hasContent = false
            } else if !lines[li].trimmingCharacters(in: .whitespaces).isEmpty {
                hasContent = true
            }
        }
        if hasContent { groups.append(start..<lines.count) }

        guard groups.indices.contains(slideIndex) else { return text }
        let range = groups[slideIndex]
        let trimmedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)

        var commentLine: Int?
        for li in range where lines[li].contains("<!--") && lines[li].contains("-->") {
            commentLine = li
            break
        }

        if let li = commentLine {
            if trimmedNote.isEmpty {
                lines.remove(at: li)
            } else if let open = lines[li].range(of: "<!--"), let close = lines[li].range(of: "-->") {
                lines[li] = String(lines[li][..<open.upperBound])
                    + " " + trimmedNote + " "
                    + String(lines[li][close.lowerBound...])
            }
        } else if !trimmedNote.isEmpty {
            lines.insert(contentsOf: ["", "<!-- \(trimmedNote) -->"], at: range.upperBound)
        }
        return lines.joined(separator: "\n")
    }

    /// 0-based slide index containing a UTF-16 offset — mirrors render()'s
    /// split rules exactly: YAML frontmatter ignored, `---` lines split,
    /// empty groups produce no slide. Used by the editor's cursor-follows-
    /// preview sync. Returns at least 0 and never past the last slide.
    public static func slideIndex(forUTF16Offset offset: Int, in text: String) -> Int {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.components(separatedBy: "\n")

        // UTF-16 offset of each line start (matches NSTextView selections).
        var starts: [Int] = []
        starts.reserveCapacity(lines.count)
        var pos = 0
        for line in lines {
            starts.append(pos)
            pos += (line as NSString).length + 1
        }
        func lineIndex(at off: Int) -> Int {
            var i = 0
            while i + 1 < starts.count && starts[i + 1] <= off { i += 1 }
            return i
        }
        let cursorLine = lineIndex(at: max(0, offset))

        func isSeparatorLine(_ line: String) -> Bool {
            let t = line.trimmingCharacters(in: .whitespaces)
            return t.first == "-" && t.count >= 2 && t.allSatisfy { $0 == "-" }
        }

        // Skip a leading YAML block the same way render() does.
        var bodyStart = 0
        if lines.first == "---", let close = lines.indices.dropFirst().first(where: { lines[$0] == "---" }) {
            bodyStart = close + 1
        }

        var slide = 0
        var groupHasContent = false
        var cursorSlide = 0
        if cursorLine < bodyStart {
            cursorSlide = 0
        } else {
            var found = false
            for li in bodyStart..<lines.count {
                let line = lines[li]
                if isSeparatorLine(line) {
                    if groupHasContent { slide += 1 }
                    groupHasContent = false
                    if !found && li >= cursorLine { cursorSlide = slide; found = true }
                    continue
                }
                if !line.trimmingCharacters(in: .whitespaces).isEmpty { groupHasContent = true }
                if !found && li == cursorLine { cursorSlide = slide; found = true }
            }
            if groupHasContent { slide += 1 }
            if !found { cursorSlide = slide }
        }
        let total = max(1, slide)
        return min(cursorSlide, total - 1)
    }

    /// Render one markdown block to HTML via cmark-gfm (GFM extensions).
    public static func cmarkToHTML(_ markdown: String) -> String {
        cmark_gfm_core_extensions_ensure_registered()
        guard let parser = cmark_parser_new(CMARK_OPT_FOOTNOTES) else { return "<p>(cmark init failed)</p>" }
        defer { cmark_parser_free(parser) }
        for name in gfmExtensionNames {
            if let ext = cmark_find_syntax_extension(name) {
                cmark_parser_attach_syntax_extension(parser, ext)
            }
        }
        let bytes = Array(markdown.utf8)
        cmark_parser_feed(parser, bytes, bytes.count)
        guard let root = cmark_parser_finish(parser) else { return "" }
        defer { cmark_node_free(root) }
        // cmark_render_html allocates with the default cmark_mem (malloc);
        // free it explicitly — hot reload renders on every 300ms tick.
        guard let ptr = cmark_render_html(root, cmarkOptions, nil) else { return "" }
        let html = String(cString: ptr)
        free(ptr)
        return html
    }

    // MARK: - helpers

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

    static func extractNoteComments(from markdown: String) -> [String] {
        // Mask fenced code blocks so `<!-- -->` examples inside code are not notes.
        var maskedLines: [String] = []
        var inFence = false
        var fenceMarker = ""
        for line in markdown.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("```") || t.hasPrefix("~~~") {
                let marker = String(t.prefix(3))
                if !inFence { inFence = true; fenceMarker = marker }
                else if marker == fenceMarker { inFence = false }
                maskedLines.append("")
            } else {
                maskedLines.append(inFence ? "" : line)
            }
        }
        let masked = maskedLines.joined(separator: "\n")
        var notes: [String] = []
        var scan = masked.startIndex
        while let open = masked[scan...].firstRange(of: "<!--") {
            guard let close = masked[open.upperBound...].firstRange(of: "-->") else { break }
            let inner = masked[open.upperBound..<close.lowerBound]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !inner.isEmpty && !inner.hasPrefix(".slide:") {
                notes.append(inner)
            }
            scan = close.upperBound
        }
        return notes
    }

    /// Reveal's notes plugin reads `<aside class="notes">` inside the section.
    static func injectNotes(html: String, notes: [String]) -> String {
        guard !notes.isEmpty else { return html }
        let text = notes.joined(separator: "<br/>")
        return html + "<aside class=\"notes\">\(Self.htmlEscape(text))</aside>"
    }

    static func htmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    /// Yams produces nested `[String: Any]`/`Any` graphs; wrap every value
    /// into `AnyValue` so the whole config can hit JSONEncoder.
    static func toEncodable(_ value: [String: Any]) -> [String: EncodableAny] {
        value.mapValues { AnyValue($0) }
    }
}

/// A `Codable` box around arbitrary JSON-compatible values (Yams parses
/// scalars to String/Double/Int/Bool/arrays/dicts).
public struct AnyValue: Codable, Equatable, @unchecked Sendable {
    let value: Any
    public init(_ value: Any) { self.value = value }

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { value = NSNull(); return }
        if let b = try? c.decode(Bool.self) { value = b; return }
        if let i = try? c.decode(Int.self) { value = i; return }
        if let d = try? c.decode(Double.self) { value = d; return }
        if let s = try? c.decode(String.self) { value = s; return }
        if let a = try? c.decode([AnyValue].self) { value = a.map { $0.value }; return }
        if let m = try? c.decode([String: AnyValue].self) {
            value = m.mapValues { $0.value } as Any; return
        }
        value = NSNull()
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch value {
        case is NSNull:
            try c.encodeNil()
        case let b as Bool:
            try c.encode(b)
        case let i as Int:
            try c.encode(i)
        case let d as Double:
            try c.encode(d)
        case let s as String:
            try c.encode(s)
        case let a as [Any]:
            try c.encode(a.map(AnyValue.init))
        case let m as [String: Any]:
            try c.encode(m.mapValues(AnyValue.init))
        default:
            try c.encode(String(describing: value))
        }
    }

    public static func == (l: AnyValue, r: AnyValue) -> Bool {
        switch (l.value, r.value) {
        case (let a as NSNull, let b as NSNull) where a === b: return true
        case (let a as Bool, let b as Bool): return a == b
        case (let a as Int, let b as Int): return a == b
        case (let a as Double, let b as Double): return a == b
        case (let a as String, let b as String): return a == b
        case (let a as [Any], let b as [Any]):
            return a.count == b.count && zip(a, b).allSatisfy { l, r in
                AnyValue(l) == AnyValue(r)
            }
        case (let a as [String: Any], let b as [String: Any]):
            return a.count == b.count && a.allSatisfy { key, l in
                AnyValue(l) == AnyValue(b[key] ?? NSNull())
            }
        default: return false
        }
    }
}

/// Marker wrapper so `MarkdownDeck` can declare its config dictionary in a
/// type-stable way (`[String: EncodableAny]`).
public typealias EncodableAny = AnyValue
