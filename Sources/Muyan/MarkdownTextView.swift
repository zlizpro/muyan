import AppKit

/// The markdown source editor. Forwards text changes through `onChange`;
/// highlight attributes are applied by `MarkdownHighlighter` after each
/// change (kept out of the typing hot path on purpose).
@MainActor
final class MarkdownTextView: NSTextView, NSTextViewDelegate {
    var onChange: (() -> Void)?
    /// Fired when the caret/selection moves (cursor-follows-preview sync).
    var onSelectionChange: (() -> Void)?
    /// Dropped image files (copied into the deck folder by the controller).
    var onDropImages: (([URL]) -> Void)?
    /// Smart paste: image → assets/, TSV → table, URL over selection → link.
    /// Return true when handled (default paste is skipped).
    var onSmartPaste: (() -> Bool)?
    /// Formatting requested from the context menu / selection pill.
    var onFormat: ((String) -> Void)?
    /// Muyan directive commands from the right-click menu.
    var onMuyanCommand: ((String) -> Void)?
    /// Open the Arrange / layout flow from the context menu (UTF-16 offset).
    var onArrangeSlide: ((Int) -> Void)?
    private var contextArrangeOffset = 0
    /// Typing "/" asks the controller to start the slash-command session.
    var onSlashCommand: (() -> Void)?
    /// Controller hook for completion popup keys (arrows / Enter / Esc / Tab).
    var onKeyDown: ((NSEvent) -> Bool)?
    /// Typewriter mode: keep the caret line vertically centred.
    var typewriterMode = false {
        didSet { if typewriterMode { centerCaretIfNeeded() } }
    }
    /// Simple editing view: collapse frontmatter and ```muyan blocks to a
    /// 1pt line unless the caret/selection is inside them.
    var foldDirectiveBlocks = false {
        didSet { refreshDirectiveFolding() }
    }
    private(set) var foldedRanges: [NSRange] = []

    override func keyDown(with event: NSEvent) {
        if onKeyDown?(event) == true { return }
        super.keyDown(with: event)
    }

    override func paste(_ sender: Any?) {
        if onSmartPaste?() == true { return }
        super.paste(sender)
    }

    // MARK: - context menu

