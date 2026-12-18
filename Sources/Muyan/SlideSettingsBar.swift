import AppKit
import QuartzCore

/// Native inline editor toolbar (flat row, no floating glass capsule).
/// Matches the surrounding macOS window chrome: same flat background,
/// hairline divider, compact 12pt single-line controls, system-like radii.
@MainActor
final class SlideSettingsBar: NSView {
    var onLayout: ((String) -> Void)?
    var onBackground: ((String) -> Void)?
    var onTransition: ((String) -> Void)?
    var onVisibility: ((String) -> Void)?
    var onNewPage: ((String) -> Void)?
    var onComposer: ((NSView) -> Void)?
    var onDeckSettings: ((NSView) -> Void)?
    var onPageAction: ((String) -> Void)?
    var onInsertAction: ((String) -> Void)?
    var onCommandPalette: (() -> Void)?

    private let stack = NSStackView()
    private let separator = DockSeparatorView()

    private let layoutControl = DockFieldControl(title: L10n.t("布局", "Layout"), icon: "rectangle.split.2x1")
    private let bgControl = DockFieldControl(title: L10n.t("背景", "Background"), useSwatch: true)
    private let transitionControl = DockFieldControl(title: L10n.t("转场", "Transition"), icon: "arrow.left.arrow.right")
    private let pageGroupButton = DockPillControl(title: L10n.t("本页", "Slide"), icon: "slider.horizontal.3", showChevron: true)
    private let newPage = DockPillControl(title: L10n.t("新页", "New slide"), icon: "plus", accent: true)
    private let composerButton = DockPillControl(title: L10n.t("排版", "Arrange"), icon: "square.grid.2x2")
    private let insertButton = DockPillControl(title: L10n.t("插入", "Insert"), showChevron: true)
    private let moreButton = DockIconControl(icon: "ellipsis")
    private let commandButton = DockPillControl(title: L10n.t("命令面板", "Command Palette"), icon: "command")
    private let settingsButton = DockPillControl(title: L10n.t("文档设置", "Deck"), icon: "gearshape")

    private var layoutValue = "default"
    private var backgroundValue = "clear"
    private var transitionValue = ""
    private var visibilityValue = "normal"
    private var paginateValue = ""
    private var listValue = "normal"
    private var autoAnimateValue = "false"
    private var canMoveUp = true
    private var canMoveDown = true
    private var slideCount = 1
    private var activePopover: NSPopover?
    private var popoverController: NSViewController?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.masksToBounds = false

        separator.translatesAutoresizingMaskIntoConstraints = false
        addSubview(separator)

        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 1
        stack.translatesAutoresizingMaskIntoConstraints = false

        pageGroupButton.isHidden = true
        let leftGroup = NSStackView(views: [layoutControl, bgControl, transitionControl, pageGroupButton])
        leftGroup.orientation = .horizontal
        leftGroup.alignment = .centerY
        leftGroup.spacing = 2
        let actionGroup = NSStackView(views: [newPage, composerButton, insertButton])
        actionGroup.orientation = .horizontal
        actionGroup.alignment = .centerY
        actionGroup.spacing = 2
        commandButton.isHidden = true
        settingsButton.isHidden = true
        let toolGroup = NSStackView(views: [commandButton, settingsButton, moreButton])
        toolGroup.orientation = .horizontal
        toolGroup.alignment = .centerY
        toolGroup.spacing = 2
        let hair1 = DockHairView()
        let hair2 = DockHairView()
        stack.spacing = 6
        stack.addArrangedSubview(leftGroup)
        stack.addArrangedSubview(hair1)
        stack.addArrangedSubview(actionGroup)
        stack.addArrangedSubview(hair2)
        stack.addArrangedSubview(toolGroup)
        stack.distribution = .fill
        addSubview(stack)

        // Pack all controls as one contiguous cluster at the leading edge.
        // Spreading them across the width (or equal-spacing them) leaves big
        // empty holes in wide edit windows and makes the toolbar feel broken.
        NSLayoutConstraint.activate([
            separator.leadingAnchor.constraint(equalTo: leadingAnchor),
            separator.trailingAnchor.constraint(equalTo: trailingAnchor),
            separator.bottomAnchor.constraint(equalTo: bottomAnchor),
            separator.heightAnchor.constraint(equalToConstant: 1),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])

