import AppKit
import Foundation
import UniformTypeIdentifiers
import WebKit

/// "New Deck" sheet (v2): grouped two-column layout.
/// Left: 1) starter templates (4 quick cards + more dropdown) 2) theme &
/// transition dropdowns 3) title & filename. Right: large live preview.
/// All layout uses Auto Layout so controls never overlap at any window size.
@MainActor
final class NewDeckSheet: NSObject, NSTextFieldDelegate {
    private var sheet: NSWindow?
    private let preview = PreviewWebView()
    private var templateIndex = DeckTemplates.all.firstIndex(where: { $0.id == "novice-report" }) ?? 0
    private var themeID = SettingsStore.defaultTheme
    private var transitionID = SettingsStore.defaultTransition
    private var templateCards: [TemplateCardView] = []
    private let moreTemplatesPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let themePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let transitionPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let previewSummaryLabel = NSTextField(labelWithString: "")
    private let moreTemplateHintLabel = NSTextField(labelWithString: "")
    private var previewWorkItem: DispatchWorkItem?
    private let nameField = NSTextField()
    private let titleField = NSTextField()
    private var moreTemplateIndices: [Int] = []
    private let quickTemplateIDs = ["novice-report", "novice-course", "novice-talk", "novice-product"]
    private var onCreated: ((URL) -> Void)?