    private func makeArrangeItem() -> NSMenuItem {
        let arrange = NSMenuItem(title: L10n.t("排版本页…", "Arrange This Slide…"),
                                 action: #selector(contextArrange), keyEquivalent: "")
        arrange.target = self
        return arrange
    }

    @objc private func contextArrange() {
        onArrangeSlide?(contextArrangeOffset)
    }

    private func addMuyanContextMenu(to menu: NSMenu) {
        if menu.items.last?.isSeparatorItem == false { menu.addItem(.separator()) }
        menu.addItem(makeArrangeItem())
        let root = NSMenuItem(title: L10n.t("Muyan 指令 ▸", "Muyan Directives ▸"), action: nil, keyEquivalent: "")
        let sub = NSMenu(title: L10n.t("Muyan 指令", "Muyan Directives"))
        func addChoice(_ title: String, key: String, values: [String]) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            for v in values where v != "default" {
                let it = m.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: key), action: #selector(contextMuyan(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "slide:\(key)=\(v)"
            }
            item.submenu = m
            sub.addItem(item)
        }
        if let v = DirectiveRegistry.allowedValues("layout", scope: .slide) { addChoice(L10n.t("布局", "Layout"), key: "layout", values: v) }
        if let v = DirectiveRegistry.allowedValues("transition", scope: .slide) { addChoice(L10n.t("换页", "Transition"), key: "transition", values: v) }
        if let v = DirectiveRegistry.allowedValues("visibility", scope: .slide) { addChoice(L10n.t("可见性", "Visibility"), key: "visibility", values: v) }
        if let v = DirectiveRegistry.allowedValues("paginate", scope: .slide) { addChoice(L10n.t("页码", "Paginate"), key: "paginate", values: v) }
        if let v = DirectiveRegistry.allowedValues("list", scope: .slide) { addChoice(L10n.t("列表", "List"), key: "list", values: v) }
        let bgItem = NSMenuItem(title: L10n.t("背景", "Background"), action: nil, keyEquivalent: "")
        let bg = NSMenu(title: L10n.t("背景", "Background"))
        for (kind, title) in [("gradient", L10n.t("渐变背景", "Gradient background")),
                              ("color", L10n.t("纯色背景", "Solid color background")),
                              ("image", L10n.t("图片背景", "Image background"))] {
            let it = bg.addItem(withTitle: title, action: #selector(contextMuyan(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "bg:\(kind)"
        }
        bgItem.submenu = bg
        sub.addItem(bgItem)
        root.submenu = sub
        menu.addItem(root)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        let point = convert(event.locationInWindow, from: nil)
        if let lm = layoutManager, let tc = textContainer {
            let cp = NSPoint(x: point.x - textContainerOrigin.x, y: point.y - textContainerOrigin.y)
            contextArrangeOffset = lm.characterIndex(for: cp, in: tc, fractionOfDistanceBetweenInsertionPoints: nil)
        } else {
            contextArrangeOffset = selectedRange().location
        }
        contextArrangeOffset = max(0, min(contextArrangeOffset, (string as NSString).length))
        guard selectedRange().length > 0 else {
            addMuyanContextMenu(to: menu)
            return menu
        }
        let entries: [(kind: String, title: String)] = [
            ("bold", L10n.t("加粗", "Bold")),
            ("italic", L10n.t("斜体", "Italic")),
            ("code", L10n.t("行内代码", "Inline Code")),
            ("link", L10n.t("链接…", "Link…")),
        ]
        for (i, e) in entries.enumerated() {
            let item = NSMenuItem(title: e.title, action: #selector(contextFormat(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = e.kind
            menu.insertItem(item, at: i)
        }
        menu.insertItem(.separator(), at: entries.count)
        let fragRoot = NSMenuItem(title: L10n.t("设为逐条出现 ▸", "Reveal as Fragment ▸"), action: nil, keyEquivalent: "")
        let fragMenu = NSMenu(title: L10n.t("设为逐条出现", "Reveal as Fragment"))
        let effects: [(String, String)] = [
            (L10n.t("普通", "Plain"), ""),
            (L10n.t("淡入上移", "Fade up"), "fade-up"),
            (L10n.t("淡入下移", "Fade down"), "fade-down"),
            (L10n.t("从左滑入", "From left"), "fade-right"),
            (L10n.t("从右滑入", "From right"), "fade-left"),
            (L10n.t("放大进入", "Zoom in"), "zoom-in"),
            (L10n.t("放大强调", "Grow"), "grow"),
            (L10n.t("缩小强调", "Shrink"), "shrink"),
            (L10n.t("删除线", "Strike"), "strike"),
            (L10n.t("红色高亮", "Highlight red"), "highlight-red"),
            (L10n.t("蓝色高亮", "Highlight blue"), "highlight-blue"),
            (L10n.t("绿色高亮", "Highlight green"), "highlight-green"),
            (L10n.t("当前项红色高亮", "Current red"), "highlight-current-red"),
            (L10n.t("当前项蓝色高亮", "Current blue"), "highlight-current-blue"),
            (L10n.t("当前项绿色高亮", "Current green"), "highlight-current-green"),
            (L10n.t("先显示、点击后消失", "Fade out"), "fade-out"),
            (L10n.t("半透明淡出", "Semi fade out"), "semi-fade-out"),
            (L10n.t("淡入后再次点击淡出", "Fade in then out"), "fade-in-then-out"),
            (L10n.t("淡入后半透明", "Fade in then semi out"), "fade-in-then-semi-out"),
            (L10n.t("交替出现（每次只显示当前行）", "Alternate (current visible)"), "fade-in-then-out"),
            (L10n.t("仅当前步骤可见", "Current visible"), "current-visible"),
        ]
        for (title, effect) in effects {
            let it = NSMenuItem(title: title, action: #selector(contextFormat(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "fragment:\(effect)"
            fragMenu.addItem(it)
        }
        fragMenu.addItem(.separator())
        let sameStep = NSMenuItem(title: L10n.t("同一步出现（步骤 1）", "Same step (index 1)"), action: #selector(contextFormat(_:)), keyEquivalent: "")
        sameStep.target = self
        sameStep.representedObject = "fragmentStep:1"
        fragMenu.addItem(sameStep)
        fragRoot.submenu = fragMenu
        menu.insertItem(fragRoot, at: entries.count + 1)
        addMuyanContextMenu(to: menu)
        return menu
    }

    @objc private func contextFormat(_ sender: NSMenuItem) {
        guard let kind = sender.representedObject as? String else { return }
        onFormat?(kind)
    }

    @objc private func contextMuyan(_ sender: NSMenuItem) {
        guard let cmd = sender.representedObject as? String else { return }
        onMuyanCommand?(cmd)
    }

    func textDidChange(_ notification: Notification) {
        needsDisplay = true
        onChange?()
        centerCaretIfNeeded()
        refreshDirectiveFolding()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        needsDisplay = true
        onSelectionChange?()
        centerCaretIfNeeded()
        refreshDirectiveFolding()
    }

    private func directiveFoldRanges() -> [NSRange] {
        let ns = string as NSString
        var lines: [(text: String, start: Int, end: Int)] = []
        var loc = 0
        while loc <= ns.length {
            let r = ns.lineRange(for: NSRange(location: loc, length: 0))
            var t = ns.substring(with: r)
            if t.hasSuffix("\n") { t.removeLast() }
            if t.hasSuffix("\r") { t.removeLast() }
            lines.append((t, r.location, r.location + r.length))
            if r.location + r.length >= ns.length { break }
            loc = r.location + r.length
        }
        func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }
        var ranges: [NSRange] = []
        var i = 0
        if let first = lines.first, trimmed(first.text) == "---" {
            for j in 1..<lines.count where trimmed(lines[j].text) == "---" {
                if lines[j].end > first.start {
                    ranges.append(NSRange(location: first.start, length: lines[j].end - first.start))
                }
                i = j + 1
                break
            }
        }
        while i < lines.count {
            if trimmed(lines[i].text) == "```muyan" {
                var j = i + 1
                var found = false
                while j < lines.count {
                    if trimmed(lines[j].text) == "```" {
                        if lines[j].end > lines[i].start {
                            ranges.append(NSRange(location: lines[i].start, length: lines[j].end - lines[i].start))
                        }
                        i = j + 1; found = true; break
                    }
                    j += 1
                }
                if !found { i += 1 }
            } else { i += 1 }
        }
        return ranges
    }

    func refreshDirectiveFolding() {
        guard !hasMarkedText(), let storage = textStorage else { return }
        let normalPara = EditorStyle.paragraphStyle()
        let normalFont = EditorStyle.font()
        let normalColor = textColor ?? NSColor.textColor
        let full = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        for r in foldedRanges where NSMaxRange(r) <= storage.length {
            storage.addAttributes([.paragraphStyle: normalPara, .font: normalFont, .foregroundColor: normalColor], range: r)
        }
        foldedRanges = []
        if foldDirectiveBlocks {
            let style = normalPara.mutableCopy() as! NSMutableParagraphStyle
            style.minimumLineHeight = 1
            style.maximumLineHeight = 1
            style.lineSpacing = 0
            style.paragraphSpacing = 0
            let sel = selectedRange()
            let smallFont = NSFont.systemFont(ofSize: 1)
            func selectionInside(_ r: NSRange) -> Bool {
                if sel.length == 0 {
                    return sel.location >= r.location && sel.location <= NSMaxRange(r)
                }
                return NSIntersectionRange(r, sel).length > 0
            }
            for r in directiveFoldRanges() where NSMaxRange(r) <= storage.length && !selectionInside(r) {
                storage.addAttributes([.paragraphStyle: style, .font: smallFont, .foregroundColor: NSColor.clear], range: r)
                foldedRanges.append(r)
                _ = full
            }
        }
        storage.endEditing()
        if let lm = layoutManager {
            for r in foldedRanges {
                lm.removeTemporaryAttribute(.font, forCharacterRange: r)
                lm.removeTemporaryAttribute(.foregroundColor, forCharacterRange: r)
            }
        }
    }

    /// First line offset after leading frontmatter and muyan blocks — where a
    /// simple-view user should start editing instead of inside folded YAML.
    func foldedContentStartOffset() -> Int {
        let ns = string as NSString
        var lines: [(text: String, start: Int, end: Int, endWithNL: Int)] = []
        var loc = 0
        while loc <= ns.length {
            let r = ns.lineRange(for: NSRange(location: loc, length: 0))
            var t = ns.substring(with: r)
            if t.hasSuffix("\n") { t.removeLast() }
            if t.hasSuffix("\r") { t.removeLast() }
            lines.append((t, r.location, r.location + r.length, NSMaxRange(r)))
            if r.location + r.length >= ns.length { break }
            loc = r.location + r.length
        }
        func trimmed(_ s: String) -> String { s.trimmingCharacters(in: .whitespaces) }
        var i = 0
        if let first = lines.first, trimmed(first.text) == "---" {
            for j in 1..<lines.count where trimmed(lines[j].text) == "---" {
                i = j + 1; break
            }
        }
        while i < lines.count {
            let t = trimmed(lines[i].text)
            if t.isEmpty { i += 1; continue }
            if t == "```muyan" {
                i += 1
                while i < lines.count && trimmed(lines[i].text) != "```" { i += 1 }
                if i < lines.count { i += 1 }
                continue
            }
            return lines[i].start
        }
        return ns.length
    }

    func debugFoldLineHeight(at char: Int) -> CGFloat {
        guard let lm = layoutManager, char < (string as NSString).length else { return -1 }
        if let tc = textContainer { lm.ensureLayout(for: tc) }
        let gi = lm.glyphIndexForCharacter(at: char)
        return lm.lineFragmentRect(forGlyphAt: gi, effectiveRange: nil).height
    }

    func debugFoldRangeCount() -> Int { directiveFoldRanges().count }

    /// Soft highlight of the caret's line so the writing position is obvious.
    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in: rect)
        guard let layoutManager, let textContainer else { return }
        let ns = string as NSString
        guard ns.length > 0 else { return }
        let caret = min(selectedRange().location, ns.length - 1)
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let glyphRange = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
        var r = layoutManager.boundingRect(forGlyphRange: glyphRange, in: textContainer)
        r.origin.x += textContainerOrigin.x
        r.origin.y += textContainerOrigin.y
        r.size.width = max(r.size.width, bounds.width - 2 * textContainerOrigin.x)
        r = r.insetBy(dx: -6, dy: 0)
        let dark = EditorStyle.currentPalette.bg.brightnessComponent < 0.5
        (dark ? NSColor(calibratedWhite: 1, alpha: 0.055) : NSColor(calibratedWhite: 0, alpha: 0.045)).setFill()
        r.fill()
    }