        pageGroupButton.onTap = { [weak self] in self?.showPageSettingsMenu() }
        layoutControl.onTap = { [weak self] in self?.showLayoutOptions() }
        bgControl.onTap = { [weak self] in self?.showBackgroundOptions() }
        transitionControl.onTap = { [weak self] in self?.showTransitionOptions() }
        newPage.onTap = { [weak self] in self?.showNewPagePicker() }
        composerButton.onTap = { [weak self] in
            guard let self else { return }
            self.closeActivePopover()
            self.onComposer?(self.composerButton)
        }
        insertButton.onTap = { [weak self] in self?.showInsertMenu() }
        moreButton.onTap = { [weak self] in self?.showMoreMenu() }
        commandButton.onTap = { [weak self] in self?.onCommandPalette?() }
        settingsButton.onTap = { [weak self] in
            guard let self else { return }
            self.onDeckSettings?(self.settingsButton)
        }
        toolTip = L10n.t("本页设置", "Slide settings")
        commandButton.toolTip = L10n.t("命令面板（⌘K）", "Command Palette (⌘K)")
        settingsButton.toolTip = L10n.t("文档设置", "Deck settings")
        update(layout: layoutValue, background: backgroundValue, transition: transitionValue, visibility: visibilityValue,
               paginate: "", listMode: "normal", autoAnimate: "false", canMoveUp: true, canMoveDown: true, slideCount: 1)
        updateChrome()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - appearance

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateChrome()
    }

    private func updateChrome() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (dark ? NSColor(calibratedWhite: 0.142, alpha: 1)
                                       : NSColor(calibratedWhite: 0.95, alpha: 1)).cgColor
        separator.needsDisplay = true
        for c in [layoutControl, bgControl, transitionControl, newPage, composerButton, insertButton, commandButton, settingsButton, moreButton] {
            c.needsDisplay = true
            c.updateBackingColor()
        }
    }

    override func layout() {
        super.layout()
        updateResponsiveLayout()
    }

    private func updateResponsiveLayout() {
        let w = bounds.width
        guard w > 1 else { return }
        let compact = w < 620
        // In compact mode the three slide-settings fields fold into one
        // "本页 ▾" menu so the rest of the controls stay readable instead of
        // squeezing or disappearing.
        if pageGroupButton.isHidden != !compact { pageGroupButton.isHidden = !compact }
        for c in [layoutControl, bgControl, transitionControl] {
            if c.isHidden != compact { c.isHidden = compact }
        }
        layoutControl.setCompact(compact)
        bgControl.setCompact(compact)
        transitionControl.setCompact(compact)
        // Secondary utility buttons collapse to icon-only before disappearing
        // so small split-view toolbars still expose Command Palette and Deck settings.
        let showUtilities: Bool
        let iconOnlyUtilities: Bool
        if compact {
            showUtilities = w >= 360
            iconOnlyUtilities = w < 480
        } else {
            showUtilities = w >= 660
            iconOnlyUtilities = w < 800
        }
        commandButton.setIconOnly(iconOnlyUtilities)
        settingsButton.setIconOnly(iconOnlyUtilities)
        if commandButton.isHidden == showUtilities { commandButton.isHidden = !showUtilities }
        if settingsButton.isHidden == showUtilities { settingsButton.isHidden = !showUtilities }
        if insertButton.isHidden { insertButton.isHidden = false }
        let targetSpacing: CGFloat = compact ? 4 : 6
        if stack.spacing != targetSpacing { stack.spacing = targetSpacing }
    }

    // MARK: - popovers

    private func closeActivePopover() {
        activePopover?.performClose(nil)
        activePopover = nil
        popoverController = nil
    }

    private func presentPopover(anchor: NSView, title: String, options: [DockPopoverRow.Option], current: String,
                                onSelect: @escaping (String) -> Void) {
        closeActivePopover()
        let controller = DockPopoverController(title: title, options: options, current: current) { [weak self] value in
            self?.closeActivePopover()
            onSelect(value)
        }
        popoverController = controller
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = controller
        activePopover = pop
        pop.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxY)
    }

    private func layoutOptions() -> [DockPopoverRow.Option] {
        DirectiveRegistry.layoutValues.map { v in
            let title = v == "default" ? L10n.t("默认布局", "Default") : DirectiveRegistry.localizedValueTitle(v, key: "layout")
            return .init(value: v, title: title, swatch: nil)
        }
    }

    private func backgroundOptions() -> [DockPopoverRow.Option] {
        var options: [DockPopoverRow.Option] = [
            .init(value: "clear", title: L10n.t("跟随主题", "Theme"), swatch: nil),
        ]
        let colors: [(String, String, String)] = [
            ("深蓝", "Navy", "#0f172a"), ("暖白", "Warm White", "#f8fafc"),
            ("浅灰", "Light Gray", "#f3f4f6"), ("纯黑", "Black", "#111111"),
            ("暗红", "Dark Red", "#7f1d1d"), ("墨绿", "Dark Green", "#064e3b"),
            ("紫色", "Purple", "#4c1d95"),
        ]
        for (zh, en, hex) in colors {
            options.append(.init(value: hex, title: L10n.t(zh, en), swatch: .solid(hex)))
        }
        options.append(.init(value: "gradient", title: L10n.t("渐变", "Gradient"),
                             swatch: .gradient(NSColor(calibratedRed: 0.0588, green: 0.0902, blue: 0.1647, alpha: 1),
                                               NSColor(calibratedRed: 0.1176, green: 0.2275, blue: 0.5412, alpha: 1))))
        options.append(.init(value: "pick-image", title: L10n.t("图片…", "Image…"), swatch: nil))
        return options
    }

    private func transitionOptions() -> [DockPopoverRow.Option] {
        var options: [DockPopoverRow.Option] = [
            .init(value: "", title: L10n.t("跟随文档", "Follow deck"), swatch: nil),
        ]
        for v in DirectiveRegistry.transitionValues {
            options.append(.init(value: v, title: DirectiveRegistry.localizedValueTitle(v, key: "transition"), swatch: nil))
        }
        return options
    }

    private func showLayoutOptions() {
        closeActivePopover()
        let controller = LayoutPickerController(common: SlideLayoutRecipes.common,
                                                more: SlideLayoutRecipes.more,
                                                current: layoutValue == "default" ? "default" : layoutValue) { [weak self] id in
            self?.closeActivePopover()
            self?.onLayout?(id == "default" ? "" : id)
        }
        popoverController = controller
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = controller
        activePopover = pop
        let anchor: NSView = layoutControl.isHidden ? pageGroupButton : layoutControl
        pop.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxY)
    }

    private func showBackgroundOptions() {
        presentPopover(anchor: bgControl, title: L10n.t("背景", "Background"), options: backgroundOptions(), current: backgroundValue) { [weak self] value in
            self?.onBackground?(value)
        }
    }

    private func showTransitionOptions() {
        presentPopover(anchor: transitionControl, title: L10n.t("转场", "Transition"), options: transitionOptions(), current: transitionValue) { [weak self] value in
            self?.onTransition?(value)
        }
    }

    private func showNewPagePicker() {
        closeActivePopover()
        let controller = LayoutPickerController(common: SlideLayoutRecipes.common,
                                                more: SlideLayoutRecipes.more,
                                                current: "",
                                                heading: L10n.t("新建页面", "New slide"),
                                                subheading: L10n.t("选择页型；将生成可编辑的页面骨架，并在下方插入新页。",
                                                                   "Pick a page type; an editable slide will be inserted below.")) { [weak self] id in
            self?.closeActivePopover()
            self?.onNewPage?(id)
        }
        popoverController = controller
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = controller
        activePopover = pop
        pop.show(relativeTo: newPage.bounds, of: newPage, preferredEdge: .maxY)
    }

    // MARK: - compact slide-settings menu

    private func showPageSettingsMenu() {
        let menu = NSMenu(title: L10n.t("本页设置", "Slide Settings"))
        func addSub(_ title: String, _ options: [DockPopoverRow.Option], current: String, key: String) {
            let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let sub = NSMenu(title: title)
            for opt in options {
                let it = NSMenuItem(title: opt.title, action: #selector(pageSettingPick(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(key)|\(opt.value)"
                it.state = (opt.value == current) ? .on : .off
                sub.addItem(it)
            }
            root.submenu = sub
            menu.addItem(root)
        }
        let layoutTitle = layoutValue == "default"
            ? L10n.t("默认布局", "Default")
            : DirectiveRegistry.localizedValueTitle(layoutValue, key: "layout")
        let layoutItem = NSMenuItem(title: L10n.t("布局：", "Layout: ") + layoutTitle + "…",
                                    action: #selector(pageLayoutPick), keyEquivalent: "")
        layoutItem.target = self
        menu.addItem(layoutItem)
        addSub(L10n.t("背景：", "Background: ") + backgroundTitle(backgroundValue),
               backgroundOptions(), current: backgroundValue, key: "background")
        let trTitle = transitionValue.isEmpty
            ? L10n.t("跟随文档", "Follow deck")
            : DirectiveRegistry.localizedValueTitle(transitionValue, key: "transition")
        addSub(L10n.t("转场：", "Transition: ") + trTitle,
               transitionOptions(), current: transitionValue, key: "transition")
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: pageGroupButton)
    }

    @objc private func pageLayoutPick() {
        // NSMenu is still tracking while the item action fires; open the
        // popover on the next runloop turn so it anchors to the compact button.
        DispatchQueue.main.async { [weak self] in self?.showLayoutOptions() }
    }

    @objc private func pageSettingPick(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String, let sep = id.firstIndex(of: "|") else { return }
        let key = String(id[..<sep])
        let value = String(id[id.index(after: sep)...])
        switch key {
        case "layout": onLayout?(value == "default" ? "" : value)
        case "background": onBackground?(value)
        case "transition": onTransition?(value)
        default: break
        }
    }

    // MARK: - native menus for overflow

    private func showInsertMenu() {
        let menu = NSMenu(title: L10n.t("插入", "Insert"))
        let items: [(String, String)] = [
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
        for (id, title) in items {
            let it = NSMenuItem(title: title, action: #selector(insertMenuItem(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = id
            menu.addItem(it)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: insertButton)
    }

    private func showMoreMenu() {
        closeActivePopover()
        let controller = MoreActionsPopoverController(sections: moreSections()) { [weak self] id, anchor in
            self?.handleMoreAction(id, anchor: anchor)
        }
        popoverController = controller
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = controller
        activePopover = pop
        pop.show(relativeTo: moreButton.bounds, of: moreButton, preferredEdge: .maxY)
    }

    private func moreSections() -> [MoreActionSection] {
        var sections: [MoreActionSection] = []
        sections.append(MoreActionSection(title: L10n.t("页面操作", "Slide actions"), items: [
            MoreActionItem(id: "duplicate", title: L10n.t("复制", "Duplicate")),
            MoreActionItem(id: "up", title: L10n.t("上移", "Move Up"), enabled: canMoveUp),
            MoreActionItem(id: "down", title: L10n.t("下移", "Move Down"), enabled: canMoveDown),
            MoreActionItem(id: "delete", title: L10n.t("删除…", "Delete…"), danger: true, enabled: slideCount > 1),
        ]))
        sections.append(MoreActionSection(title: L10n.t("本页属性", "Slide properties"), items: [
            MoreActionItem(id: "visibility", title: L10n.t("可见性", "Visibility"),
                           value: visibilityTitle(visibilityValue), opensChoices: true),
            MoreActionItem(id: "paginate", title: L10n.t("本页页码", "Slide number"),
                           value: paginateTitle(paginateValue), opensChoices: true),
            MoreActionItem(id: "list", title: L10n.t("列表显示", "List mode"),
                           value: listTitle(listValue), opensChoices: true),
            MoreActionItem(id: "autoAnimate", title: L10n.t("自动动画", "Auto-Animate"),
                           value: autoAnimateTitle(autoAnimateValue), opensChoices: true),
            MoreActionItem(id: "notes", title: L10n.t("演讲者备注…", "Speaker notes…")),
        ]))
        var tools: [MoreActionItem] = []
        if settingsButton.isHidden {
            tools.append(MoreActionItem(id: "deckSettings", title: L10n.t("文档设置…", "Deck Settings…")))
        }
        if commandButton.isHidden {
            tools.append(MoreActionItem(id: "commands", title: L10n.t("命令面板…", "Command Palette…")))
        }
        if !tools.isEmpty {
            sections.append(MoreActionSection(title: L10n.t("文档与工具", "Deck & tools"), items: tools))
        }
        return sections
    }

    private func handleMoreAction(_ id: String, anchor: NSView) {
        switch id {
        case "duplicate", "up", "down", "delete", "notes":
            closeActivePopover()
            onPageAction?(id)
        case "deckSettings":
            closeActivePopover()
            onDeckSettings?(moreButton)
        case "commands":
            closeActivePopover()
            onCommandPalette?()
        case "visibility":
            showChoices(id: id, anchor: anchor, title: L10n.t("可见性", "Visibility"), current: visibilityValue, choices: [
                ("normal", L10n.t("正常显示", "Normal")),
                ("hidden", L10n.t("隐藏本页", "Hidden")),
                ("uncounted", L10n.t("不计入总页数", "Uncounted")),
            ])
        case "paginate":
            showChoices(id: id, anchor: anchor, title: L10n.t("本页页码", "Slide number"), current: paginateValue, choices: [
                ("", L10n.t("跟随文档", "Follow deck")),
                ("true", L10n.t("显示页码", "Show")),
                ("false", L10n.t("隐藏页码", "Hide")),
                ("skip", L10n.t("跳过计数", "Skip counting")),
            ])
        case "list":
            showChoices(id: id, anchor: anchor, title: L10n.t("列表显示", "List mode"), current: listValue, choices: [
                ("normal", L10n.t("全部显示", "All at once")),
                ("steps", L10n.t("逐条出现", "Step by step")),
            ])
        case "autoAnimate":
            showChoices(id: id, anchor: anchor, title: L10n.t("自动动画", "Auto-Animate"), current: autoAnimateValue, choices: [
                ("true", L10n.t("开启", "On")),
                ("false", L10n.t("关闭", "Off")),
            ])
        default:
            break
        }
    }

    private func showChoices(id: String, anchor: NSView, title: String, current: String,
                             choices: [(String, String)]) {
        let menu = NSMenu(title: title)
        for (value, label) in choices {
            let it = NSMenuItem(title: label, action: #selector(moreChoice(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "\(id)|\(value)"
            it.state = (value == current) ? .on : .off
            menu.addItem(it)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -2), in: anchor)
    }

    @objc private func moreChoice(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let sep = raw.firstIndex(of: "|") else { return }
        let id = String(raw[..<sep])
        let value = String(raw[raw.index(after: sep)...])
        closeActivePopover()
        switch id {
        case "visibility":
            onVisibility?(value)
        case "paginate", "list", "autoAnimate":
            onPageAction?("\(id):\(value)")
        default:
            break
        }
    }

    @objc private func moreDeckSettings() { onDeckSettings?(moreButton) }
    @objc private func moreCommands() { onCommandPalette?() }


    @objc private func insertMenuItem(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        onInsertAction?(id)
    }
    // MARK: - state

    private func backgroundTitle(_ value: String) -> String {
        if value == "clear" || value.isEmpty { return L10n.t("跟随主题", "Theme") }
        if value == "gradient" { return L10n.t("渐变", "Gradient") }
        if value == "pick-image" { return L10n.t("图片", "Image") }
        let known: [(String, String, String)] = [
            ("深蓝", "Navy", "#0f172a"), ("暖白", "Warm White", "#f8fafc"),
            ("浅灰", "Light Gray", "#f3f4f6"), ("纯黑", "Black", "#111111"),
            ("暗红", "Dark Red", "#7f1d1d"), ("墨绿", "Dark Green", "#064e3b"),
            ("紫色", "Purple", "#4c1d95"),
        ]
        if let m = known.first(where: { $0.2 == value.lowercased() }) { return L10n.t(m.0, m.1) }
        return value.uppercased()
    }

    private func visibilityTitle(_ value: String) -> String {
        switch value {
        case "hidden": return L10n.t("隐藏本页", "Hidden")
        case "uncounted": return L10n.t("不计入总页数", "Uncounted")
        default: return L10n.t("正常显示", "Normal")
        }
    }

    private func paginateTitle(_ value: String) -> String {
        switch value {
        case "true": return L10n.t("显示", "Show")
        case "false": return L10n.t("隐藏", "Hide")
        case "skip": return L10n.t("跳过计数", "Skip counting")
        default: return L10n.t("跟随文档", "Follow deck")
        }
    }
    private func listTitle(_ value: String) -> String {
        value == "steps" ? L10n.t("逐条出现", "Step by step") : L10n.t("全部显示", "All at once")
    }
    private func autoAnimateTitle(_ value: String) -> String {
        value == "true" ? L10n.t("开启", "On") : L10n.t("关闭", "Off")
    }

    func update(layout: String, background: String, transition: String, visibility: String,
                paginate: String, listMode: String, autoAnimate: String,
                canMoveUp: Bool, canMoveDown: Bool, slideCount: Int) {
        layoutValue = layout.isEmpty ? "default" : layout
        backgroundValue = background
        transitionValue = transition
        visibilityValue = visibility.isEmpty ? "normal" : visibility
        paginateValue = paginate
        listValue = listMode == "steps" ? "steps" : "normal"
        autoAnimateValue = autoAnimate == "true" ? "true" : "false"
        self.canMoveUp = canMoveUp
        self.canMoveDown = canMoveDown
        self.slideCount = slideCount
        let layoutTitle: String
        if layoutValue == "default" { layoutTitle = L10n.t("默认布局", "Default") }
        else { layoutTitle = DirectiveRegistry.localizedValueTitle(layoutValue, key: "layout") }
        layoutControl.setValue(layoutTitle)
        layoutControl.toolTip = L10n.t("布局：", "Layout: ") + layoutTitle
        let bgTitle = backgroundTitle(backgroundValue)
        bgControl.setValue(bgTitle)
        bgControl.setSwatch(backgroundValue)
        bgControl.toolTip = L10n.t("背景：", "Background: ") + bgTitle
        let transitionTitle = transitionValue.isEmpty
            ? L10n.t("跟随文档", "Deck")
            : DirectiveRegistry.localizedValueTitle(transitionValue, key: "transition")
        transitionControl.setValue(transitionTitle)
        transitionControl.toolTip = L10n.t("转场：", "Transition: ") + transitionTitle
        pageGroupButton.toolTip = L10n.t("本页设置：布局 / 背景 / 转场", "Slide settings: layout, background, transition")
        let special = visibilityValue != "normal" || !paginateValue.isEmpty || listValue == "steps" || autoAnimateValue == "true"
        moreButton.setBadge(special)
        moreButton.toolTip = special
            ? L10n.t("更多：本页有特殊设置（可见性/页码/列表/动画）", "More: this slide has custom settings")
            : L10n.t("更多：本页操作 / 演讲者备注", "More: page actions / speaker notes")
    }

    func setVisible(_ visible: Bool) {
        isHidden = !visible
    }

    func debugSummary() -> String {
        let layoutTitle: String
        if layoutValue == "default" { layoutTitle = L10n.t("默认布局", "Default") }
        else { layoutTitle = DirectiveRegistry.localizedValueTitle(layoutValue, key: "layout") }
        let tr = transitionValue.isEmpty
            ? L10n.t("跟随文档", "Deck")
            : DirectiveRegistry.localizedValueTitle(transitionValue, key: "transition")
        return [layoutTitle, backgroundTitle(backgroundValue), tr, visibilityTitle(visibilityValue)].joined(separator: " | ")
    }

    var deckSettingsAnchorView: NSView { settingsButton.isHidden ? moreButton : settingsButton }
    var composerAnchorView: NSView { composerButton }

}

// MARK: - separator

private final class DockSeparatorView: NSView {
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.09) : NSColor.black.withAlphaComponent(0.10)).cgColor
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
}

