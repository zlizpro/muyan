import AppKit

/// Compact "document settings" card shown as a popover from the editor's
/// SlideSettingsBar. Writes straight back to the deck frontmatter via the
/// editor controller callbacks; never owns document state.
@MainActor
final class DeckSettingsCard: NSView {
    var onStylePreset: ((String) -> Void)?
    var onTheme: ((String) -> Void)?
    var onAspect: ((String) -> Void)?
    var onTransition: ((String) -> Void)?
    var onSlideNumber: ((String) -> Void)?
    var onAutoSlide: ((String) -> Void)?
    var onMoreSettings: (() -> Void)?
    var onDone: (() -> Void)?

    private let stylePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let themePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let aspectPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let transitionPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let slideNumberPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let autoSlidePopup = NSPopUpButton(frame: .zero, pullsDown: false)

    private static let autoSlideOptions: [(title: String, value: String)] = [
        (L10n.t("关闭", "Off"), "0"),
        (L10n.t("3 秒", "3 s"), "3000"),
        (L10n.t("5 秒", "5 s"), "5000"),
        (L10n.t("10 秒", "10 s"), "10000"),
        (L10n.t("15 秒", "15 s"), "15000"),
    ]

    override init(frame frameRect: NSRect) {
        super.init(frame: NSRect(x: 0, y: 0, width: 360, height: 344))

        let title = NSTextField(labelWithString: L10n.t("文档设置", "Deck Settings"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        let subtitle = NSTextField(labelWithString: L10n.t("应用到当前文档，写入开头 frontmatter", "Applies to the current deck's frontmatter"))
        subtitle.font = .systemFont(ofSize: 11)
        subtitle.textColor = .secondaryLabelColor

        func setup(_ popup: NSPopUpButton, action: Selector) {
            popup.controlSize = .regular
            popup.target = self
            popup.action = action
            popup.translatesAutoresizingMaskIntoConstraints = false
            popup.widthAnchor.constraint(greaterThanOrEqualToConstant: 196).isActive = true
        }
        setup(stylePopup, action: #selector(styleChanged(_:)))
        setup(themePopup, action: #selector(themeChanged(_:)))
        setup(aspectPopup, action: #selector(aspectChanged(_:)))
        setup(transitionPopup, action: #selector(transitionChanged(_:)))
        setup(slideNumberPopup, action: #selector(slideNumberChanged(_:)))
        setup(autoSlidePopup, action: #selector(autoSlideChanged(_:)))

        stylePopup.addItem(withTitle: L10n.t("选择风格…", "Choose a style…"))
        stylePopup.lastItem?.representedObject = ""
        for preset in StylePresets.all {
            stylePopup.addItem(withTitle: preset.title)
            stylePopup.lastItem?.representedObject = preset.id
        }

        // Themes: built-in + imported CSS themes.
        for t in DeckTemplates.themes() {
            themePopup.addItem(withTitle: DeckTemplates.label(for: t))
            themePopup.lastItem?.representedObject = t.id
        }

        for opt in SettingsWindowController.presentationPopupOptions(for: "aspectRatio") {
            aspectPopup.addItem(withTitle: opt.title)
            aspectPopup.lastItem?.representedObject = opt.value
        }

        for t in DeckTemplates.transitions {
            transitionPopup.addItem(withTitle: t.title)
            transitionPopup.lastItem?.representedObject = t.id
        }

        for opt in SettingsWindowController.presentationPopupOptions(for: "slideNumber") {
            slideNumberPopup.addItem(withTitle: opt.title)
            slideNumberPopup.lastItem?.representedObject = opt.value
        }

        for opt in Self.autoSlideOptions {
            autoSlidePopup.addItem(withTitle: opt.title)
            autoSlidePopup.lastItem?.representedObject = opt.value
        }

        func rowLabel(_ text: String) -> NSTextField {
            let l = NSTextField(labelWithString: text)
            l.alignment = .right
            l.font = .systemFont(ofSize: 12)
            l.textColor = .secondaryLabelColor
            return l
        }
        let grid = NSGridView(views: [
            [rowLabel(L10n.t("一键换风格", "Style preset")), stylePopup],
            [rowLabel(L10n.t("主题", "Theme")), themePopup],
            [rowLabel(L10n.t("画幅比例", "Aspect ratio")), aspectPopup],
            [rowLabel(L10n.t("全局换页", "Global transition")), transitionPopup],
            [rowLabel(L10n.t("全局页码", "Slide numbers")), slideNumberPopup],
            [rowLabel(L10n.t("自动播放", "Auto-advance")), autoSlidePopup],
        ])
        grid.rowSpacing = 10
        grid.columnSpacing = 12
        grid.column(at: 0).xPlacement = .trailing
        grid.column(at: 1).xPlacement = .fill
        grid.translatesAutoresizingMaskIntoConstraints = false

        let moreButton = NSButton(title: L10n.t("更多设置…", "More settings…"), target: self, action: #selector(morePressed))
        moreButton.bezelStyle = .rounded
        moreButton.controlSize = .regular
        moreButton.toolTip = L10n.t("打开完整的演示设置窗口", "Open the full presentation settings window")

        let doneButton = NSButton(title: L10n.t("完成", "Done"), target: self, action: #selector(donePressed))
        doneButton.bezelStyle = .rounded
        doneButton.controlSize = .regular
        doneButton.keyEquivalent = "\r"

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let footer = NSStackView(views: [moreButton, spacer, doneButton])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 8
        footer.translatesAutoresizingMaskIntoConstraints = false

        let stack = NSStackView(views: [title, subtitle, grid, footer])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 16),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -16),
            footer.widthAnchor.constraint(equalTo: stack.widthAnchor),
            grid.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func select(_ popup: NSPopUpButton, value: String, customTitle: (String) -> String) {
        if let idx = popup.itemArray.firstIndex(where: { ($0.representedObject as? String) == value }) {
            popup.selectItem(at: idx)
        } else {
            popup.addItem(withTitle: customTitle(value))
            popup.lastItem?.representedObject = value
            popup.selectItem(at: popup.numberOfItems - 1)
        }
    }

    /// Sync all popups from the document's current frontmatter values.
    func update(theme: String, aspect: String, transition: String, slideNumber: String, autoSlide: String) {
        select(themePopup, value: theme) { $0 }
        select(aspectPopup, value: aspect) { L10n.t("当前（\($0)）", "Current (\($0))") }
        select(transitionPopup, value: transition) { $0 }
        select(slideNumberPopup, value: slideNumber) { $0 }
        select(autoSlidePopup, value: autoSlide) { v in
            if let ms = Int(v), ms > 0 { return L10n.t("\(ms / 1000) 秒", "\(ms / 1000) s") }
            return L10n.t("关闭", "Off")
        }
    }

    func debugSummary() -> String {
        [themePopup, aspectPopup, transitionPopup, slideNumberPopup, autoSlidePopup]
            .map { $0.titleOfSelectedItem ?? "?" }
            .joined(separator: " | ")
    }

    /// Probe hook: mimic the user picking each dropdown value, firing the
    /// exact same callbacks as the popup actions.
    func debugSelect(theme: String?, aspect: String?, transition: String?,
                     slideNumber: String?, autoSlide: String?) {
        if let theme {
            select(themePopup, value: theme) { $0 }
            themeChanged(themePopup)
        }
        if let aspect {
            select(aspectPopup, value: aspect) { L10n.t("当前（\($0)）", "Current (\($0))") }
            aspectChanged(aspectPopup)
        }
        if let transition {
            select(transitionPopup, value: transition) { $0 }
            transitionChanged(transitionPopup)
        }
        if let slideNumber {
            select(slideNumberPopup, value: slideNumber) { $0 }
            slideNumberChanged(slideNumberPopup)
        }
        if let autoSlide {
            select(autoSlidePopup, value: autoSlide) { v in
                if let ms = Int(v), ms > 0 { return L10n.t("\(ms / 1000) 秒", "\(ms / 1000) s") }
                return L10n.t("关闭", "Off")
            }
            autoSlideChanged(autoSlidePopup)
        }
    }

    @objc private func styleChanged(_ sender: NSPopUpButton) {
        guard let id = sender.selectedItem?.representedObject as? String, !id.isEmpty else { return }
        onStylePreset?(id)
    }

    @objc private func themeChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onTheme?(v)
    }
    @objc private func aspectChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onAspect?(v)
    }
    @objc private func transitionChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onTransition?(v)
    }
    @objc private func slideNumberChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onSlideNumber?(v)
    }
    @objc private func autoSlideChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onAutoSlide?(v)
    }
    @objc private func morePressed() { onMoreSettings?() }
    @objc private func donePressed() { onDone?() }
}