    // MARK: - list-aware editing

    /// Current line from its start to the caret (excludes the newline).
    private func currentLineToCaret() -> (line: String, lineStart: Int) {
        let ns = string as NSString
        let loc = selectedRange().location
        guard loc <= ns.length else { return ("", 0) }
        var start = loc
        while start > 0 && ns.character(at: start - 1) != 10 {
            start -= 1
        }
        return (ns.substring(with: NSRange(location: start, length: loc - start)), start)
    }

    /// Odd fence count on complete lines before `offset` → inside a code block.
    private func isInsideCodeFence(beforeLineStart lineStart: Int) -> Bool {
        let ns = string as NSString
        guard lineStart > 0 else { return false }
        let before = ns.substring(to: min(lineStart, ns.length))
        var count = 0
        for l in before.components(separatedBy: "\n") {
            if l.trimmingCharacters(in: .whitespaces).hasPrefix("```") { count += 1 }
        }
        return count % 2 == 1
    }

    override func insertNewline(_ sender: Any?) {
        let ns = string as NSString
        let (line, lineStart) = currentLineToCaret()
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        let fencesBefore = lineStart > 0 ? isInsideCodeFence(beforeLineStart: lineStart) : false

        // Opening a code fence: ```swift ⏎  →  blank line + closing fence,
        // caret stays on the blank line.
        if !fencesBefore, trimmed.hasPrefix("```"), line == trimmed || line.hasSuffix(trimmed) {
            let insert = "\n\n```"
            let range = selectedRange()
            if shouldChangeText(in: range, replacementString: insert) {
                textStorage?.replaceCharacters(in: range, with: insert)
                didChangeText()
            }
            let inside = range.location + 1
            setSelectedRange(NSRange(location: inside, length: 0))
            centerCaretIfNeeded()
            return
        }
        // Inside a code block: keep indentation, add 4 spaces after { or :
        if fencesBefore {
            var indent = ""
            for ch in line {
                if ch == " " || ch == "\t" { indent.append(ch) } else { break }
            }
            if trimmed.hasSuffix("{") || trimmed.hasSuffix(":") { indent += "    " }
            insertText("\n" + indent, replacementRange: selectedRange())
            centerCaretIfNeeded()
            return
        }
        if let continuation = MarkdownEditing.listContinuation(forLine: line) {
            if continuation.isEmpty {
                // Empty list item → clear the marker, start a blank line.
                let range = NSRange(location: lineStart, length: (line as NSString).length)
                if shouldChangeText(in: range, replacementString: "") {
                    textStorage?.replaceCharacters(in: range, with: "")
                    didChangeText()
                }
                super.insertNewline(sender)
                return
            }
            insertText(continuation, replacementRange: selectedRange())
            return
        }
        super.insertNewline(sender)
    }

