import AppKit
import Foundation

/// "Theme & transition" sheet for the CURRENT document: pick a theme and a
/// transition, watch the live preview of the real deck, then apply —
/// non-destructively rewriting only the frontmatter keys.
@MainActor
final class ThemeSheet: NSObject {
    private var sheet: NSWindow?
    private let preview = PreviewWebView()
    private var themeID: String
    private var transitionID: String
    private var themeButtons: [ThemeSwatchView] = []
    private let transitionPopup = NSPopUpButton()
    private let sourceText: String
    private var onApply: ((_ theme: String, _ transition: String) -> Void)?

    init(currentText: String) {
        self.sourceText = currentText
        // Seed from the document's existing config when present.
        let deck = MarkdownPipeline.render(text: currentText)
        var theme = "black"
        var transition = "slide"
        if let t = deck.config["theme"]?.value as? String { theme = t }
        if let tr = deck.config["transition"]?.value as? String { transition = tr }
        self.themeID = theme
        self.transitionID = transition
        super.init()
    }

    func present(from parent: NSWindow, onApply: @escaping (String, String) -> Void) {
        self.onApply = onApply

        let rect = NSRect(x: 0, y: 0, width: 640, height: 470)
        let win = NSWindow(contentRect: rect, styleMask: [.titled], backing: .buffered, defer: false)
        win.title = L10n.t("主题与动画", "Theme & Transition")
        sheet = win
        let content = NSView(frame: rect)
        win.contentView = content

        let header = NSTextField(labelWithString: L10n.t("主题与动画", "Theme & Transition"))
        header.font = .systemFont(ofSize: 17, weight: .semibold)
        header.frame = NSRect(x: 24, y: 430, width: 320, height: 24)
        content.addSubview(header)

        let sub = NSTextField(labelWithString: L10n.t("应用到当前幻灯片 —— 只改文件头配置，不动正文", "Applies to the current deck — frontmatter only, body untouched"))
        sub.font = .systemFont(ofSize: 11)
        sub.textColor = .secondaryLabelColor
        sub.frame = NSRect(x: 24, y: 408, width: 420, height: 16)
        content.addSubview(sub)

        // Theme grid (3 columns)
        let sw = 94.0, sh = 60.0, gap = 8.0
        for (i, t) in DeckTemplates.themes().enumerated() {
            let col = i % 3, row = i / 3
            let frame = NSRect(x: 24 + Double(col) * (sw + gap),
                               y: 396 - Double(row + 1) * (sh + gap),
                               width: sw, height: sh)
            let v = ThemeSwatchView(theme: t, frame: frame)
            v.onPick = { [weak self] in self?.pick(t.id) }
            content.addSubview(v)
            themeButtons.append(v)
        }
        refreshSelection()

        let trLabel = NSTextField(labelWithString: L10n.t("换页动画", "Transition"))
        trLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        trLabel.textColor = .secondaryLabelColor
        trLabel.frame = NSRect(x: 24, y: 120, width: 200, height: 16)
        content.addSubview(trLabel)

        transitionPopup.frame = NSRect(x: 24, y: 86, width: 300, height: 26)
        var selected = 0
        for (i, t) in DeckTemplates.transitions.enumerated() {
            transitionPopup.addItem(withTitle: t.title)
            if t.id == transitionID { selected = i }
        }
        transitionPopup.selectItem(at: selected)
        transitionPopup.target = self
        transitionPopup.action = #selector(transitionChanged)
        content.addSubview(transitionPopup)

        // Live preview of the real deck
        let previewLabel = NSTextField(labelWithString: L10n.t("实时预览（当前文档）", "Live Preview (current deck)"))
        previewLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        previewLabel.textColor = .secondaryLabelColor
        previewLabel.frame = NSRect(x: 356, y: 396, width: 260, height: 16)
        content.addSubview(previewLabel)

        preview.frame = NSRect(x: 356, y: 200, width: 260, height: 146)
        preview.configure()
        content.addSubview(preview)
        refreshPreview()

        // Buttons
        let cancel = NSButton(title: L10n.t("取消", "Cancel"), target: self, action: #selector(cancelPressed))
        cancel.keyEquivalent = "\u{1b}"
        cancel.bezelStyle = .rounded
        cancel.frame = NSRect(x: 356, y: 22, width: 110, height: 30)
        content.addSubview(cancel)

        let apply = NSButton(title: L10n.t("应用到当前幻灯片", "Apply to Current Deck"), target: self, action: #selector(applyPressed))
        apply.keyEquivalent = "\r"
        apply.bezelStyle = .rounded
        apply.frame = NSRect(x: 474, y: 22, width: 142, height: 30)
        content.addSubview(apply)

        parent.beginSheet(win)
    }

    // MARK: - actions

    private func pick(_ id: String) {
        themeID = id
        refreshSelection()
        refreshPreview()
    }

    @objc private func transitionChanged() {
        let i = transitionPopup.indexOfSelectedItem
        if DeckTemplates.transitions.indices.contains(i) {
            transitionID = DeckTemplates.transitions[i].id
            refreshPreview()
        }
    }

    @objc private func cancelPressed() {
        closeSheet()
    }

    @objc private func applyPressed() {
        closeSheet()
        onApply?(themeID, transitionID)
    }

    private func closeSheet() {
        guard let sheet else { return }
        sheet.sheetParent?.endSheet(sheet)
        self.sheet = nil
    }

    // MARK: - refresh

    private func refreshSelection() {
        for b in themeButtons { b.isSelected = (b.theme.id == themeID) }
    }

    private func refreshPreview() {
        let text = MarkdownPipeline.updateFrontmatter(
            in: sourceText,
            updates: ["theme": themeID, "transition": transitionID])
        preview.push(deck: MarkdownPipeline.render(text: text), jumpTo: 0)
    }
}
