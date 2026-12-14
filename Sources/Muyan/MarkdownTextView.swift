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

    func textDidChange(_ notification: Notification) {
        onChange?()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        onSelectionChange?()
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
