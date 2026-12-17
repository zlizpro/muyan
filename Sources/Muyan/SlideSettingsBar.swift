import AppKit

/// Visible "current slide settings" bar for zero-learning editing.
/// Writes back through the editor controller; never owns document state.
@MainActor
final class SlideSettingsBar: NSView {
    var onLayout: ((String) -> Void)?
    var onBackground: ((String) -> Void)?
    var onTransition: ((String) -> Void)?
    var onVisibility: ((String) -> Void)?
    var onNewPage: (() -> Void)?
    var onDeckSettings: ((NSView) -> Void)?
    var onPageAction: ((String) -> Void)?
    var onInsertAction: ((String) -> Void)?
    var onCommandPalette: (() -> Void)?

    private let layoutPopup = NSPopUpButton()
    private let bgPopup = NSPopUpButton()
    private let transPopup = NSPopUpButton()
    private let visPopup = NSPopUpButton()
    private let newPageButton = NSButton(title: "", target: nil, action: nil)
    private let deckSettingsButton = NSButton(title: "", target: nil, action: nil)
    private let pageMenuButton = NSPopUpButton(frame: .zero, pullsDown: true)
    private let insertButton = NSPopUpButton(frame: .zero, pullsDown: true)
    private let commandButton = NSButton(title: "", target: nil, action: nil)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor

        let title = NSTextField(labelWithString: L10n.t("本页设置", "Slide"))
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        title.textColor = .secondaryLabelColor

        func setup(_ popup: NSPopUpButton, width: CGFloat) {
            popup.controlSize = .small
            popup.font = .systemFont(ofSize: 11)
            popup.translatesAutoresizingMaskIntoConstraints = false
            popup.widthAnchor.constraint(greaterThanOrEqualToConstant: width).isActive = true
            popup.target = self
        }
        setup(layoutPopup, width: 96); layoutPopup.action = #selector(layoutChanged(_:))
        setup(bgPopup, width: 96); bgPopup.action = #selector(bgChanged(_:))
        setup(transPopup, width: 96); transPopup.action = #selector(transChanged(_:))
        setup(visPopup, width: 112); visPopup.action = #selector(visChanged(_:))