private final class DockHairView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 1).isActive = true
        heightAnchor.constraint(equalToConstant: 18).isActive = true
        setContentHuggingPriority(.required, for: .horizontal)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.12) : NSColor.black.withAlphaComponent(0.12)).cgColor
    }
}

// MARK: - base control

@MainActor
private class DockBaseControl: NSView {
    var onTap: (() -> Void)?
    var isHovered = false { didSet { updateBackingColor() } }
    var isPressed = false { didSet { updateBackingColor() } }
    var tracking: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6
        heightAnchor.constraint(equalToConstant: 28).isActive = true
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }
    override func mouseEntered(with event: NSEvent) { isHovered = true }
    override func mouseExited(with event: NSEvent) { isHovered = false }
    override func mouseDown(with event: NSEvent) {
        isPressed = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in self?.isPressed = false }
        onTap?()
    }
    override var acceptsFirstResponder: Bool { true }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 || event.keyCode == 49 { onTap?() } else { super.keyDown(with: event) }
    }
    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .pointingHand)
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateBackingColor()
    }
    func updateBackingColor() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if isPressed {
            layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.15) : NSColor.black.withAlphaComponent(0.12)).cgColor
        } else if isHovered {
            layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.075) : NSColor.black.withAlphaComponent(0.055)).cgColor
        } else {
            layer?.backgroundColor = NSColor.clear.cgColor
        }
    }
}