    override func insertTab(_ sender: Any?) {
        if let ctx = tableContext() {
            advanceTableCell(ctx)
            return
        }
        if isInsideCodeFence(beforeLineStart: currentLineToCaret().lineStart) {
            insertText("    ", replacementRange: selectedRange())
            return
        }
        insertText("  ", replacementRange: selectedRange())
    }

    override func insertBacktab(_ sender: Any?) {
        if let ctx = tableContext() {
            retreatTableCell(ctx)
            return
        }
        // Remove up to two leading spaces of the current line.
        let (_, lineStart) = currentLineToCaret()
        let ns = string as NSString
        var count = 0
        while count < 2 && lineStart + count < ns.length,
              ns.character(at: lineStart + count) == 32 {
            count += 1
        }
        guard count > 0 else { return }
        let range = NSRange(location: lineStart, length: count)
        if shouldChangeText(in: range, replacementString: "") {
            textStorage?.replaceCharacters(in: range, with: "")
            didChangeText()
        }
    }

    // MARK: - table cell navigation

    private struct TableContext {
        let line: String
        let lineStart: Int       // UTF-16 offset of line start
        let lineEnd: Int         // UTF-16 offset of end of line content (before newline)
        let pipes: [Int]         // UTF-16 columns of unescaped '|' in line
    }