    func present(from parent: NSWindow, onCreated: @escaping (URL) -> Void) {
        self.onCreated = onCreated
        let rect = NSRect(x: 0, y: 0, width: 1000, height: 580)
        let win = NSWindow(contentRect: rect, styleMask: [.titled], backing: .buffered, defer: false)
        win.title = L10n.t("新建幻灯片", "New Presentation")
        sheet = win
        let content = NSView(frame: rect)
        win.contentView = content

        // Header
        let header = NSTextField(labelWithString: L10n.t("新建演示", "New Presentation"))
        header.font = .systemFont(ofSize: 20, weight: .semibold)
        let subtitle = NSTextField(labelWithString: L10n.t(
            "选一个起步模板，再挑主题和换页；创建后所有设置都可以在编辑器里继续修改。",
            "Pick a starter, theme and transition; everything stays editable in the editor."))
        subtitle.font = .systemFont(ofSize: 12)
        subtitle.textColor = .secondaryLabelColor
        subtitle.lineBreakMode = .byTruncatingTail
        subtitle.maximumNumberOfLines = 1
        let headerStack = NSStackView(views: [header, subtitle])
        headerStack.orientation = .vertical
        headerStack.alignment = .leading
        headerStack.spacing = 4
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(headerStack)
        let headerDivider = NSBox()
        headerDivider.boxType = .separator
        headerDivider.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(headerDivider)

        // Left column
        let left = NSStackView()
        left.orientation = .vertical
        left.alignment = .leading
        left.spacing = 16
        left.translatesAutoresizingMaskIntoConstraints = false

        // 1. Templates
        let step1 = sectionTitle(L10n.t("起步模板", "Starter Template"), step: 1)
        let quickIndices: [Int] = quickTemplateIDs.compactMap { id in DeckTemplates.all.firstIndex { $0.id == id } }
        let pairs: [(Int, Int)] = [(quickIndices[0], quickIndices[1]), (quickIndices[2], quickIndices[3])]
        var rows: [NSStackView] = []
        for pair in pairs {
            let row = NSStackView()
            row.orientation = .horizontal
            row.spacing = 12
            row.alignment = .top
            for idx in [pair.0, pair.1] {
                let tpl = DeckTemplates.all[idx]
                let card = TemplateCardView(template: tpl)
                card.onTap = { [weak self] in self?.selectTemplate(idx) }
                card.widthAnchor.constraint(equalToConstant: 252).isActive = true
                templateCards.append(card)
                row.addArrangedSubview(card)
            }
            rows.append(row)
        }
        let templateGrid = NSStackView(views: rows)
        templateGrid.orientation = .vertical
        templateGrid.alignment = .leading
        templateGrid.spacing = 10

        // More templates dropdown (everything not in the 4 quick cards).
        let moreLabel = NSTextField(labelWithString: L10n.t("更多模板", "More templates"))
        moreLabel.font = .systemFont(ofSize: 11)
        moreLabel.textColor = .secondaryLabelColor
        moreTemplatesPopup.controlSize = .regular
        moreTemplatesPopup.font = .systemFont(ofSize: 12)
        moreTemplatesPopup.widthAnchor.constraint(equalToConstant: 250).isActive = true
        moreTemplatesPopup.addItem(withTitle: L10n.t("其他模板…", "Other templates…"))
        moreTemplatesPopup.lastItem?.representedObject = ""
        for (i, t) in DeckTemplates.all.enumerated() where !quickIndices.contains(i) {
            moreTemplatesPopup.addItem(withTitle: t.title)
            moreTemplatesPopup.lastItem?.representedObject = "\(i)"
            moreTemplateIndices.append(i)
        }
        moreTemplatesPopup.target = self
        moreTemplatesPopup.action = #selector(moreTemplateChanged(_:))
        let moreRow = NSStackView(views: [moreLabel, moreTemplatesPopup])
        moreRow.orientation = .horizontal
        moreRow.spacing = 8
        moreRow.alignment = .centerY
        moreTemplateHintLabel.font = .systemFont(ofSize: 11)
        moreTemplateHintLabel.textColor = .secondaryLabelColor
        moreTemplateHintLabel.lineBreakMode = .byTruncatingTail
        moreTemplateHintLabel.maximumNumberOfLines = 1
        moreTemplateHintLabel.widthAnchor.constraint(equalToConstant: 516).isActive = true
        let section1 = NSStackView(views: [step1, templateGrid, moreRow, moreTemplateHintLabel])
        section1.orientation = .vertical
        section1.alignment = .leading
        section1.spacing = 8
        left.addArrangedSubview(section1)

        // 2. Appearance
        let step2 = sectionTitle(L10n.t("外观", "Appearance"), step: 2)
        func fieldColumn(_ label: String, _ control: NSView) -> NSStackView {
            let l = NSTextField(labelWithString: label)
            l.font = .systemFont(ofSize: 11)
            l.textColor = .secondaryLabelColor
            control.widthAnchor.constraint(equalToConstant: 250).isActive = true
            let s = NSStackView(views: [l, control])
            s.orientation = .vertical
            s.alignment = .leading
            s.spacing = 4
            return s
        }
        themePopup.controlSize = .regular
        themePopup.font = .systemFont(ofSize: 12)
        for t in DeckTemplates.themes() {
            themePopup.addItem(withTitle: DeckTemplates.label(for: t))
            themePopup.lastItem?.representedObject = t.id
        }
        if let idx = themePopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == themeID }) {
            themePopup.selectItem(at: idx)
        }
        themePopup.target = self
        themePopup.action = #selector(themeChanged(_:))
        transitionPopup.controlSize = .regular
        transitionPopup.font = .systemFont(ofSize: 12)
        for t in DeckTemplates.transitions {
            transitionPopup.addItem(withTitle: t.title)
            transitionPopup.lastItem?.representedObject = t.id
        }
        if let idx = transitionPopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == transitionID }) {
            transitionPopup.selectItem(at: idx)
        }
        transitionPopup.target = self
        transitionPopup.action = #selector(transitionChanged)
        let appearanceRow = NSStackView(views: [
            fieldColumn(L10n.t("主题", "Theme"), themePopup),
            fieldColumn(L10n.t("换页动画", "Transition"), transitionPopup),
        ])
        appearanceRow.orientation = .horizontal
        appearanceRow.spacing = 12
        appearanceRow.alignment = .top
        let section2 = NSStackView(views: [step2, appearanceRow])
        section2.orientation = .vertical
        section2.alignment = .leading
        section2.spacing = 8
        left.addArrangedSubview(section2)

        // 3. Title & filename
        let step3 = sectionTitle(L10n.t("标题与文件名", "Title & File"), step: 3)
        titleField.placeholderString = L10n.t("如：季度工作汇报", "e.g. Quarterly Review")
        titleField.font = .systemFont(ofSize: 12)
        titleField.controlSize = .regular
        titleField.delegate = self
        nameField.placeholderString = L10n.t("留空则使用标题", "Uses title if empty")
        nameField.font = .systemFont(ofSize: 12)
        nameField.controlSize = .regular
        let fieldsRow = NSStackView(views: [
            fieldColumn(L10n.t("演示标题（可选）", "Presentation title (optional)"), titleField),
            fieldColumn(L10n.t("文件名", "File name"), nameField),
        ])
        fieldsRow.orientation = .horizontal
        fieldsRow.spacing = 12
        fieldsRow.alignment = .top
        let section3 = NSStackView(views: [step3, fieldsRow])
        section3.orientation = .vertical
        section3.alignment = .leading
        section3.spacing = 8
        left.addArrangedSubview(section3)

        // Right column: live preview
        let right = NSStackView()
        right.orientation = .vertical
        right.alignment = .leading
        right.spacing = 8
        right.translatesAutoresizingMaskIntoConstraints = false
        let previewHeader = NSStackView()
        previewHeader.orientation = .horizontal
        previewHeader.alignment = .firstBaseline
        previewHeader.spacing = 8
        let previewTitle = NSTextField(labelWithString: L10n.t("实时预览", "Live Preview"))
        previewTitle.font = .systemFont(ofSize: 12, weight: .semibold)
        previewSummaryLabel.font = .systemFont(ofSize: 11)
        previewSummaryLabel.textColor = .secondaryLabelColor
        previewHeader.addArrangedSubview(previewTitle)
        previewHeader.addArrangedSubview(previewSummaryLabel)
        right.addArrangedSubview(previewHeader)
        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.wantsLayer = true
        preview.layer?.cornerRadius = 10
        preview.layer?.masksToBounds = true
        preview.layer?.backgroundColor = NSColor.black.cgColor
        preview.widthAnchor.constraint(equalToConstant: 400).isActive = true
        preview.heightAnchor.constraint(equalTo: preview.widthAnchor, multiplier: 9.0 / 16.0).isActive = true
        preview.configure()
        right.addArrangedSubview(preview)
        let previewNote = NSTextField(wrappingLabelWithString: L10n.t(
            "预览会跟着模板、主题和标题立刻变化；更多设置创建后可在「文档设置…」里继续调整。",
            "Preview follows the template, theme and title instantly; refine later under Deck Settings…"))
        previewNote.font = .systemFont(ofSize: 11)
        previewNote.textColor = .secondaryLabelColor
        previewNote.widthAnchor.constraint(equalToConstant: 400).isActive = true
        right.addArrangedSubview(previewNote)

        let main = NSStackView(views: [left, right])
        main.orientation = .horizontal
        main.alignment = .top
        main.spacing = 24
        main.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(main)

        // Footer
        let footerDivider = NSBox()
        footerDivider.boxType = .separator
        footerDivider.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(footerDivider)
        let tip = NSTextField(labelWithString: L10n.t("创建后所有选项仍可修改。", "Everything stays editable after creation."))
        tip.font = .systemFont(ofSize: 11)
        tip.textColor = .secondaryLabelColor
        let cancel = NSButton(title: L10n.t("取消", "Cancel"), target: self, action: #selector(cancelPressed))
        cancel.keyEquivalent = "\u{1b}"
        cancel.bezelStyle = .rounded
        cancel.controlSize = .large
        let create = NSButton(title: L10n.t("创建", "Create"), target: self, action: #selector(createPressed))
        create.keyEquivalent = "\r"
        create.bezelStyle = .rounded
        create.controlSize = .large
        let footerButtons = NSStackView(views: [cancel, create])
        footerButtons.orientation = .horizontal
        footerButtons.spacing = 10
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footer = NSStackView(views: [tip, spacer, footerButtons])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(footer)

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            headerStack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            headerStack.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -28),
            headerDivider.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 14),
            headerDivider.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            headerDivider.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            headerDivider.heightAnchor.constraint(equalToConstant: 1),
            main.topAnchor.constraint(equalTo: headerDivider.bottomAnchor, constant: 18),
            main.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            main.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -28),
            left.widthAnchor.constraint(equalToConstant: 520),
            right.widthAnchor.constraint(equalToConstant: 400),
            footerDivider.topAnchor.constraint(equalTo: main.bottomAnchor, constant: 14),
            footerDivider.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            footerDivider.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            footerDivider.heightAnchor.constraint(equalToConstant: 1),
            footer.topAnchor.constraint(equalTo: footerDivider.bottomAnchor, constant: 12),
            footer.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            footer.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -28),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -18),
        ])

        // Sync current selection (default may be a "more" template).
        selectTemplate(templateIndex, updatePopup: true)
        parent.beginSheet(win)
        win.makeFirstResponder(titleField)
    }

    private func sectionTitle(_ title: String, step: Int) -> NSView {
        let badge = NSTextField(labelWithString: "\(step)")
        badge.font = .systemFont(ofSize: 11, weight: .semibold)
        badge.textColor = .controlAccentColor
        badge.alignment = .center
        badge.wantsLayer = true
        badge.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.12).cgColor
        badge.layer?.cornerRadius = 9
        badge.widthAnchor.constraint(equalToConstant: 18).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 18).isActive = true
        let label = NSTextField(labelWithString: title)
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .labelColor
        let row = NSStackView(views: [badge, label])
        row.orientation = .horizontal
        row.spacing = 7
        row.alignment = .centerY
        return row
    }

    // MARK: - selection / actions

    private func selectTemplate(_ index: Int, updatePopup: Bool = true) {
        guard DeckTemplates.all.indices.contains(index) else { return }
        templateIndex = index
        let selectedID = DeckTemplates.all[index].id
        if let quickIdx = quickTemplateIDs.firstIndex(of: selectedID) {
            for (i, card) in templateCards.enumerated() { card.isSelected = (i == quickIdx) }
            if updatePopup { moreTemplatesPopup.selectItem(at: 0) }
        } else {
            for card in templateCards { card.isSelected = false }
            if updatePopup {
                if let itemIdx = moreTemplatesPopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == "\(index)" }) {
                    moreTemplatesPopup.selectItem(at: itemIdx)
                }
            }
        }
        let tpl = DeckTemplates.all[index]
        moreTemplateHintLabel.stringValue = L10n.t("当前模板：", "Selected: ") + tpl.title + " · " + tpl.subtitle
        refreshPreview()
    }

    @objc private func moreTemplateChanged(_ sender: NSPopUpButton) {
        guard let s = sender.selectedItem?.representedObject as? String, let idx = Int(s) else { return }
        selectTemplate(idx, updatePopup: false)
    }

    func controlTextDidChange(_ obj: Notification) {
        if let field = obj.object as? NSTextField, field === titleField {
            refreshPreview()
        }
    }

    @objc private func themeChanged(_ sender: NSPopUpButton) {
        guard let id = sender.selectedItem?.representedObject as? String else { return }
        themePicked(id)
    }

    func debugSelectTemplate(_ index: Int) {
        selectTemplate(index)
    }

    func debugSelectedTemplate() -> String { "\(templateIndex):\(DeckTemplates.all[templateIndex].id)" }

    private func themePicked(_ id: String) {
        themeID = id
        if let idx = themePopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == id }) {
            themePopup.selectItem(at: idx)
        }
        refreshPreview()
    }

    @objc private func transitionChanged() {
        if let id = transitionPopup.selectedItem?.representedObject as? String {
            transitionID = id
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

    private func refreshPreview() {
        previewWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let sheet = self.sheet, let window = sheet.contentView?.window else { return }
            // Only render while the sheet is still on screen.
            _ = window
            let tpl = DeckTemplates.all[self.templateIndex]
            var text = tpl.build(self.themeID, self.transitionID)
            let title = self.titleField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !title.isEmpty {
                let safeTitle = title.replacingOccurrences(of: "\n", with: " ")
                if let r = text.range(of: "^# .*$", options: .regularExpression) {
                    text = text.replacingCharacters(in: r, with: "# \(safeTitle)")
                }
            }
            self.preview.push(deck: MarkdownPipeline.render(text: text), jumpTo: 0)
        }
        previewWorkItem = work
        let delay: TimeInterval = titleField.currentEditor() != nil ? 0.12 : 0
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        let themeTitle = DeckTemplates.themes().first(where: { $0.id == themeID }).map { DeckTemplates.label(for: $0) } ?? themeID
        let trTitle = DeckTemplates.transitions.first(where: { $0.id == transitionID })?.title ?? transitionID
        previewSummaryLabel.stringValue = "\(themeTitle) · \(trTitle)"
    }
}