        // Layout options (exclude "default"; explicit default is represented by empty).
        layoutPopup.addItem(withTitle: L10n.t("默认布局", "Default layout"))
        layoutPopup.lastItem?.representedObject = "default"
        for v in DirectiveRegistry.layoutValues where v != "default" {
            layoutPopup.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: "layout"))
            layoutPopup.lastItem?.representedObject = v
        }

        bgPopup.addItem(withTitle: L10n.t("背景：跟随主题", "Bg: theme"))
        bgPopup.lastItem?.representedObject = "clear"
        let colors: [(String, String, String)] = [
            ("深蓝", "Navy", "#0f172a"), ("暖白", "Warm White", "#f8fafc"),
            ("浅灰", "Light Gray", "#f3f4f6"), ("纯黑", "Black", "#111111"),
            ("暗红", "Dark Red", "#7f1d1d"), ("墨绿", "Dark Green", "#064e3b"),
            ("紫色", "Purple", "#4c1d95")
        ]
        for (zh, en, hex) in colors {
            bgPopup.addItem(withTitle: L10n.t("背景：\(zh)", "Bg: \(en)"))
            bgPopup.lastItem?.representedObject = hex
        }
        bgPopup.addItem(withTitle: L10n.t("背景：渐变", "Bg: gradient"))
        bgPopup.lastItem?.representedObject = "gradient"
        bgPopup.addItem(withTitle: L10n.t("背景：图片…", "Bg: Image…"))
        bgPopup.lastItem?.representedObject = "pick-image"

        transPopup.addItem(withTitle: L10n.t("换页：跟随全局", "Transition: deck"))
        transPopup.lastItem?.representedObject = ""
        for v in DirectiveRegistry.transitionValues {
            transPopup.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: "transition"))
            transPopup.lastItem?.representedObject = v
        }

        for v in ["normal", "hidden", "uncounted"] {
            visPopup.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: "visibility"))
            visPopup.lastItem?.representedObject = v
        }

        newPageButton.title = L10n.t("＋ 新页", "＋ New slide")
        newPageButton.bezelStyle = .rounded
        newPageButton.controlSize = .small
        newPageButton.font = .systemFont(ofSize: 11, weight: .medium)
        newPageButton.target = self
        newPageButton.action = #selector(newPagePressed)

        deckSettingsButton.title = L10n.t("文档设置…", "Deck settings…")
        deckSettingsButton.bezelStyle = .rounded
        deckSettingsButton.controlSize = .small
        deckSettingsButton.font = .systemFont(ofSize: 11)
        deckSettingsButton.target = self
        deckSettingsButton.action = #selector(deckSettingsPressed)
        deckSettingsButton.toolTip = L10n.t("主题、画幅、全局换页、页码等", "Theme, size, global transition, slide numbers…")

        pageMenuButton.controlSize = .small
        pageMenuButton.font = .systemFont(ofSize: 11)
        pageMenuButton.translatesAutoresizingMaskIntoConstraints = false
        pageMenuButton.addItem(withTitle: L10n.t("页面操作 ▾", "Page actions ▾"))
        let actions: [(String, String)] = [
            ("duplicate", L10n.t("复制本页", "Duplicate slide")),
            ("delete", L10n.t("删除本页…", "Delete slide…")),
            ("up", L10n.t("上移本页", "Move slide up")),
            ("down", L10n.t("下移本页", "Move slide down")),
            ("cover", L10n.t("设为封面", "Set as cover")),
            ("section", L10n.t("设为章节", "Set as section")),
            ("end", L10n.t("设为结束页", "Set as end slide")),
        ]
        for (id, title) in actions {
            pageMenuButton.addItem(withTitle: title)
            pageMenuButton.lastItem?.representedObject = id
        }
        pageMenuButton.target = self
        pageMenuButton.action = #selector(pageMenuSelected(_:))
        if let menu = pageMenuButton.menu {
            menu.addItem(.separator())
            func addSub(_ title: String, items: [(String, String)]) {
                let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
                let sub = NSMenu(title: title)
                for (id, label) in items {
                    let it = NSMenuItem(title: label, action: #selector(pageSubAction(_:)), keyEquivalent: "")
                    it.target = self
                    it.representedObject = id
                    sub.addItem(it)
                }
                root.submenu = sub
                menu.addItem(root)
            }
            addSub(L10n.t("本页页码 ▸", "Slide number ▸"), items: [
                ("paginate:", L10n.t("跟随文档", "Follow deck")),
                ("paginate:true", L10n.t("显示页码", "Show")),
                ("paginate:false", L10n.t("隐藏页码", "Hide")),
                ("paginate:skip", L10n.t("不计入总数（skip）", "Skip counting")),
            ])
            addSub(L10n.t("列表显示 ▸", "List mode ▸"), items: [
                ("list:normal", L10n.t("全部显示", "All at once")),
                ("list:steps", L10n.t("逐条出现", "Step by step")),
            ])
            addSub(L10n.t("自动动画 ▸", "Auto-Animate ▸"), items: [
                ("autoAnimate:true", L10n.t("开启", "On")),
                ("autoAnimate:false", L10n.t("关闭", "Off")),
            ])
            let notes = NSMenuItem(title: L10n.t("编辑演讲者备注…", "Speaker notes…"), action: #selector(notesAction), keyEquivalent: "")
            notes.target = self
            menu.addItem(notes)
        }

        insertButton.controlSize = .small
        insertButton.font = .systemFont(ofSize: 11)
        insertButton.translatesAutoresizingMaskIntoConstraints = false
        insertButton.addItem(withTitle: L10n.t("＋ 插入 ▾", "＋ Insert ▾"))
        let inserts: [(String, String)] = [
            ("slide-break", L10n.t("新的一页", "New slide")),
            ("h1", L10n.t("标题 1", "Heading 1")),
            ("h2", L10n.t("标题 2", "Heading 2")),
            ("h3", L10n.t("标题 3", "Heading 3")),
            ("ul", L10n.t("无序列表", "Bullet list")),
            ("ol", L10n.t("有序列表", "Numbered list")),
            ("quote", L10n.t("引用", "Quote")),
            ("image", L10n.t("图片…", "Image…")),
            ("table", L10n.t("表格", "Table")),
            ("math", L10n.t("公式块", "Math block")),
            ("code", L10n.t("代码块…", "Code block…")),
            ("mermaid", L10n.t("Mermaid 图", "Mermaid diagram")),
            ("note", L10n.t("演讲者备注", "Speaker note")),
            ("outline", L10n.t("从大纲生成多页…", "Slides from outline…")),
        ]
        for (id, title) in inserts {
            insertButton.addItem(withTitle: title)
            insertButton.lastItem?.representedObject = id
        }
        insertButton.target = self
        insertButton.action = #selector(insertMenuSelected(_:))

        commandButton.title = L10n.t("命令…", "Commands…")
        commandButton.bezelStyle = .rounded
        commandButton.controlSize = .small
        commandButton.font = .systemFont(ofSize: 11)
        commandButton.target = self
        commandButton.action = #selector(commandPressed)
        commandButton.toolTip = L10n.t("搜索命令：例如「两栏」「隐藏本页」「深蓝背景」", "Search commands, e.g. two columns, hide slide, navy background")

        let stack = NSStackView(views: [title, layoutPopup, bgPopup, transPopup, visPopup, insertButton, newPageButton, pageMenuButton, commandButton, deckSettingsButton])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func select(_ popup: NSPopUpButton, value: String) {
        if let idx = popup.itemArray.firstIndex(where: { ($0.representedObject as? String) == value }) {
            popup.selectItem(at: idx)
        } else {
            popup.selectItem(at: 0)
        }
    }

    /// Update popup selections from the current slide meta/class values.
    func update(layout: String, background: String, transition: String, visibility: String) {
        select(layoutPopup, value: layout)
        select(bgPopup, value: background)
        select(transPopup, value: transition)
        select(visPopup, value: visibility)
    }

    func setVisible(_ visible: Bool) {
        isHidden = !visible
    }

    func debugSummary() -> String {
        [layoutPopup, bgPopup, transPopup, visPopup].map { $0.titleOfSelectedItem ?? "?" }.joined(separator: " | ")
    }

    @objc private func layoutChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onLayout?(v == "default" ? "" : v)
    }
    @objc private func bgChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onBackground?(v)
    }
    @objc private func transChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onTransition?(v)
    }
    @objc private func visChanged(_ sender: NSPopUpButton) {
        guard let v = sender.selectedItem?.representedObject as? String else { return }
        onVisibility?(v)
    }
    @objc private func newPagePressed() { onNewPage?() }
    @objc private func deckSettingsPressed() { onDeckSettings?(deckSettingsButton) }
    /// Anchor for the compact deck settings popover.
    var deckSettingsAnchorView: NSView { deckSettingsButton }
    @objc private func commandPressed() { onCommandPalette?() }
    @objc private func insertMenuSelected(_ sender: NSPopUpButton) {
        guard let id = sender.selectedItem?.representedObject as? String else { return }
        onInsertAction?(id)
    }
    @objc private func pageMenuSelected(_ sender: NSPopUpButton) {
        guard let id = sender.selectedItem?.representedObject as? String else { return }
        onPageAction?(id)
    }
    @objc private func pageSubAction(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        onPageAction?(id)
    }
    @objc private func notesAction() { onPageAction?("notes") }
}