    private func tableContext() -> TableContext? {
        let ns = string as NSString
        let loc = min(selectedRange().location, ns.length)
        let lr = ns.lineRange(for: NSRange(location: loc, length: 0))
        var len = lr.length
        while len > 0 {
            let c = ns.character(at: lr.location + len - 1)
            if c == 10 || c == 13 { len -= 1 } else { break }
        }
        let line = ns.substring(with: NSRange(location: lr.location, length: len))
        guard line.trimmingCharacters(in: .whitespaces).hasPrefix("|") else { return nil }
        var pipes: [Int] = []
        let lns = line as NSString
        var escaped = false
        for i in 0..<lns.length {
            let c = lns.character(at: i)
            if c == 92 { escaped.toggle(); continue }
            if c == 124 && !escaped { pipes.append(i) }
            escaped = false
        }
        guard pipes.count >= 2 else { return nil }
        return TableContext(line: line, lineStart: lr.location, lineEnd: lr.location + len, pipes: pipes)
    }

    private func cellRange(_ ctx: TableContext, cell: Int) -> NSRange? {
        // cell i lies between pipes[i] and pipes[i+1]
        guard cell >= 0, cell + 1 < ctx.pipes.count else { return nil }
        var s = ctx.pipes[cell] + 1
        var e = ctx.pipes[cell + 1]
        let lns = ctx.line as NSString
        while s < e && lns.character(at: s) == 32 { s += 1 }
        while e > s && lns.character(at: e - 1) == 32 { e -= 1 }
        return NSRange(location: ctx.lineStart + s, length: e - s)
    }