/// Clickable quick-template card showing both title and description.
@MainActor
final class TemplateCardView: NSView {
    let template: DeckTemplates.Template
    var onTap: (() -> Void)?
    var isSelected = false {
        didSet { updateAppearance() }
    }
    private let nameLabel: NSTextField
    private let descLabel: NSTextField

    init(template: DeckTemplates.Template) {
        self.template = template
        nameLabel = NSTextField(labelWithString: template.title)
        descLabel = NSTextField(wrappingLabelWithString: template.subtitle)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.borderWidth = 1.5
        nameLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        nameLabel.textColor = .labelColor
        nameLabel.lineBreakMode = .byTruncatingTail
        descLabel.font = .systemFont(ofSize: 11)
        descLabel.textColor = .secondaryLabelColor
        descLabel.maximumNumberOfLines = 2
        descLabel.lineBreakMode = .byWordWrapping
        let stack = NSStackView(views: [nameLabel, descLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 3
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -9),
            heightAnchor.constraint(equalToConstant: 68),
        ])
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        setAccessibilityLabel(template.title)
        setAccessibilityHelp(template.subtitle)
        updateAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onTap?() }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 49 { onTap?() }
        else { super.keyDown(with: event) }
    }

    private func updateAppearance() {
        layer?.borderColor = (isSelected ? NSColor.controlAccentColor : NSColor.separatorColor).cgColor
        layer?.backgroundColor = (isSelected ? NSColor.controlAccentColor.withAlphaComponent(0.08) : NSColor.controlBackgroundColor).cgColor
        layer?.borderWidth = isSelected ? 2 : 1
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
