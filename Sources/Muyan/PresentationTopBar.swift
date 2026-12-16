import AppKit
import Foundation

/// Flat presentation toolbar that lives in the window's top chrome.
/// Only low-frequency / session-level controls live here: page jump,
/// overview, curtain (freeze/black/white/break), audience window & move.

/// Large toolbar-style button used in the presentation top bar and HUD.
/// 44pt tall by default, padded, with a visible soft fill + border.
@MainActor
final class FlatBigButton: NSButton {
    enum Kind { case normal, primary, destructive }
    var baseTitle: String = ""
    var hPad: CGFloat = 14
    var fixedH: CGFloat = 44
    var fontSize: CGFloat = 13.5
    var kind: Kind = .normal
    var isSelectedStyle: Bool = false
    private var iconName: String?

    override var intrinsicContentSize: NSSize {
        let sz = super.intrinsicContentSize
        return NSSize(width: sz.width + hPad * 2, height: fixedH)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyStyle()
    }

    func configure(title: String, symbol: String?, action: Selector, target: AnyObject, kind: Kind = .normal,
                   fontSize: CGFloat = 13.5, hPad: CGFloat = 14, height: CGFloat = 44) {
        self.baseTitle = title
        self.kind = kind
        self.fontSize = fontSize
        self.hPad = hPad
        self.fixedH = height
        self.iconName = symbol
        self.target = target
        self.action = action
        isBordered = false
        wantsLayer = true
        layer?.cornerRadius = 11
        layer?.borderWidth = 1
        if let symbol {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
            imagePosition = .imageLeading
            imageScaling = .scaleProportionallyDown
        }
        applyStyle()
        invalidateIntrinsicContentSize()
    }

    func setFlatTitle(_ text: String) {
        baseTitle = text
        applyStyle()
        invalidateIntrinsicContentSize()
    }

    func setSelected(_ on: Bool) {
        isSelectedStyle = on
        applyStyle()
    }

    func setSymbol(_ symbol: String?) {
        iconName = symbol
        if let symbol {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: baseTitle)
            imagePosition = .imageLeading
        } else {
            image = nil
        }
        applyStyle()
    }

    func applyStyle() {
        let font = NSFont.systemFont(ofSize: fontSize, weight: kind == .primary ? .semibold : .medium)
        var textColor: NSColor = .labelColor
        var borderColor: NSColor = NSColor.separatorColor.withAlphaComponent(0.75)
        var bgColor: NSColor = NSColor.controlBackgroundColor
        switch kind {
        case .primary:
            textColor = .white
            borderColor = NSColor.controlAccentColor
            bgColor = .controlAccentColor
        case .destructive:
            textColor = .systemRed
            borderColor = NSColor.separatorColor.withAlphaComponent(0.75)
            bgColor = NSColor.controlBackgroundColor
        case .normal:
            if isSelectedStyle {
                textColor = .controlAccentColor
                borderColor = NSColor.controlAccentColor.withAlphaComponent(0.55)
                bgColor = NSColor.controlAccentColor.withAlphaComponent(0.10)
            }
        }
        if isSelectedStyle && kind != .normal {
            borderColor = NSColor.controlAccentColor.withAlphaComponent(0.55)
        }
        title = ""
        attributedTitle = NSAttributedString(string: baseTitle, attributes: [.font: font, .foregroundColor: textColor])
        contentTintColor = kind == .primary ? .white : (kind == .destructive ? .systemRed : (isSelectedStyle ? .controlAccentColor : .labelColor))
        layer?.cornerRadius = 9
        layer?.borderWidth = 1
        layer?.borderColor = borderColor.cgColor
        layer?.backgroundColor = bgColor.cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = kind == .primary ? 0.18 : 0.08
        layer?.shadowRadius = 1.5
        layer?.shadowOffset = CGSize(width: 0, height: -1)
        if let symbol = iconName {
            image = NSImage(systemSymbolName: symbol, accessibilityDescription: baseTitle)
            imagePosition = .imageLeading
            imageScaling = .scaleProportionallyDown
        }
    }
}

