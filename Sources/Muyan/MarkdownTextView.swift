import AppKit

/// The markdown source editor. Forwards text changes through `onChange`;
/// highlight attributes are applied by `MarkdownHighlighter` after each
/// change (kept out of the typing hot path on purpose).
@MainActor
final class MarkdownTextView: NSTextView, NSTextViewDelegate {
    var onChange: (() -> Void)?
    /// Fired when the caret/selection moves (cursor-follows-preview sync).
    var onSelectionChange: (() -> Void)?

    func textDidChange(_ notification: Notification) {
        onChange?()
    }

    func textViewDidChangeSelection(_ notification: Notification) {
        onSelectionChange?()
    }
}
