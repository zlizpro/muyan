import AppKit
import Foundation

/// Flat presentation toolbar that lives in the window's top chrome.
/// Only low-frequency / session-level controls live here: page jump,
/// overview, curtain (freeze/black/white/break), audience window & move.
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

    private let pageButton = NSButton(title: "第 1 / 1 页 ▾", target: nil, action: nil)
    private let overviewButton = NSButton(title: L10n.t("总览", "Overview"), target: nil, action: nil)
    private let curtainButton = NSButton(title: L10n.t("幕布", "Curtain") + " ▾", target: nil, action: nil)
    private let audienceButton = NSButton(title: L10n.t("观众窗", "Audience"), target: nil, action: nil)
    private let moveButton = NSButton(title: L10n.t("移动", "Move"), target: nil, action: nil)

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
        left.spacing = 2
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let right = NSStackView()
        right.orientation = .horizontal
        right.alignment = .centerY
        right.spacing = 2

        styleFlat(pageButton, symbol: nil, action: #selector(pageTapped), tip: L10n.t("跳转页码 / 书签", "Jump to page / bookmark"), mono: true)
        styleFlat(overviewButton, symbol: "rectangle.grid.2x2", action: #selector(overviewTapped), tip: L10n.t("幻灯片总览（O）", "Slide overview (O)"), mono: false)
        styleFlat(curtainButton, symbol: "rectangle.on.rectangle", action: #selector(curtainTapped), tip: L10n.t("观众画面控制：冻结 / 黑屏 / 白屏 / 休息", "Audience screen: freeze / black / white / break"), mono: false)
        styleFlat(audienceButton, symbol: "rectangle.on.rectangle", action: #selector(audienceTapped), tip: L10n.t("开启 / 关闭观众窗（误关闭后可恢复）", "Show / hide the audience window"), mono: false)
        styleFlat(moveButton, symbol: "arrow.up.and.down.square", action: #selector(moveTapped), tip: L10n.t("把观众窗移到某块显示器或某个桌面", "Move the audience window to a display or desktop"), mono: false)
        audienceButton.image = NSImage(systemSymbolName: "rectangle.on.rectangle", accessibilityDescription: nil)

        left.addArrangedSubview(pageButton)
        right.addArrangedSubview(overviewButton)
        let sep1 = makeSeparator()
        right.addArrangedSubview(sep1)
        right.addArrangedSubview(curtainButton)
        right.addArrangedSubview(audienceButton)
        right.addArrangedSubview(moveButton)

        let stack = NSStackView(views: [left, spacer, right])
        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        heightAnchor.constraint(equalToConstant: 56).isActive = true
        refreshColors()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func makeSeparator() -> NSView {
        let v = NSView()
        v.wantsLayer = true
        v.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.7).cgColor
        v.translatesAutoresizingMaskIntoConstraints = false
        v.widthAnchor.constraint(equalToConstant: 1).isActive = true
        v.heightAnchor.constraint(equalToConstant: 20).isActive = true
        return v
    }

    private func styleFlat(_ b: NSButton, symbol: String?, action: Selector, tip: String, mono: Bool) {
        b.isBordered = false
        b.target = self
        b.action = action
        b.toolTip = tip
        b.font = mono ? .monospacedDigitSystemFont(ofSize: 12, weight: .medium) : .systemFont(ofSize: 12, weight: .semibold)
        b.contentTintColor = mono ? .secondaryLabelColor : .secondaryLabelColor
        if let symbol { b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil); b.imagePosition = .imageLeading }
        b.wantsLayer = true
        b.layer?.cornerRadius = 8
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 32).isActive = true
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

    func setMoveAvailable(_ available: Bool) {
        moveButton.isHidden = !available
    }

    func refreshLocalization() {
        pageButton.title = L10n.t("第 \(min(pageIndex + 1, total)) / \(total) 页", "Slide \(min(pageIndex + 1, total)) / \(total)") + " ▾"
        overviewButton.title = L10n.t("总览", "Overview")
        curtainButton.title = L10n.t("幕布", "Curtain") + " ▾"
        audienceButton.title = L10n.t("观众窗", "Audience")
        moveButton.title = L10n.t("移动", "Move")
    }

    private func refreshCurtainStyle() {
        let active = freezeActive || blackoutActive || whiteoutActive || breakRemaining != nil
        curtainButton.contentTintColor = active ? .controlAccentColor : .secondaryLabelColor
        curtainButton.layer?.backgroundColor = active ? NSColor.controlAccentColor.withAlphaComponent(0.14).cgColor : NSColor.clear.cgColor
        if let rem = breakRemaining, rem > 0 {
            curtainButton.title = L10n.t("幕布", "Curtain") + " · " + String(format: "%02d:%02d", rem / 60, rem % 60) + " ▾"
        } else {
            curtainButton.title = L10n.t("幕布", "Curtain") + " ▾"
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
    @objc private func audienceTapped() { onToggleAudience?() }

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

    @objc private func moveTapped(_ sender: NSButton) {
        let menu = NSMenu(title: L10n.t("移动观众窗到", "Move Audience Window to"))
        let displays = displayLister?() ?? []
        if !displays.isEmpty {
            let header = NSMenuItem(title: L10n.t("显示器", "Displays"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for d in displays {
                var title = d.label
                if d.isCurrent { title += L10n.t("（观众窗在此）", " (audience)") }
                else if d.isEditorScreen { title += L10n.t("（主窗口）", " (presenter)") }
                let item = NSMenuItem(title: title, action: #selector(displayChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: d.id)
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }
        let spaces = spaceLister?() ?? []
        var addedSpace = false
        for d in displays {
            let mine = spaces.filter { $0.displayID == d.id }
            if mine.isEmpty { continue }
            let header = NSMenuItem(title: L10n.t("桌面 · \(d.label)", "Desktops · \(d.label)"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for space in mine {
                let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                let item = NSMenuItem(title: space.label + suffix, action: #selector(spaceChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: space.id)
                menu.addItem(item)
            }
            addedSpace = true
        }
        if !addedSpace {
            let spaceHeader = NSMenuItem(title: L10n.t("桌面", "Desktops"), action: nil, keyEquivalent: "")
            spaceHeader.isEnabled = false
            if !spaces.isEmpty { menu.addItem(spaceHeader) }
            for space in spaces {
                let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                let item = NSMenuItem(title: space.label + suffix, action: #selector(spaceChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: space.id)
                menu.addItem(item)
            }
        }
        if menu.items.isEmpty {
            let empty = NSMenuItem(title: L10n.t("（没有可用桌面）", "(No desktops)"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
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
        "page=[\(pageButton.title)] overview=[\(overviewButton.title)] curtain=[\(curtainButton.title)] audience=[\(audienceButton.title)] moveHidden=\(moveButton.isHidden) curtainActive=\(freezeActive || blackoutActive || whiteoutActive || breakRemaining != nil)"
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