@MainActor
final class PresentationTopBar: NSView {
    var pageJumpProvider: (() -> [(title: String, index: Int)])?
    var onJumpToPage: ((Int) -> Void)?
    var onOpenThumbnails: (() -> Void)?
    var onOpenPDFSearch: (() -> Void)?
    var onToggleOverview: (() -> Void)?
    var onToggleFreeze: (() -> Void)?
    var onBlackout: (() -> Void)?
    var onWhiteout: (() -> Void)?
    var onStartBreak: ((Int) -> Void)?
    var onEndBreak: (() -> Void)?
    var onToggleAudience: (() -> Void)?
    var spaceLister: (() -> [DesktopSpaces.Space])?
    var displayLister: (() -> [DesktopSpaces.Display])?
    var onMoveAudienceToSpace: ((UInt64) -> Void)?
    var onMoveAudienceToDisplay: ((UInt32) -> Void)?

    private let pageButton = FlatBigButton()
    private let overviewButton = FlatBigButton()
    private let curtainButton = FlatBigButton()
    private let audienceButton = FlatBigButton()
    private var audienceVisible = false
    private var moveAvailable = false

    private var pageIndex = 0
    private var total = 1
    private var freezeActive = false
    private var blackoutActive = false
    private var whiteoutActive = false
    private var breakRemaining: Int?