    private func advanceTableCell(_ ctx: TableContext) {
        let col = selectedRange().location - ctx.lineStart
        var currentCell = 0
        for (i, p) in ctx.pipes.enumerated() where p < col { currentCell = i }
        if currentCell + 1 < ctx.pipes.count - 1 {
            if let r = cellRange(ctx, cell: currentCell + 1) {
                setSelectedRange(r)
                return
            }
            // empty cell at end: place caret between pipes
            let pos = ctx.lineStart + ctx.pipes[currentCell + 1] + 1
            setSelectedRange(NSRange(location: pos, length: 0))
            return
        }
        // Last cell of the row → add a new empty row with the same columns.
        let columns = ctx.pipes.count - 1
        let newRow = "\n|" + (0..<columns).map { _ in "   " }.joined(separator: "|") + "|"
        let at = ctx.lineEnd
        if shouldChangeText(in: NSRange(location: at, length: 0), replacementString: newRow) {
            textStorage?.replaceCharacters(in: NSRange(location: at, length: 0), with: newRow)
            didChangeText()
        }
        setSelectedRange(NSRange(location: at + 3, length: 0))
        centerCaretIfNeeded()
    }

    private func retreatTableCell(_ ctx: TableContext) {
        let col = selectedRange().location - ctx.lineStart
        var currentCell = 0
        for (i, p) in ctx.pipes.enumerated() where p < col { currentCell = i }
        guard currentCell > 0 else { return }
        if let r = cellRange(ctx, cell: currentCell - 1) {
            setSelectedRange(r)
        } else {
            let pos = ctx.lineStart + ctx.pipes[currentCell - 1] + 1
            setSelectedRange(NSRange(location: pos, length: 0))
        }
    }

    // MARK: - slash commands & typewriter

    /// Slash commands trigger at ANY caret position, not only on an empty
    /// line. Avoid `//` (URLs/paths) and `://` so normal links don't pop it.
    static func shouldTriggerSlash(afterSlashAt index: Int, in text: NSString) -> Bool {
        guard index >= 0, index < text.length, text.character(at: index) == 47 else { return false }
        guard index > 0 else { return true }
        let prev = text.character(at: index - 1)
        if prev == 47 || prev == 58 { return false } // `/` or `:`
        return true
    }

    override func insertText(_ string: Any, replacementRange: NSRange) {
        super.insertText(string, replacementRange: replacementRange)
        guard let typed = string as? String, typed == "/" else { return }
        let sel = selectedRange()
        let ns = self.string as NSString
        if Self.shouldTriggerSlash(afterSlashAt: sel.location - 1, in: ns) {
            DispatchQueue.main.async { [weak self] in self?.onSlashCommand?() }
        }
    }

    private func centerCaretIfNeeded() {
        guard typewriterMode, let layoutManager, let textContainer else { return }
        let sel = selectedRange()
        let glyph = layoutManager.glyphRange(forCharacterRange: NSRange(location: sel.location, length: 0), actualCharacterRange: nil)
        var rect = layoutManager.boundingRect(forGlyphRange: glyph, in: textContainer)
        rect.origin.x += textContainerOrigin.x
        rect.origin.y += textContainerOrigin.y
        let visible = visibleRect
        let target = rect.minY - visible.height / 2 + rect.height / 2
        if abs(target - visible.origin.y) > 8 {
            scroll(NSPoint(x: visible.origin.x, y: max(0, target)))
        }
    }

    func refreshTypewriterScroll() { centerCaretIfNeeded() }

    // MARK: - image drag & drop

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        if imageURLs(from: sender).isEmpty {
            return super.draggingEntered(sender)
        }
        return .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = imageURLs(from: sender)
        if !urls.isEmpty, let onDropImages {
            onDropImages(urls)
            return true
        }
        return super.performDragOperation(sender)
    }

    private func imageURLs(from info: NSDraggingInfo) -> [URL] {
        let pb = info.draggingPasteboard
        guard let urls = pb.readObjects(forClasses: [NSURL.self],
                                        options: [.urlReadingFileURLsOnly: true]) as? [URL] else {
            return []
        }
        let imageExts: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "svg", "heic", "tiff", "bmp"]
        return urls.filter { imageExts.contains($0.pathExtension.lowercased()) }
    }
}