@MainActor
private final class DockFieldControl: DockBaseControl {
    private let iconView = NSImageView()
    private let swatch = DockSwatchView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let valueLabel = NSTextField(labelWithString: "")
    private let chevron = NSTextField(labelWithString: "▾")
    private let useSwatch: Bool

    init(title: String, icon: String? = nil, useSwatch: Bool = false) {
        self.useSwatch = useSwatch
        super.init(frame: .zero)
        titleLabel.stringValue = title
        titleLabel.font = .systemFont(ofSize: 11, weight: .regular)
        titleLabel.textColor = .secondaryLabelColor
        valueLabel.font = .systemFont(ofSize: 12, weight: .medium)
        valueLabel.textColor = .labelColor
        valueLabel.lineBreakMode = .byTruncatingTail
        chevron.font = .systemFont(ofSize: 8, weight: .medium)
        chevron.textColor = .tertiaryLabelColor

        if let icon {
            iconView.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
            iconView.imageScaling = .scaleProportionallyDown
            iconView.contentTintColor = .secondaryLabelColor
            iconView.translatesAutoresizingMaskIntoConstraints = false
            iconView.widthAnchor.constraint(equalToConstant: 14).isActive = true
            iconView.heightAnchor.constraint(equalToConstant: 14).isActive = true
        } else {
            iconView.isHidden = true
        }
        swatch.isHidden = !useSwatch
        swatch.translatesAutoresizingMaskIntoConstraints = false
        swatch.widthAnchor.constraint(equalToConstant: 13).isActive = true
        swatch.heightAnchor.constraint(equalToConstant: 13).isActive = true

        let leading: NSView = useSwatch ? swatch : iconView
        let row = NSStackView(views: [leading, titleLabel, valueLabel, chevron])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 4
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 7),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 28),
        ])
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func setValue(_ text: String) { valueLabel.stringValue = text }
    func setSwatch(_ background: String) { swatch.update(background: background) }
    func setCompact(_ compact: Bool) {
        if titleLabel.isHidden != compact { titleLabel.isHidden = compact }
    }
}