    init() {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        let left = NSStackView()
        left.orientation = .horizontal
        left.alignment = .centerY
        left.spacing = 8
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let right = NSStackView()
        right.orientation = .horizontal
        right.alignment = .centerY
        right.spacing = 10

        styleFlat(pageButton, title: "第 1 / 1 页 ▾", symbol: "list.bullet", action: #selector(pageTapped), tip: L10n.t("跳转页码 / 书签", "Jump to page / bookmark"))
        styleFlat(overviewButton, title: L10n.t("总览", "Overview"), symbol: "rectangle.grid.2x2", action: #selector(overviewTapped), tip: L10n.t("幻灯片总览（O）", "Slide overview (O)"))
        styleFlat(curtainButton, title: L10n.t("幕布", "Curtain") + " ▾", symbol: "rectangle.on.rectangle", action: #selector(curtainTapped), tip: L10n.t("观众画面控制：冻结 / 黑屏 / 白屏 / 休息", "Audience screen: freeze / black / white / break"))
        styleFlat(audienceButton, title: L10n.t("观众窗", "Audience") + " ▾", symbol: "rectangle.on.rectangle", action: #selector(audienceWindowTapped(_:)), tip: L10n.t("观众窗：显示 / 隐藏、移动到桌面", "Audience window: show / hide, move to desktop"))

        left.addArrangedSubview(pageButton)
        right.addArrangedSubview(overviewButton)
        let sep1 = makeSeparator()
        right.addArrangedSubview(sep1)
        right.addArrangedSubview(curtainButton)
        right.addArrangedSubview(audienceButton)

        let stack = NSStackView(views: [left, spacer, right])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        heightAnchor.constraint(equalToConstant: 64).isActive = true
        refreshColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func makeSeparator() -> NSView {
        let v = NSView()
        v.wantsLayer = true
        v.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.7).cgColor
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 1).isActive = true
        v.heightAnchor.constraint(equalToConstant: 24).isActive = true
        return v
    }

    private func styleFlat(_ b: FlatBigButton, title: String, symbol: String?, action: Selector, tip: String) {
        b.configure(title: title, symbol: symbol, action: action, target: self, fontSize: 13.5, hPad: 16, height: 44)
        b.toolTip = tip
        b.translatesAutoresizingMaskIntoConstraints = false
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    func refreshColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        }
        refreshCurtainStyle()
    }

    func update(page: Int, total: Int) {
        pageIndex = max(0, page - 1)
        self.total = max(1, total)
        refreshLocalization()
    }

    func setStates(freeze: Bool, blackout: Bool, whiteout: Bool, breakRemaining: Int?) {
        freezeActive = freeze
        blackoutActive = blackout
        whiteoutActive = whiteout
        self.breakRemaining = breakRemaining
        refreshCurtainStyle()
    }

    func setAudienceWindow(visible: Bool, movable: Bool) {
        audienceVisible = visible
        moveAvailable = movable
        audienceButton.toolTip = visible
            ? L10n.t("观众窗：隐藏、移动到桌面", "Audience window: hide, move to desktop")
            : L10n.t("观众窗：显示、移动到桌面", "Audience window: show, move to desktop")
    }

    func setMoveAvailable(_ available: Bool) {
        setAudienceWindow(visible: audienceVisible, movable: available)
    }

    func refreshLocalization() {
        pageButton.setFlatTitle(L10n.t("第 \(min(pageIndex + 1, total)) / \(total) 页", "Slide \(min(pageIndex + 1, total)) / \(total)") + " ▾")
        overviewButton.setFlatTitle(L10n.t("总览", "Overview"))
        curtainButton.setFlatTitle(L10n.t("幕布", "Curtain") + " ▾")
        audienceButton.setFlatTitle(L10n.t("观众窗", "Audience") + " ▾")
    }

    private func refreshCurtainStyle() {
        let active = freezeActive || blackoutActive || whiteoutActive || breakRemaining != nil
        curtainButton.setSelected(active)
        if let rem = breakRemaining, rem > 0 {
            curtainButton.setFlatTitle(L10n.t("幕布", "Curtain") + " · " + String(format: "%02d:%02d", rem / 60, rem % 60) + " ▾")
        } else {
            curtainButton.setFlatTitle(L10n.t("幕布", "Curtain") + " ▾")
        }
    }

    // MARK: - actions

    @objc private func pageTapped(_ sender: NSButton) {
        let items = pageJumpProvider?() ?? []
        let menu = NSMenu(title: L10n.t("跳转", "Jump"))
        if onOpenPDFSearch != nil {
            let searchItem = NSMenuItem(title: L10n.t("搜索 PDF…", "Search PDF…"), action: #selector(openPDFSearchChosen), keyEquivalent: "")
            searchItem.target = self
            menu.addItem(searchItem)
        }
        if onOpenThumbnails != nil {
            let thumbItem = NSMenuItem(title: L10n.t("页面缩略图…", "Page Thumbnails…"), action: #selector(openThumbnailsChosen), keyEquivalent: "")
            thumbItem.target = self
            menu.addItem(thumbItem)
        }
        if onOpenPDFSearch != nil || onOpenThumbnails != nil { menu.addItem(.separator()) }
        if items.isEmpty {
            let item = NSMenuItem(title: L10n.t("第 \(min(pageIndex + 1, total)) / \(total) 页", "Slide \(min(pageIndex + 1, total)) / \(total)"), action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        for item in items {
            if item.index < 0 {
                menu.addItem(.separator())
                continue
            }
            let mi = NSMenuItem(title: item.title, action: #selector(pageJumpChosen(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = NSNumber(value: item.index)
            menu.addItem(mi)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func pageJumpChosen(_ item: NSMenuItem) {
        if let n = item.representedObject as? NSNumber { onJumpToPage?(n.intValue) }
    }

    @objc private func openThumbnailsChosen() { onOpenThumbnails?() }
    @objc private func openPDFSearchChosen() { onOpenPDFSearch?() }

    @objc private func overviewTapped() { onToggleOverview?() }

    @objc private func audienceWindowTapped(_ sender: NSButton) {
        let visible = AppModel.shared.audienceWindow?.window?.isVisible ?? audienceVisible
        let movable = AppModel.shared.audienceWindow?.isWindowedDisplay ?? moveAvailable
        let menu = NSMenu(title: L10n.t("观众窗", "Audience Window"))
        let toggle = NSMenuItem(title: visible ? L10n.t("隐藏观众窗", "Hide Audience Window") : L10n.t("显示观众窗", "Show Audience Window"),
                                action: #selector(toggleAudienceChosen), keyEquivalent: "")
        toggle.target = self
        menu.addItem(toggle)
        menu.addItem(.separator())

        let moveRoot = NSMenuItem(title: L10n.t("移动到 ▸", "Move to ▸"), action: nil, keyEquivalent: "")
        let moveMenu = NSMenu(title: L10n.t("移动到", "Move to"))
        let displays = displayLister?() ?? []
        if movable {
            if !displays.isEmpty {
                let header = NSMenuItem(title: L10n.t("显示器", "Displays"), action: nil, keyEquivalent: "")
                header.isEnabled = false
                moveMenu.addItem(header)
                for d in displays {
                    var title = d.label
                    if d.isCurrent { title += L10n.t("（观众窗在此）", " (audience)") }
                    else if d.isEditorScreen { title += L10n.t("（主窗口）", " (presenter)") }
                    let item = NSMenuItem(title: title, action: #selector(displayChosen(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = NSNumber(value: d.id)
                    moveMenu.addItem(item)
                }
                moveMenu.addItem(.separator())
            }
            let spaces = spaceLister?() ?? []
            var addedSpace = false
            for d in displays {
                let mine = spaces.filter { $0.displayID == d.id }
                if mine.isEmpty { continue }
                let header = NSMenuItem(title: L10n.t("桌面 · \(d.label)", "Desktops · \(d.label)"), action: nil, keyEquivalent: "")
                header.isEnabled = false
                moveMenu.addItem(header)
                for space in mine {
                    let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                    let item = NSMenuItem(title: space.label + suffix, action: #selector(spaceChosen(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = NSNumber(value: space.id)
                    moveMenu.addItem(item)
                }
                addedSpace = true
            }
            if !addedSpace {
                let spaceHeader = NSMenuItem(title: L10n.t("桌面", "Desktops"), action: nil, keyEquivalent: "")
                spaceHeader.isEnabled = false
                if !spaces.isEmpty { moveMenu.addItem(spaceHeader) }
                for space in spaces {
                    let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                    let item = NSMenuItem(title: space.label + suffix, action: #selector(spaceChosen(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = NSNumber(value: space.id)
                    moveMenu.addItem(item)
                }
            }
            if moveMenu.items.isEmpty {
                let empty = NSMenuItem(title: L10n.t("（没有可用桌面）", "(No desktops)"), action: nil, keyEquivalent: "")
                empty.isEnabled = false
                moveMenu.addItem(empty)
            }
        } else {
            let hint = NSMenuItem(title: L10n.t("观众窗未以可移动窗口打开", "Audience window is not a movable window"), action: nil, keyEquivalent: "")
            hint.isEnabled = false
            moveMenu.addItem(hint)
        }
        moveRoot.submenu = moveMenu
        menu.addItem(moveRoot)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 6), in: sender)
    }

    @objc private func toggleAudienceChosen() {
        onToggleAudience?()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.audienceVisible = AppModel.shared.audienceWindow?.window?.isVisible ?? !self.audienceVisible
        }
    }

    @objc private func curtainTapped(_ sender: NSButton) {
        let menu = NSMenu(title: L10n.t("观众画面", "Audience Screen"))
        if let rem = breakRemaining {
            let secs = max(0, rem)
            let endItem = NSMenuItem(title: L10n.t("结束休息 (\(String(format: "%02d:%02d", secs / 60, secs % 60)))", "End break (\(String(format: "%02d:%02d", secs / 60, secs % 60)))"),
                                     action: #selector(endBreakChosen), keyEquivalent: "")
            endItem.target = self
            menu.addItem(endItem)
            menu.addItem(.separator())
        }
        let freezeItem = NSMenuItem(title: L10n.t("冻结画面", "Freeze screen"), action: #selector(freezeChosen), keyEquivalent: "")
        freezeItem.target = self
        freezeItem.state = freezeActive ? .on : .off
        menu.addItem(freezeItem)

        let blackItem = NSMenuItem(title: L10n.t("黑屏", "Black out"), action: #selector(blackoutChosen), keyEquivalent: "")
        blackItem.target = self
        blackItem.state = blackoutActive ? .on : .off
        menu.addItem(blackItem)

        let whiteItem = NSMenuItem(title: L10n.t("白屏", "White out"), action: #selector(whiteoutChosen), keyEquivalent: "")
        whiteItem.target = self
        whiteItem.state = whiteoutActive ? .on : .off
        menu.addItem(whiteItem)

        menu.addItem(.separator())
        let header = NSMenuItem(title: L10n.t("休息倒计时", "Break countdown"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        let brkTitle = breakRemaining != nil ? L10n.t("重新开始休息", "Restart break") : L10n.t("休息", "Break")
        let brkMenu = NSMenu(title: brkTitle)
        for m in [5, 10, 15, 30] {
            let it = NSMenuItem(title: L10n.t("\(m) 分钟", "\(m) minutes"), action: #selector(breakMinutesChosen(_:)), keyEquivalent: "")
            it.target = self
            it.tag = m
            brkMenu.addItem(it)
        }
        let custom = NSMenuItem(title: L10n.t("自定义分钟数…", "Custom minutes…"), action: #selector(customBreakChosen), keyEquivalent: "")
        custom.target = self
        brkMenu.addItem(custom)
        let brkItem = NSMenuItem(title: brkTitle, action: nil, keyEquivalent: "")
        brkItem.submenu = brkMenu
        menu.addItem(brkItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func freezeChosen() { onToggleFreeze?() }
    @objc private func blackoutChosen() { onBlackout?() }
    @objc private func whiteoutChosen() { onWhiteout?() }
    @objc private func endBreakChosen() { onEndBreak?() }
    @objc private func breakMinutesChosen(_ item: NSMenuItem) { onStartBreak?(item.tag) }

    @objc private func customBreakChosen() {
        let a = NSAlert()
        a.messageText = L10n.t("休息倒计时（分钟）", "Break countdown (minutes)")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 160, height: 24))
        field.stringValue = "10"
        a.accessoryView = field
        a.addButton(withTitle: L10n.t("开始", "Start"))
        a.addButton(withTitle: L10n.t("取消", "Cancel"))
        if a.runModal() == .alertFirstButtonReturn {
            let m = min(180, max(1, Int(field.stringValue.trimmingCharacters(in: .whitespaces)) ?? 10))
            onStartBreak?(m)
        }
    }

    @objc private func spaceChosen(_ item: NSMenuItem) {
        guard let n = item.representedObject as? NSNumber else { return }
        onMoveAudienceToSpace?(n.uint64Value)
    }

    @objc private func displayChosen(_ item: NSMenuItem) {
        guard let n = item.representedObject as? NSNumber else { return }
        onMoveAudienceToDisplay?(n.uint32Value)
    }

    // MARK: - probe helpers

    func debugInfo() -> String {
        "page=[\(pageButton.baseTitle)] overview=[\(overviewButton.baseTitle)] curtain=[\(curtainButton.baseTitle)] audience=[\(audienceButton.baseTitle)] audienceVisible=\(audienceVisible) moveAvailable=\(moveAvailable) curtainActive=\(freezeActive || blackoutActive || whiteoutActive || breakRemaining != nil)"
    }

    func debugCurtainTitles() -> String {
        let menu = NSMenu()
        // Synthesize the same top-level layout used by curtainTapped.
        if let rem = breakRemaining {
            menu.addItem(NSMenuItem(title: L10n.t("结束休息 (\(String(format: "%02d:%02d", rem / 60, rem % 60)))", "End break"), action: nil, keyEquivalent: ""))
        }
        menu.addItem(NSMenuItem(title: L10n.t("冻结画面", "Freeze screen"), action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: L10n.t("黑屏", "Black out"), action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: L10n.t("白屏", "White out"), action: nil, keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: L10n.t("休息", "Break"), action: nil, keyEquivalent: ""))
        return menu.items.map { $0.title }.joined(separator: " | ")
    }
}
