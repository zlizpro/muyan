import AppKit
import Foundation
import UniformTypeIdentifiers
import WebKit

/// "New Deck" sheet: pick a starter template, a theme and a transition —
/// with a live preview — then save the generated .md and open it.
@MainActor
final class NewDeckSheet: NSObject {
    private var sheet: NSWindow?
    private let preview = PreviewWebView()
    private var templateIndex = 1                 // 经典结构
    private var themeID = SettingsStore.defaultTheme
    private var transitionID = SettingsStore.defaultTransition
    private var themeButtons: [ThemeSwatchView] = []
    private var templateButtons: [NSButton] = []
    private let transitionPopup = NSPopUpButton()
    private let nameField = NSTextField()
    private let titleField = NSTextField()
    private var onCreated: ((URL) -> Void)?

    func present(from parent: NSWindow, onCreated: @escaping (URL) -> Void) {
        self.onCreated = onCreated

        let rect = NSRect(x: 0, y: 0, width: 900, height: 540)
        let win = NSWindow(contentRect: rect, styleMask: [.titled], backing: .buffered, defer: false)
        win.title = L10n.t("新建幻灯片", "New Presentation")
        sheet = win

        let content = NSView(frame: rect)
        win.contentView = content

        // Header
        let header = NSTextField(labelWithString: L10n.t("新建幻灯片", "New Presentation"))
        header.font = .systemFont(ofSize: 18, weight: .semibold)
        header.frame = NSRect(x: 24, y: 496, width: 400, height: 24)
        content.addSubview(header)

        // Left: templates
        let templateLabel = NSTextField(labelWithString: L10n.t("起步模板", "Starter Template"))
        templateLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        templateLabel.textColor = .secondaryLabelColor
        templateLabel.frame = NSRect(x: 24, y: 462, width: 220, height: 16)
        content.addSubview(templateLabel)

        // Template cards in a scroll view: each card shows title + one-line
        // description so first-time users can pick by intent, not by syntax.
        let scrollFrame = NSRect(x: 24, y: 92, width: 236, height: 332)
        let templateScroll = NSScrollView(frame: scrollFrame)
        templateScroll.hasVerticalScroller = true
        templateScroll.borderType = .noBorder
        templateScroll.drawsBackground = false
        templateScroll.autohidesScrollers = true
        let listHeight = CGFloat(DeckTemplates.all.count) * 62
        let listView = FlippedView(frame: NSRect(x: 0, y: 0, width: 216, height: max(scrollFrame.height, listHeight)))
        for (i, t) in DeckTemplates.all.enumerated() {
            let b = NSButton(frame: NSRect(x: 0, y: CGFloat(i) * 62, width: 214, height: 56))
            b.setButtonType(.pushOnPushOff)
            b.bezelStyle = .rounded
            b.alignment = .left
            b.title = ""
            let para = NSMutableParagraphStyle()
            para.lineBreakMode = .byTruncatingTail
            let attr = NSMutableAttributedString(
                string: t.title + "\n",
                attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .semibold),
                             .foregroundColor: NSColor.labelColor, .paragraphStyle: para])
            attr.append(NSAttributedString(
                string: t.subtitle,
                attributes: [.font: NSFont.systemFont(ofSize: 10),
                             .foregroundColor: NSColor.secondaryLabelColor, .paragraphStyle: para]))
            b.attributedTitle = attr
            b.tag = i
            b.target = self
            b.action = #selector(templateCardTapped(_:))
            b.state = (i == templateIndex) ? .on : .off
            b.toolTip = t.title + " — " + t.subtitle
            templateButtons.append(b)
            listView.addSubview(b)
        }
        templateScroll.documentView = listView
        content.addSubview(templateScroll)

        // Middle: themes + transition
        let themeLabel = NSTextField(labelWithString: L10n.t("主题", "Theme"))
        themeLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        themeLabel.textColor = .secondaryLabelColor
        themeLabel.frame = NSRect(x: 264, y: 462, width: 300, height: 16)
        content.addSubview(themeLabel)

        let sw = 94.0, sh = 60.0, gap = 8.0
        for (i, t) in DeckTemplates.themes().enumerated() {
            let col = i % 3, row = i / 3
            let frame = NSRect(x: 264 + Double(col) * (sw + gap),
                               y: 460 - 18 - Double(row + 1) * (sh + gap),
                               width: sw, height: sh)
            let v = ThemeSwatchView(theme: t, frame: frame)
            v.onPick = { [weak self] in self?.themePicked(t.id) }
            content.addSubview(v)
            themeButtons.append(v)
        }
        refreshSwatchSelection()

        let trLabel = NSTextField(labelWithString: L10n.t("换页动画", "Transition"))
        trLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        trLabel.textColor = .secondaryLabelColor
        trLabel.frame = NSRect(x: 264, y: 118, width: 300, height: 16)
        content.addSubview(trLabel)

        transitionPopup.frame = NSRect(x: 264, y: 84, width: 300, height: 26)
        for t in DeckTemplates.transitions { transitionPopup.addItem(withTitle: t.title) }
        if let i = DeckTemplates.transitions.firstIndex(where: { $0.id == transitionID }) {
            transitionPopup.selectItem(at: i)
        }
        transitionPopup.target = self
        transitionPopup.action = #selector(transitionChanged)
        content.addSubview(transitionPopup)

        // Right: live preview
        let previewLabel = NSTextField(labelWithString: L10n.t("实时预览", "Live Preview"))
        previewLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        previewLabel.textColor = .secondaryLabelColor
        previewLabel.frame = NSRect(x: 580, y: 462, width: 296, height: 16)
        content.addSubview(previewLabel)

        preview.frame = NSRect(x: 580, y: 268, width: 296, height: 166)
        preview.configure()
        content.addSubview(preview)
        refreshPreview()

        // Bottom: optional presentation title + filename + buttons
        titleField.placeholderString = L10n.t("演示标题（可选，写入封面标题）", "Presentation title (optional, fills cover heading)")
        titleField.frame = NSRect(x: 24, y: 60, width: 420, height: 26)
        content.addSubview(titleField)
        nameField.placeholderString = L10n.t("文件名，如 我的演示（自动加 .md）", "File name, e.g. My Deck (adds .md)")
        nameField.frame = NSRect(x: 24, y: 24, width: 420, height: 26)
        content.addSubview(nameField)

        let cancel = NSButton(title: L10n.t("取消", "Cancel"), target: self, action: #selector(cancelPressed))
        cancel.keyEquivalent = "\u{1b}"                    // Esc
        cancel.bezelStyle = .rounded
        cancel.frame = NSRect(x: 610, y: 22, width: 110, height: 30)
        content.addSubview(cancel)

        let create = NSButton(title: L10n.t("创建", "Create"), target: self, action: #selector(createPressed))
        create.keyEquivalent = "\r"
        create.bezelStyle = .rounded
        create.frame = NSRect(x: 730, y: 22, width: 146, height: 30)
        content.addSubview(create)

        parent.beginSheet(win)
        win.makeFirstResponder(nameField)
    }

    // MARK: - actions

    @objc private func templateCardTapped(_ sender: NSButton) {
        selectTemplate(sender.tag)
    }

    private func selectTemplate(_ index: Int) {
        guard DeckTemplates.all.indices.contains(index) else { return }
        templateIndex = index
        for b in templateButtons { b.state = (b.tag == index) ? .on : .off }
        refreshPreview()
    }

    func debugSelectTemplate(_ index: Int) {
        selectTemplate(index)
    }

    func debugSelectedTemplate() -> String { "\(templateIndex):\(DeckTemplates.all[templateIndex].id)" }

    private func themePicked(_ id: String) {
        themeID = id
        refreshSwatchSelection()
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

    @objc private func createPressed() {
        guard let sheet else { return }
        let template = DeckTemplates.all[templateIndex]
        var content = template.build(themeID, transitionID)
        let customTitle = titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !customTitle.isEmpty {
            let safeTitle = customTitle.replacingOccurrences(of: "\n", with: " ")
            if let r = content.range(of: "^# .*$", options: .regularExpression) {
                content = content.replacingCharacters(in: r, with: "# \(safeTitle)")
            }
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "md") ?? .plainText]
        panel.directoryURL = AppModel.shared.newDeckSaveDirectory()
        panel.nameFieldStringValue = sanitizedName() + ".md"
        panel.canCreateDirectories = true
        panel.beginSheetModal(for: sheet) { [weak self] response in
            guard let self else { return }
            guard response == .OK, let url = panel.url else { return }
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                self.closeSheet()
                self.onCreated?(url)
            } catch {
                NSAlert(error: NSError(domain: "Muyan", code: 3,
                                       userInfo: [NSLocalizedDescriptionKey: L10n.t("创建失败：\(error.localizedDescription)", "Create failed: \(error.localizedDescription)")])).runModal()
            }
        }
    }

    private func sanitizedName() -> String {
        var raw = nameField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if raw.isEmpty { raw = titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines) }
        let base = raw.isEmpty ? L10n.t("新幻灯片", "Untitled") : raw
        return base.hasSuffix(".md") ? String(base.dropLast(3)) : base
    }

    private func closeSheet() {
        guard let sheet else { return }
        sheet.sheetParent?.endSheet(sheet)
        self.sheet = nil
    }

    // MARK: - refresh

    private func refreshSwatchSelection() {
        for b in themeButtons { b.isSelected = (b.theme.id == themeID) }
    }

    private func refreshPreview() {
        let text = DeckTemplates.previewText(theme: themeID, transition: transitionID)
        preview.push(deck: MarkdownPipeline.render(text: text), jumpTo: 0)
    }
}

