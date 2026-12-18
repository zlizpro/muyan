import AppKit

/// Visual "本页排版" form: every field maps to a Markdown block, so beginners
/// can edit one page without touching layout syntax or raw HTML.
@MainActor
final class SlideComposerViewController: NSViewController, NSTextFieldDelegate, NSTextViewDelegate {
    private var document: ComposerDocument
    private let overflow: Bool
    private let onApply: (ComposerDocument) -> Void
    private let pickImage: ((@escaping (String) -> Void) -> Void)?

    private let docView = ComposerFlippedView()
    private let stack = NSStackView()
    private let scroll = NSScrollView()
    private var extraTextView: NSTextView?
    private var textViews: [String: NSTextView] = [:]
    private let width: CGFloat = 460
    private let height: CGFloat = 560

    init(document: ComposerDocument, overflow: Bool = false,
         pickImage: ((@escaping (String) -> Void) -> Void)?,
         onApply: @escaping (ComposerDocument) -> Void) {
        self.document = document
        self.overflow = overflow
        self.pickImage = pickImage
        self.onApply = onApply
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let root = ComposerFlippedView(frame: NSRect(x: 0, y: 0, width: width, height: height))

        let recipe = SlideLayoutRecipes.recipe(for: document.recipeID)
        let titleLabel = NSTextField(labelWithString: L10n.t("本页排版", "Arrange this slide"))
        titleLabel.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLabel.frame = NSRect(x: 16, y: 10, width: width - 32, height: 18)
        root.addSubview(titleLabel)

        let subText: String
        if let r = recipe {
            subText = L10n.t("当前版式：\(r.title) · \(r.desc)。修改后点击「应用到本页」。",
                             "Layout: \(r.title) · \(r.desc). Click Apply when done.")
        } else {
            subText = L10n.t("修改后点击「应用到本页」。", "Click Apply when done.")
        }
        let subLabel = NSTextField(labelWithString: subText)
        subLabel.font = .systemFont(ofSize: 10.5)
        subLabel.textColor = .secondaryLabelColor
        subLabel.lineBreakMode = .byTruncatingTail
        subLabel.frame = NSRect(x: 16, y: 28, width: width - 32, height: 14)
        root.addSubview(subLabel)

        scroll.frame = NSRect(x: 0, y: 46, width: width, height: height - 46 - 44)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.documentView = docView
        root.addSubview(scroll)

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        docView.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: docView.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: docView.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: docView.topAnchor, constant: 12),
        ])

        buildFields()

        let tidy = NSButton(title: L10n.t("整理本页", "Tidy"), target: self, action: #selector(tidyTapped))
        tidy.bezelStyle = .rounded
        tidy.font = .systemFont(ofSize: 12)
        tidy.frame = NSRect(x: 16, y: height - 36, width: 88, height: 26)
        root.addSubview(tidy)

        let cancel = NSButton(title: L10n.t("取消", "Cancel"), target: self, action: #selector(cancelTapped))
        cancel.bezelStyle = .rounded
        cancel.font = .systemFont(ofSize: 12)
        cancel.frame = NSRect(x: width - 16 - 76 - 8 - 76, y: height - 36, width: 76, height: 26)
        root.addSubview(cancel)

        let apply = NSButton(title: L10n.t("应用到本页", "Apply"), target: self, action: #selector(applyTapped))
        apply.bezelStyle = .rounded
        apply.font = .systemFont(ofSize: 12, weight: .semibold)
        apply.keyEquivalent = "\r"
        apply.frame = NSRect(x: width - 16 - 76, y: height - 36, width: 76, height: 26)
        root.addSubview(apply)

        self.view = root
        self.preferredContentSize = NSSize(width: width, height: height)
        relayoutDocument()
    }

    private func buildFields() {
        stack.arrangedSubviews.forEach { stack.removeArrangedSubview($0); $0.removeFromSuperview() }
        textViews.removeAll()
        extraTextView = nil

        let issues = SlideLayoutHealth.issues(document: document, overflow: overflow)
        if !issues.isEmpty {
            let hasWarning = issues.contains { $0.severity == .warning }
            let label = NSTextField(wrappingLabelWithString: issues.map { "• " + $0.text }.joined(separator: "\n"))
            label.font = .systemFont(ofSize: 10.5)
            label.textColor = hasWarning ? .systemOrange : .secondaryLabelColor
            label.translatesAutoresizingMaskIntoConstraints = false
            label.widthAnchor.constraint(equalToConstant: 414).isActive = true
            stack.addArrangedSubview(label)
        }

        for field in document.fields {
            stack.addArrangedSubview(makeFieldRow(field))
        }
        if !document.extra.isEmpty {
            let extraField = ComposerField(id: "extra",
                                           labelZh: "其他内容（原样保留 Markdown）",
                                           labelEn: "Other content (kept as Markdown)",
                                           kind: .paragraph,
                                           placeholderZh: "", placeholderEn: "")
            let row = makeParagraphRow(extraField, value: document.extra)
            if let tv = textViews["extra"] { extraTextView = tv }
            stack.addArrangedSubview(row)
        }
    }

    private func makeLabel(_ field: ComposerField) -> NSTextField {
        let l = NSTextField(labelWithString: field.label)
        l.font = .systemFont(ofSize: 11, weight: .medium)
        l.textColor = .secondaryLabelColor
        return l
    }

    private func makeFieldRow(_ field: ComposerField) -> NSView {
        switch field.kind {
        case .line, .url:
            return makeLineRow(field, value: document.values[field.id]?.text ?? "")
        case .paragraph:
            return makeParagraphRow(field, value: document.values[field.id]?.text ?? "")
        case .bullets:
            return makeBulletsRow(field, items: document.values[field.id]?.bulletItems ?? [])
        case .image:
            return makeImageRow(field, value: document.values[field.id]?.text ?? "")
        }
    }

    private func makeLineRow(_ field: ComposerField, value: String, withImageButton: Bool = false) -> NSView {
        let row = NSStackView()
        row.orientation = .vertical
        row.alignment = .leading
        row.spacing = 4
        row.addArrangedSubview(makeLabel(field))
        let tf = NSTextField(string: value)
        tf.placeholderString = field.placeholder
        tf.font = .systemFont(ofSize: 12)
        tf.delegate = self
        tf.identifier = NSUserInterfaceItemIdentifier(field.id)
        tf.translatesAutoresizingMaskIntoConstraints = false
        if withImageButton {
            let h = NSStackView()
            h.orientation = .horizontal
            h.alignment = .centerY
            h.spacing = 6
            tf.widthAnchor.constraint(equalToConstant: 338).isActive = true
            let btn = NSButton(title: L10n.t("选择…", "Choose…"), target: self, action: #selector(pickImageTapped(_:)))
            btn.bezelStyle = .rounded
            btn.font = .systemFont(ofSize: 11)
            btn.controlSize = .small
            btn.identifier = NSUserInterfaceItemIdentifier(field.id + "#pick")
            h.addArrangedSubview(tf)
            h.addArrangedSubview(btn)
            row.addArrangedSubview(h)
        } else {
            tf.widthAnchor.constraint(equalToConstant: 414).isActive = true
            row.addArrangedSubview(tf)
        }
        return row
    }

    private func makeImageRow(_ field: ComposerField, value: String) -> NSView {
        makeLineRow(field, value: value, withImageButton: true)
    }

    private func makeParagraphRow(_ field: ComposerField, value: String) -> NSView {
        let row = NSStackView()
        row.orientation = .vertical
        row.alignment = .leading
        row.spacing = 4
        row.addArrangedSubview(makeLabel(field))
        let sv = NSScrollView()
        sv.hasVerticalScroller = true
        sv.autohidesScrollers = true
        sv.borderType = .bezelBorder
        sv.translatesAutoresizingMaskIntoConstraints = false
        sv.widthAnchor.constraint(equalToConstant: 414).isActive = true
        sv.heightAnchor.constraint(equalToConstant: field.id == "extra" ? 80 : 70).isActive = true
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 410, height: 68))
        tv.font = .systemFont(ofSize: 12)
        tv.isRichText = false
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.isVerticallyResizable = true
        tv.autoresizingMask = [.width]
        tv.textContainer?.widthTracksTextView = true
        tv.textContainerInset = NSSize(width: 4, height: 4)
        tv.string = value
        tv.delegate = self
        tv.identifier = NSUserInterfaceItemIdentifier(field.id)
        textViews[field.id] = tv
        sv.documentView = tv
        row.addArrangedSubview(sv)
        return row
    }

    private func makeBulletsRow(_ field: ComposerField, items: [String]) -> NSView {
        let row = NSStackView()
        row.orientation = .vertical
        row.alignment = .leading
        row.spacing = 4
        row.addArrangedSubview(makeLabel(field))
        let editor = ComposerBulletsEditor(field: field, items: items.isEmpty ? [""] : items) { [weak self] newItems in
            self?.document.values[field.id] = .bullets(newItems.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        } onHeightChange: { [weak self] in
            self?.relayoutDocument()
        }
        editor.translatesAutoresizingMaskIntoConstraints = false
        row.addArrangedSubview(editor)
        return row
    }

    private func relayoutDocument() {
        guard isViewLoaded else { return }
        docView.frame = NSRect(x: 0, y: 0, width: width - 16, height: max(docView.frame.height, 1))
        docView.layoutSubtreeIfNeeded()
        stack.layoutSubtreeIfNeeded()
        let fit = stack.fittingSize
        let docHeight = max(fit.height + 24, 1)
        docView.frame = NSRect(x: 0, y: 0, width: width - 16, height: docHeight)
        scroll.documentView = docView
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    // MARK: - editing callbacks

    func controlTextDidChange(_ obj: Notification) {
        guard let tf = obj.object as? NSTextField, let id = tf.identifier?.rawValue else { return }
        if id.hasPrefix("extra") {
            document.extra = tf.stringValue
        } else if id.contains("#") {
            return
        } else if !id.hasPrefix("bullet#") {
            document.values[id] = .text(tf.stringValue)
        }
    }

    func textDidChange(_ notification: Notification) {
        guard let tv = notification.object as? NSTextView, let id = tv.identifier?.rawValue else { return }
        if id == "extra" { document.extra = tv.string }
        else { document.values[id] = .text(tv.string) }
    }

    @objc private func tidyTapped() {
        document = SlideLayoutHealth.tidy(document)
        buildFields()
        relayoutDocument()
    }

    @objc private func pickImageTapped(_ sender: NSButton) {
        guard let id = sender.identifier?.rawValue.replacingOccurrences(of: "#pick", with: "") else { return }
        guard let pickImage else { return }
        pickImage { [weak self, weak sender] path in
            guard let self else { return }
            self.document.values[id] = .text(path)
            if let tf = sender?.superview?.subviews.compactMap({ $0 as? NSTextField }).first {
                tf.stringValue = path
            } else {
                // Fallback: update the matching text field by identifier.
                if let tf = self.view.firstDescendant(withID: id) as? NSTextField { tf.stringValue = path }
            }
            self.buildFields()
            self.relayoutDocument()
        }
    }

    @objc private func cancelTapped() {
        view.window?.performClose(nil)
    }

    @objc private func applyTapped() {
        view.window?.makeFirstResponder(nil)
        if let tv = extraTextView, !document.extra.isEmpty { document.extra = tv.string }
        onApply(document)
    }
}

private final class ComposerFlippedView: NSView {
    override var isFlipped: Bool { true }
}

private extension NSView {
    func firstDescendant(withID id: String) -> NSView? {
        if identifier?.rawValue == id { return self }
        for sub in subviews {
            if let v = sub.firstDescendant(withID: id) { return v }
        }
        return nil
    }
}

@MainActor
private final class ComposerBulletsEditor: NSView, NSTextFieldDelegate {
    private let field: ComposerField
    private var items: [String]
    private let onChange: ([String]) -> Void
    private let onHeightChange: () -> Void
    private let stack = NSStackView()
    private var rowFields: [NSTextField] = []

    init(field: ComposerField, items: [String], onChange: @escaping ([String]) -> Void, onHeightChange: @escaping () -> Void) {
        self.field = field
        self.items = items
        self.onChange = onChange
        self.onHeightChange = onHeightChange
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            widthAnchor.constraint(equalToConstant: 414),
        ])
        rebuild()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func rebuild() {
        stack.arrangedSubviews.forEach { stack.removeArrangedSubview($0); $0.removeFromSuperview() }
        rowFields.removeAll()
        for (i, value) in items.enumerated() {
            let row = NSStackView()
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 4
            let tf = NSTextField(string: value)
            tf.placeholderString = field.placeholder
            tf.font = .systemFont(ofSize: 12)
            tf.delegate = self
            tf.tag = i
            tf.translatesAutoresizingMaskIntoConstraints = false
            tf.widthAnchor.constraint(equalToConstant: 380).isActive = true
            rowFields.append(tf)
            let minus = NSButton(title: "−", target: self, action: #selector(removeRow(_:)))
            minus.bezelStyle = .rounded
            minus.font = .systemFont(ofSize: 11)
            minus.controlSize = .small
            minus.tag = i
            minus.widthAnchor.constraint(equalToConstant: 26).isActive = true
            row.addArrangedSubview(tf)
            row.addArrangedSubview(minus)
            stack.addArrangedSubview(row)
        }
        let add = NSButton(title: L10n.t("＋ 添加要点", "＋ Add point"), target: self, action: #selector(addRow))
        add.bezelStyle = .inline
        add.isBordered = false
        add.font = .systemFont(ofSize: 11.5, weight: .medium)
        add.contentTintColor = .controlAccentColor
        stack.addArrangedSubview(add)
    }

    @objc private func addRow() {
        items.append("")
        rebuild()
        onHeightChange()
        rowFields.last?.becomeFirstResponder()
    }

    @objc private func removeRow(_ sender: NSButton) {
        guard items.indices.contains(sender.tag) else { return }
        items.remove(at: sender.tag)
        if items.isEmpty { items = [""] }
        rebuild()
        onChange(items)
        onHeightChange()
    }

    func controlTextDidChange(_ obj: Notification) {
        guard let tf = obj.object as? NSTextField, items.indices.contains(tf.tag) else { return }
        items[tf.tag] = tf.stringValue
        onChange(items)
    }
}