@MainActor
private final class DockPillControl: DockBaseControl {
    private let label = NSTextField(labelWithString: "")
    private let iconView = NSImageView()
    private let chevron = NSTextField(labelWithString: "▾")
    private let accent: Bool

    init(title: String, icon: String? = nil, showChevron: Bool = false, accent: Bool = false) {
        self.accent = accent
        super.init(frame: .zero)
        layer?.cornerRadius = 7
        label.stringValue = title
        label.font = .systemFont(ofSize: 12, weight: accent ? .semibold : .medium)
        label.textColor = accent ? .white : .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false
        if let icon {
            iconView.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
            iconView.imageScaling = .scaleProportionallyDown
            iconView.contentTintColor = accent ? .white : .secondaryLabelColor
            iconView.translatesAutoresizingMaskIntoConstraints = false
            iconView.widthAnchor.constraint(equalToConstant: 12).isActive = true
            iconView.heightAnchor.constraint(equalToConstant: 12).isActive = true
        } else {
            iconView.isHidden = true
            iconView.widthAnchor.constraint(equalToConstant: 0).isActive = true
        }
        chevron.font = .systemFont(ofSize: 8, weight: .medium)
        chevron.textColor = accent ? .white.withAlphaComponent(0.85) : .tertiaryLabelColor
        chevron.isHidden = !showChevron
        let row = NSStackView(views: [iconView, label, chevron])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 4
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        let leading: CGFloat = accent ? 10 : 8
        let trailing: CGFloat = accent ? 11 : 8
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leading),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -trailing),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 28),
        ])
        if accent {
            layer?.backgroundColor = NSColor(calibratedRed: 0.247, green: 0.498, blue: 0.91, alpha: 1).cgColor
        }
        setAccessibilityLabel(title)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func setIconOnly(_ on: Bool) {
        if label.isHidden != on { label.isHidden = on }
    }

    override func updateBackingColor() {
        if accent {
            let base = NSColor(calibratedRed: 0.247, green: 0.498, blue: 0.91, alpha: 1)
            if isPressed {
                layer?.backgroundColor = base.blended(withFraction: 0.16, of: .black)?.cgColor
            } else if isHovered {
                layer?.backgroundColor = base.blended(withFraction: 0.10, of: .white)?.cgColor
            } else {
                layer?.backgroundColor = base.cgColor
            }
            return
        }
        super.updateBackingColor()
    }
}

