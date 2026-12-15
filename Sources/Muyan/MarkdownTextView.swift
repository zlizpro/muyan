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

    override func paste(_ sender: Any?) {
        if onSmartPaste?() == true { return }
        super.paste(sender)
    }

    // MARK: - context menu

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = super.menu(for: event) ?? NSMenu()
        guard selectedRange().length > 0 else { return menu }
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
        return menu
    }

    @objc private func contextFormat(_ sender: NSMenuItem) {
        guard let kind = sender.representedObject as? String else { return }
        onFormat?(kind)
    }

    func textDidChange(_ notification: Notification) {
        needsDisplay = true
        onChange?()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        needsDisplay = true
        onSelectionChange?()
    }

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

    override func insertNewline(_ sender: Any?) {
        let (line, lineStart) = currentLineToCaret()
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
        insertText("  ", replacementRange: selectedRange())
    }

    override func insertBacktab(_ sender: Any?) {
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
