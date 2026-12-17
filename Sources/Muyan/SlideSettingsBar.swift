import AppKit
import QuartzCore

/// Floating glass dock fixed above the Markdown editor pane (not a full-width
/// strip). High-frequency controls stay visible; lower-frequency actions live
/// in the ⋯ menu. The surface follows the effective appearance (light/dark).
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

    private let capsule = NSView()
    private let glass = NSVisualEffectView()
    private let tint = DockTintView()
    private let stack = NSStackView()

    private let layoutControl = DockFieldControl(title: L10n.t("布局", "Layout"), icon: "rectangle.split.2x1")
    private let bgControl = DockFieldControl(title: L10n.t("背景", "Background"), useSwatch: true)
    private let transitionControl = DockFieldControl(title: L10n.t("换页", "Transition"), icon: "arrow.left.arrow.right")
    private let newPage = DockPillControl(title: L10n.t("新页", "New slide"), icon: "plus", accent: true)
    private let insertButton = DockPillControl(title: L10n.t("插入", "Insert"), icon: "plus", showChevron: true)
    private let moreButton = DockIconControl(icon: "ellipsis")
    private let commandButton = DockPillControl(title: L10n.t("命令", "Commands"), icon: "command")
    private let settingsButton = DockPillControl(title: L10n.t("文档设置", "Deck"), icon: "gearshape")

    private var layoutValue = "default"
    private var backgroundValue = "clear"
    private var transitionValue = ""
    private var visibilityValue = "normal"
    private var activePopover: NSPopover?
    private var popoverController: DockPopoverController?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.masksToBounds = false
        heightAnchor.constraint(equalToConstant: 42).isActive = true

        capsule.translatesAutoresizingMaskIntoConstraints = false
        capsule.wantsLayer = true
        capsule.layer?.cornerRadius = 21
        capsule.layer?.masksToBounds = true
        capsule.layer?.borderWidth = 1
        addSubview(capsule)

        glass.translatesAutoresizingMaskIntoConstraints = false
        glass.material = .popover
        glass.blendingMode = .withinWindow
        glass.state = .active
        glass.wantsLayer = true
        capsule.addSubview(glass)

        tint.translatesAutoresizingMaskIntoConstraints = false
        capsule.addSubview(tint)

        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 1
        stack.translatesAutoresizingMaskIntoConstraints = false

        let leftGroup = NSStackView(views: [layoutControl, bgControl, transitionControl])
        leftGroup.orientation = .horizontal
        leftGroup.alignment = .centerY
        leftGroup.spacing = 4
        commandButton.isHidden = true
        settingsButton.isHidden = true
        let rightGroup = NSStackView(views: [newPage, insertButton, commandButton, settingsButton, moreButton])
        rightGroup.orientation = .horizontal
        rightGroup.alignment = .centerY
        rightGroup.spacing = 2
        let spacer = NSView()
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        spacer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        stack.addArrangedSubview(leftGroup)
        stack.addArrangedSubview(spacer)
        stack.addArrangedSubview(rightGroup)
        stack.distribution = .fill
        capsule.addSubview(stack)

        NSLayoutConstraint.activate([
            capsule.topAnchor.constraint(equalTo: topAnchor),
            capsule.bottomAnchor.constraint(equalTo: bottomAnchor),
            capsule.leadingAnchor.constraint(equalTo: leadingAnchor),
            capsule.trailingAnchor.constraint(equalTo: trailingAnchor),
            glass.topAnchor.constraint(equalTo: capsule.topAnchor),
            glass.bottomAnchor.constraint(equalTo: capsule.bottomAnchor),
            glass.leadingAnchor.constraint(equalTo: capsule.leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: capsule.trailingAnchor),
            tint.topAnchor.constraint(equalTo: capsule.topAnchor),
            tint.bottomAnchor.constraint(equalTo: capsule.bottomAnchor),
            tint.leadingAnchor.constraint(equalTo: capsule.leadingAnchor),
            tint.trailingAnchor.constraint(equalTo: capsule.trailingAnchor),
            stack.leadingAnchor.constraint(equalTo: capsule.leadingAnchor, constant: 5),
            stack.trailingAnchor.constraint(equalTo: capsule.trailingAnchor, constant: -6),
            stack.centerYAnchor.constraint(equalTo: capsule.centerYAnchor),
        ])

        layoutControl.onTap = { [weak self] in self?.showLayoutOptions() }
        bgControl.onTap = { [weak self] in self?.showBackgroundOptions() }
        transitionControl.onTap = { [weak self] in self?.showTransitionOptions() }
        newPage.onTap = { [weak self] in self?.onNewPage?() }
        insertButton.onTap = { [weak self] in self?.showInsertMenu() }
        moreButton.onTap = { [weak self] in self?.showMoreMenu() }
        commandButton.onTap = { [weak self] in self?.onCommandPalette?() }
        settingsButton.onTap = { [weak self] in
            guard let self else { return }
            self.onDeckSettings?(self.settingsButton)
        }
        toolTip = L10n.t("本页设置", "Slide settings")

        update(layout: layoutValue, background: backgroundValue, transition: transitionValue, visibility: visibilityValue)
        updateChrome()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - appearance

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateChrome()
        tint.needsDisplay = true
        needsLayout = true
    }

    private func updateChrome() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        capsule.layer?.borderColor = (dark ? NSColor.white.withAlphaComponent(0.15)
                                           : NSColor.black.withAlphaComponent(0.10)).cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = dark ? 0.42 : 0.16
        layer?.shadowRadius = dark ? 18 : 12
        layer?.shadowOffset = NSSize(width: 0, height: -6)
        tint.needsDisplay = true
    }

    override func layout() {
        super.layout()
        updateResponsiveLayout()
    }

    private func updateResponsiveLayout() {
        let w = bounds.width
        guard w > 1 else { return }
        let showUtilities = w >= 560
        if commandButton.isHidden == showUtilities { commandButton.isHidden = !showUtilities }
        if settingsButton.isHidden == showUtilities { settingsButton.isHidden = !showUtilities }
        // Keep the essential three settings + new page + ⋯ on very narrow panes.
        let hideInsert = w < 415
        if insertButton.isHidden != hideInsert { insertButton.isHidden = hideInsert }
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

    private func showLayoutOptions() {
        let options: [DockPopoverRow.Option] = DirectiveRegistry.layoutValues.map { v in
            .init(value: v, title: DirectiveRegistry.localizedValueTitle(v, key: "layout"), swatch: nil)
        }
        presentPopover(anchor: layoutControl, title: L10n.t("布局", "Layout"), options: options, current: layoutValue) { [weak self] value in
            self?.onLayout?(value == "default" ? "" : value)
        }
    }

    private func showBackgroundOptions() {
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
        options.append(.init(value: "gradient", title: L10n.t("渐变", "Gradient"), swatch: .gradient(#colorLiteral(red: 0.0588, green: 0.0902, blue: 0.1647, alpha: 1), #colorLiteral(red: 0.1176, green: 0.2275, blue: 0.5412, alpha: 1))))
        options.append(.init(value: "pick-image", title: L10n.t("图片…", "Image…"), swatch: nil))
        presentPopover(anchor: bgControl, title: L10n.t("背景", "Background"), options: options, current: backgroundValue) { [weak self] value in
            self?.onBackground?(value)
        }
    }

    private func showTransitionOptions() {
        var options: [DockPopoverRow.Option] = [
            .init(value: "", title: L10n.t("跟随全局", "Follow deck"), swatch: nil),
        ]
        for v in DirectiveRegistry.transitionValues {
            options.append(.init(value: v, title: DirectiveRegistry.localizedValueTitle(v, key: "transition"), swatch: nil))
        }
        presentPopover(anchor: transitionControl, title: L10n.t("换页", "Transition"), options: options, current: transitionValue) { [weak self] value in
            self?.onTransition?(value)
        }
    }

    // MARK: - native menus for overflow

    private func showInsertMenu() {
        let menu = NSMenu(title: L10n.t("插入", "Insert"))
        let items: [(String, String)] = [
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
        for (id, title) in items {
            let it = NSMenuItem(title: title, action: #selector(insertMenuItem(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = id
            menu.addItem(it)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: insertButton)
    }

    private func showMoreMenu() {
        let menu = NSMenu(title: L10n.t("更多", "More"))
        func add(_ title: String, _ id: String) {
            let it = NSMenuItem(title: title, action: #selector(moreMenuItem(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = id
            menu.addItem(it)
        }
        add(L10n.t("复制本页", "Duplicate slide"), "duplicate")
        add(L10n.t("删除本页…", "Delete slide…"), "delete")
        add(L10n.t("上移本页", "Move slide up"), "up")
        add(L10n.t("下移本页", "Move slide down"), "down")
        menu.addItem(.separator())
        add(L10n.t("设为封面", "Set as cover"), "cover")
        add(L10n.t("设为章节", "Set as section"), "section")
        add(L10n.t("设为结束页", "Set as end slide"), "end")
        menu.addItem(.separator())

        func addSub(_ title: String, items: [(String, String)]) {
            let root = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let sub = NSMenu(title: title)
            for (id, label) in items {
                let it = NSMenuItem(title: label, action: #selector(moreMenuItem(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = id
                sub.addItem(it)
            }
            root.submenu = sub
            menu.addItem(root)
        }
        addSub(L10n.t("可见性 ▸", "Visibility ▸"), items: [
            ("visibility:normal", L10n.t("正常显示", "Normal")),
            ("visibility:hidden", L10n.t("隐藏本页", "Hidden")),
            ("visibility:uncounted", L10n.t("不计入总页数", "Uncounted")),
        ])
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
        add(L10n.t("编辑演讲者备注…", "Speaker notes…"), "notes")
        menu.addItem(.separator())
        let settings = NSMenuItem(title: L10n.t("文档设置…", "Deck Settings…"), action: #selector(moreDeckSettings), keyEquivalent: "")
        settings.target = self
        menu.addItem(settings)
        let commands = NSMenuItem(title: L10n.t("命令…", "Commands…"), action: #selector(moreCommands), keyEquivalent: "")
        commands.target = self
        menu.addItem(commands)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: moreButton)
    }

    @objc private func insertMenuItem(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        onInsertAction?(id)
    }
    @objc private func moreMenuItem(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        if id.hasPrefix("visibility:") {
            onVisibility?(String(id.dropFirst("visibility:".count)))
        } else {
            onPageAction?(id)
        }
    }
    @objc private func moreDeckSettings() { onDeckSettings?(moreButton) }
    @objc private func moreCommands() { onCommandPalette?() }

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

    /// Update displayed selections from the current slide meta/class values.
    func update(layout: String, background: String, transition: String, visibility: String) {
        layoutValue = layout.isEmpty ? "default" : layout
        backgroundValue = background
        transitionValue = transition
        visibilityValue = visibility.isEmpty ? "normal" : visibility
        let layoutTitle: String
        if layoutValue == "default" { layoutTitle = L10n.t("默认", "Default") }
        else { layoutTitle = DirectiveRegistry.localizedValueTitle(layoutValue, key: "layout") }
        layoutControl.setValue(layoutTitle)
        bgControl.setValue(backgroundTitle(backgroundValue))
        bgControl.setSwatch(backgroundValue)
        let transitionTitle = transitionValue.isEmpty
            ? L10n.t("跟随全局", "Deck")
            : DirectiveRegistry.localizedValueTitle(transitionValue, key: "transition")
        transitionControl.setValue(transitionTitle)
    }

    func setVisible(_ visible: Bool) {
        isHidden = !visible
    }

    func debugSummary() -> String {
        let layoutTitle: String
        if layoutValue == "default" { layoutTitle = L10n.t("默认", "Default") }
        else { layoutTitle = DirectiveRegistry.localizedValueTitle(layoutValue, key: "layout") }
        let tr = transitionValue.isEmpty
            ? L10n.t("跟随全局", "Deck")
            : DirectiveRegistry.localizedValueTitle(transitionValue, key: "transition")
        return [layoutTitle, backgroundTitle(backgroundValue), tr, visibilityTitle(visibilityValue)].joined(separator: " | ")
    }

    /// Anchor for the compact deck settings popover.
    var deckSettingsAnchorView: NSView { settingsButton.isHidden ? moreButton : settingsButton }
}

// MARK: - glass tint

private final class DockTintView: NSView {
    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let colors: [NSColor]
        if dark {
            colors = [
                NSColor(calibratedRed: 0.26, green: 0.27, blue: 0.31, alpha: 0.72),
                NSColor(calibratedRed: 0.14, green: 0.15, blue: 0.18, alpha: 0.82),
            ]
        } else {
            colors = [
                NSColor(calibratedWhite: 1.0, alpha: 0.94),
                NSColor(calibratedRed: 0.93, green: 0.94, blue: 0.96, alpha: 0.91),
            ]
        }
        NSGradient(colors: colors)?.draw(in: bounds, angle: -90)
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
        heightAnchor.constraint(equalToConstant: 20).isActive = true
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override var wantsUpdateLayer: Bool { true }
    override func updateLayer() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.15) : NSColor.black.withAlphaComponent(0.12)).cgColor
    }
}

// MARK: - base control

@MainActor
private class DockBaseControl: NSView {
    var onTap: (() -> Void)?
    var isHovered = false { didSet { updateBackingColor() } }
    var isPressed = false { didSet { updateBackingColor() } }
    private var tracking: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 11
        heightAnchor.constraint(equalToConstant: 34).isActive = true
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
            layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.14) : NSColor.black.withAlphaComponent(0.12)).cgColor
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
    init(title: String, icon: String? = nil, useSwatch: Bool = false) {
        super.init(frame: .zero)
        titleLabel.stringValue = title
        titleLabel.font = .systemFont(ofSize: 9.5, weight: .medium)
        titleLabel.textColor = .secondaryLabelColor
        valueLabel.font = .systemFont(ofSize: 11.5, weight: .medium)
        valueLabel.textColor = .labelColor
        valueLabel.lineBreakMode = .byTruncatingTail
        chevron.font = .systemFont(ofSize: 7.5, weight: .semibold)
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
        swatch.widthAnchor.constraint(equalToConstant: 15).isActive = true
        swatch.heightAnchor.constraint(equalToConstant: 15).isActive = true

        let valueRow = NSStackView(views: [valueLabel, chevron])
        valueRow.orientation = .horizontal
        valueRow.alignment = .centerY
        valueRow.spacing = 2
        let meta = NSStackView(views: [titleLabel, valueRow])
        meta.orientation = .vertical
        meta.alignment = .leading
        meta.spacing = 1
        meta.setCustomSpacing(1, after: titleLabel)

        let leading: NSView = useSwatch ? swatch : (iconView.isHidden ? NSView() : iconView)
        let row = NSStackView(views: [leading, meta])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -7),
            row.centerYAnchor.constraint(equalTo: centerYAnchor),
            heightAnchor.constraint(equalToConstant: 34),
        ])
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func setValue(_ text: String) { valueLabel.stringValue = text }
    func setSwatch(_ background: String) { swatch.update(background: background) }
}

@MainActor
private final class DockPillControl: DockBaseControl {
    private let label = NSTextField(labelWithString: "")
    private let iconView = NSImageView()
    private let chevron = NSTextField(labelWithString: "▾")
    private let accent: Bool
    private let gradient = CAGradientLayer()

    init(title: String, icon: String? = nil, showChevron: Bool = false, accent: Bool = false) {
        self.accent = accent
        super.init(frame: .zero)
        label.stringValue = title
        label.font = .systemFont(ofSize: 11.5, weight: accent ? .semibold : .medium)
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
        chevron.font = .systemFont(ofSize: 7.5, weight: .semibold)
        chevron.textColor = accent ? .white : .tertiaryLabelColor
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
            heightAnchor.constraint(equalToConstant: 34),
        ])
        if accent {
            gradient.colors = [
                NSColor(calibratedRed: 0.43, green: 0.66, blue: 1.0, alpha: 1).cgColor,
                NSColor(calibratedRed: 0.24, green: 0.49, blue: 0.91, alpha: 1).cgColor,
            ]
            gradient.startPoint = CGPoint(x: 0.5, y: 1)
            gradient.endPoint = CGPoint(x: 0.5, y: 0)
            gradient.cornerRadius = 11
            layer?.insertSublayer(gradient, at: 0)
            layer?.masksToBounds = true
            layer?.borderWidth = 1
            layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
            layer?.shadowColor = NSColor.black.cgColor
            layer?.shadowOpacity = 0.25
            layer?.shadowRadius = 8
            layer?.shadowOffset = NSSize(width: 0, height: -3)
        }
        setAccessibilityLabel(title)
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        if accent { gradient.frame = bounds }
    }
    override func updateBackingColor() {
        if accent { return }
        super.updateBackingColor()
    }
}