@MainActor
private final class DockIconControl: DockBaseControl {
    private let iconView = NSImageView()

    init(icon: String) {
        super.init(frame: .zero)
        widthAnchor.constraint(equalToConstant: 28).isActive = true
        iconView.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.contentTintColor = .secondaryLabelColor
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 13),
            iconView.heightAnchor.constraint(equalToConstant: 13),
        ])
        toolTip = L10n.t("更多：本页操作", "More: page actions")
        badge.wantsLayer = true
        badge.layer?.cornerRadius = 3
        badge.layer?.backgroundColor = NSColor.systemOrange.cgColor
        badge.isHidden = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        addSubview(badge)
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 6),
            badge.heightAnchor.constraint(equalToConstant: 6),
            badge.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            badge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
        ])
        setAccessibilityLabel(L10n.t("更多", "More"))
    }
    private let badge = NSView()
    func setBadge(_ visible: Bool) { badge.isHidden = !visible }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
}

@MainActor
private final class DockSwatchView: NSView {
    private let gradient = CAGradientLayer()
    private var currentBackground = "clear"
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 6.5
        layer?.masksToBounds = true
        gradient.startPoint = CGPoint(x: 0, y: 1)
        gradient.endPoint = CGPoint(x: 1, y: 0)
        gradient.cornerRadius = 6.5
        layer?.addSublayer(gradient)
        update(background: "clear")
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); gradient.frame = bounds }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        update(background: currentBackground)
    }
    func update(background: String) {
        currentBackground = background
        if background.isEmpty || background == "clear" {
            gradient.isHidden = true
            layer?.backgroundColor = NSColor.clear.cgColor
            layer?.borderWidth = 1.5
            layer?.borderColor = NSColor.secondaryLabelColor.withAlphaComponent(0.7).cgColor
            return
        }
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.22).cgColor
        if background.hasPrefix("#"), let c = Self.color(background) {
            gradient.isHidden = true
            layer?.backgroundColor = c.cgColor
            return
        }
        gradient.isHidden = false
        layer?.backgroundColor = NSColor.clear.cgColor
        if background == "gradient" {
            gradient.colors = [NSColor(calibratedRed: 0.06, green: 0.09, blue: 0.16, alpha: 1).cgColor,
                               NSColor(calibratedRed: 0.12, green: 0.23, blue: 0.54, alpha: 1).cgColor]
        } else {
            gradient.colors = [NSColor(calibratedRed: 0.28, green: 0.34, blue: 0.47, alpha: 1).cgColor,
                               NSColor(calibratedRed: 0.16, green: 0.20, blue: 0.30, alpha: 1).cgColor]
        }
    }
    private static func color(_ hex: String) -> NSColor? {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = Int(h, radix: 16) else { return nil }
        return NSColor(calibratedRed: CGFloat((v >> 16) & 0xFF) / 255,
                       green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}

// MARK: - option popover

@MainActor
private final class DockPopoverController: NSViewController {
    init(title: String, options: [DockPopoverRow.Option], current: String, onPick: @escaping (String) -> Void) {
        super.init(nibName: nil, bundle: nil)
        let width: CGFloat = 222
        let rowH: CGFloat = 30
        let headerH: CGFloat = 30
        let visibleH = min(CGFloat(options.count) * rowH + 8, 292)
        let totalH = headerH + visibleH + 8
        let root = NSView(frame: NSRect(x: 0, y: 0, width: width, height: totalH))
        root.wantsLayer = true

        let header = NSTextField(labelWithString: title)
        header.font = .systemFont(ofSize: 11, weight: .semibold)
        header.textColor = .secondaryLabelColor
        header.frame = NSRect(x: 12, y: totalH - 25, width: width - 24, height: 16)
        root.addSubview(header)

        let scroll = NSScrollView(frame: NSRect(x: 4, y: 4, width: width - 8, height: visibleH))
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = options.count * 30 > Int(visibleH)
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        let list = DockFlippedView(frame: NSRect(x: 0, y: 0, width: width - 10, height: CGFloat(options.count) * rowH + 4))
        for (i, opt) in options.enumerated() {
            let row = DockPopoverRow(option: opt, selected: opt.value == current)
            row.frame = NSRect(x: 0, y: CGFloat(i) * rowH + 2, width: width - 12, height: rowH - 2)
            row.onTap = { onPick(opt.value) }
            list.addSubview(row)
        }
        scroll.documentView = list
        root.addSubview(scroll)
        self.view = root
        self.preferredContentSize = NSSize(width: width, height: totalH)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
}

private final class DockFlippedView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class DockPopoverRow: NSView {
    struct Option {
        enum Swatch { case solid(String), gradient(NSColor, NSColor) }
        let value: String
        let title: String
        let swatch: Swatch?
    }
    let option: Option
    let selected: Bool
    var onTap: (() -> Void)?
    private var hovered = false { didSet { updateBackground() } }
    private var tracking: NSTrackingArea?

    init(option: Option, selected: Bool) {
        self.option = option
        self.selected = selected
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6
        let label = NSTextField(labelWithString: option.title)
        label.font = .systemFont(ofSize: 12, weight: selected ? .semibold : .regular)
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        var leading: CGFloat = 8
        if let sw = option.swatch {
            let s = DockRowSwatchView()
            s.translatesAutoresizingMaskIntoConstraints = false
            switch sw {
            case .solid(let hex): s.setColor(hex)
            case .gradient(let a, let b): s.setGradient(a, b)
            }
            addSubview(s)
            NSLayoutConstraint.activate([
                s.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
                s.centerYAnchor.constraint(equalTo: centerYAnchor),
                s.widthAnchor.constraint(equalToConstant: 16),
                s.heightAnchor.constraint(equalToConstant: 16),
            ])
            leading = 30
        }
        let check = NSTextField(labelWithString: selected ? "✓" : "")
        check.font = .systemFont(ofSize: 11, weight: .semibold)
        check.textColor = .controlAccentColor
        check.translatesAutoresizingMaskIntoConstraints = false
        addSubview(check)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: leading),
            label.trailingAnchor.constraint(lessThanOrEqualTo: check.leadingAnchor, constant: -4),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            check.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            check.centerYAnchor.constraint(equalTo: centerYAnchor),
            widthAnchor.constraint(equalToConstant: 210),
            heightAnchor.constraint(equalToConstant: 28),
        ])
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t); tracking = t
    }
    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func mouseDown(with event: NSEvent) { onTap?() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
    override func viewDidChangeEffectiveAppearance() { super.viewDidChangeEffectiveAppearance(); updateBackground() }
    private func updateBackground() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if selected {
            layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(dark ? 0.20 : 0.13).cgColor
        } else if hovered {
            layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.08) : NSColor.black.withAlphaComponent(0.055)).cgColor
        } else {
            layer?.backgroundColor = NSColor.clear.cgColor
        }
    }
}

@MainActor
private final class DockRowSwatchView: NSView {
    private let gradient = CAGradientLayer()
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.25).cgColor
        gradient.cornerRadius = 8
        layer?.addSublayer(gradient)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); gradient.frame = bounds }
    func setColor(_ hex: String) {
        gradient.isHidden = true
        var h = hex; if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = Int(h, radix: 16) else { return }
        layer?.backgroundColor = NSColor(calibratedRed: CGFloat((v >> 16) & 0xFF) / 255,
                                         green: CGFloat((v >> 8) & 0xFF) / 255,
                                         blue: CGFloat(v & 0xFF) / 255, alpha: 1).cgColor
    }
    func setGradient(_ a: NSColor, _ b: NSColor) {
        gradient.isHidden = false
        gradient.colors = [a.cgColor, b.cgColor]
        gradient.startPoint = CGPoint(x: 0, y: 1)
        gradient.endPoint = CGPoint(x: 1, y: 0)
    }
}