/// A clickable theme swatch: background/foreground of the theme + name.
@MainActor
final class ThemeSwatchView: NSView {
    let theme: DeckTemplates.Theme
    var onPick: (() -> Void)?
    var isSelected = false { didSet { needsDisplay = true } }

    init(theme: DeckTemplates.Theme, frame: NSRect) {
        self.theme = theme
        super.init(frame: frame)
        wantsLayer = true
        toolTip = DeckTemplates.label(for: theme)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), xRadius: 7, yRadius: 7)
        color(theme.bg).setFill()
        path.fill()

        if isSelected {
            NSColor.controlAccentColor.setStroke()
            path.lineWidth = 2.5
            path.stroke()
        } else {
            NSColor.separatorColor.setStroke()
            path.lineWidth = 1
            path.stroke()
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .medium),
            .foregroundColor: color(theme.fg),
        ]
        let text = theme.title as NSString
        let size = text.size(withAttributes: attrs)
        text.draw(at: NSPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2 + 7),
                  withAttributes: attrs)

        // One-line style hint so the swatch explains itself.
        let desc = DeckTemplates.description(for: theme.id)
        if !desc.isEmpty {
            let c = color(theme.fg).withAlphaComponent(0.7)
            let dAttrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 8.5, weight: .regular),
                .foregroundColor: c,
            ]
            let dText = desc as NSString
            let dSize = dText.size(withAttributes: dAttrs)
            dText.draw(at: NSPoint(x: bounds.midX - dSize.width / 2, y: bounds.midY - dSize.height / 2 - 11),
                       withAttributes: dAttrs)
        }
    }

    override func mouseDown(with event: NSEvent) {
        onPick?()
    }

    private func color(_ hex: String) -> NSColor {
        let v = UInt64(hex, radix: 16) ?? 0
        return NSColor(red: CGFloat((v >> 16) & 0xFF) / 255,
                       green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}


/// Top-left origin view used for vertically stacked template cards in a scroll view.
private final class FlippedView: NSView {
    override var isFlipped: Bool { true }
}