@MainActor
private final class DockIconControl: DockBaseControl {
    private let iconView = NSImageView()

    init(icon: String) {
        super.init(frame: .zero)
        widthAnchor.constraint(equalToConstant: 32).isActive = true
        iconView.image = NSImage(systemSymbolName: icon, accessibilityDescription: nil)
        iconView.imageScaling = .scaleProportionallyDown
        iconView.contentTintColor = .secondaryLabelColor
        iconView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(iconView)
        NSLayoutConstraint.activate([
            iconView.centerXAnchor.constraint(equalTo: centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 14),
            iconView.heightAnchor.constraint(equalToConstant: 14),
        ])
        toolTip = L10n.t("更多：本页操作 / 文档设置 / 命令", "More: page actions, deck settings, commands")
        setAccessibilityLabel(L10n.t("更多", "More"))
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
}

@MainActor
private final class DockSwatchView: NSView {
    private let gradient = CAGradientLayer()
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.cornerRadius = 7.5
        layer?.masksToBounds = true
        gradient.startPoint = CGPoint(x: 0, y: 1)
        gradient.endPoint = CGPoint(x: 1, y: 0)
        gradient.cornerRadius = 7.5
        layer?.addSublayer(gradient)
        layer?.borderWidth = 1
        update(background: "clear")
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override func layout() { super.layout(); gradient.frame = bounds }
    private var currentBackground = "clear"
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        update(background: currentBackground)
    }
    func update(background: String) {
        currentBackground = background
        if background.isEmpty || background == "clear" {
            gradient.isHidden = true
            layer?.backgroundColor = NSColor.clear.cgColor
            layer?.borderWidth = 2
            layer?.borderColor = NSColor.secondaryLabelColor.withAlphaComponent(0.65).cgColor
            return
        }
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.labelColor.withAlphaComponent(0.25).cgColor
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
        layer?.cornerRadius = 7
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
