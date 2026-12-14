import AppKit
import Foundation

/// The editor window's toolbar: primary actions + the two live dropdowns
/// (theme / transition) that apply to the open document immediately.
/// The ⌘⇧T sheet stays as the "with preview" route; the toolbar is the
/// one-click route.
extension EditorWindowController: NSToolbarDelegate {

    static let toolbarThemePopup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 168, height: 24), pullsDown: false)
    static let toolbarTransitionPopup = NSPopUpButton(frame: NSRect(x: 0, y: 0, width: 108, height: 24), pullsDown: false)

    func makeToolbar() -> NSToolbar {
        let tb = NSToolbar(identifier: "MuyanEditorToolbar")
        tb.delegate = self
        tb.displayMode = .iconAndLabel
        tb.allowsUserCustomization = false
        tb.displayMode = .iconAndLabel

        let theme = Self.toolbarThemePopup
        theme.removeAllItems()
        for t in DeckTemplates.themes() { theme.addItem(withTitle: DeckTemplates.label(for: t)) }
        theme.target = self
        theme.action = #selector(toolbarThemeChanged)

        let tr = Self.toolbarTransitionPopup
        tr.removeAllItems()
        for t in DeckTemplates.transitions { tr.addItem(withTitle: t.title) }
        tr.target = self
        tr.action = #selector(toolbarTransitionChanged)
        return tb
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.muyanNew, .muyanOpen, .space, .muyanTheme, .muyanTransition, .flexibleSpace, .muyanPresent]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar) + [.space, .flexibleSpace]
    }

    func toolbar(_ toolbar: NSToolbar,
                 itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        switch itemIdentifier {
        case .muyanNew:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("新建", "New")
            item.toolTip = L10n.t("新建幻灯片（⌘N）", "New presentation (⌘N)")
            item.image = NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: L10n.t("新建", "New"))
            item.action = #selector(toolbarNewDeck)
            item.target = self
            return item

        case .muyanOpen:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("打开", "Open")
            item.toolTip = L10n.t("打开目录或 .md（⌘O）", "Open folder or .md (⌘O)")
            item.image = NSImage(systemSymbolName: "folder", accessibilityDescription: L10n.t("打开", "Open"))
            item.action = #selector(toolbarOpen)
            item.target = self
            return item

        case .muyanTheme:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("主题", "Theme")
            item.toolTip = L10n.t("切换主题（即时生效；⌘⇧T 预览版）", "Switch theme (instant; ⌘⇧T to preview)")
            item.view = Self.toolbarThemePopup
            return item

        case .muyanTransition:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("动画", "Transition")
            item.toolTip = L10n.t("切换换页动画", "Change slide transition")
            item.view = Self.toolbarTransitionPopup
            return item

        case .muyanPresent:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("开始演讲", "Present")
            item.toolTip = L10n.t("开始 / 结束演讲（⌘⏎ 开始，Esc 结束）", "Start / end the talk (⌘⏎ start, Esc end)")
            item.image = NSImage(systemSymbolName: "play.rectangle.fill", accessibilityDescription: L10n.t("开始演讲", "Present"))
            item.action = #selector(toolbarPresent)
            item.target = self
            presentToolbarItem = item
            updatePresentItem(presenting: AppModel.shared.isPresenting)
            return item

        case .muyanAudience:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("观众窗", "Audience Window")
            item.toolTip = L10n.t("全屏放映（⌘F）", "Fullscreen (⌘F)")
            item.image = NSImage(systemSymbolName: "play.rectangle", accessibilityDescription: L10n.t("观众窗", "Audience Window"))
            item.action = #selector(toolbarAudience)
            item.target = self
            return item

        case .muyanPresenter:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = L10n.t("演讲者", "Presenter")
            item.toolTip = L10n.t("演讲者窗（⌘P）", "Presenter view (⌘P)")
            item.image = NSImage(systemSymbolName: "person.wave.2", accessibilityDescription: L10n.t("演讲者窗", "Presenter Window"))
            item.action = #selector(toolbarPresenter)
            item.target = self
            return item

        default:
            return nil
        }
    }

    // MARK: - actions

    @objc func toolbarNewDeck() { AppModel.shared.presentNewDeck() }
    @objc func toolbarOpen() { AppModel.shared.openFolder() }
    @objc func toolbarPresent() {
        // Three states: not presenting -> start; presenting without the
        // presenter view -> resume it; presenting with the view -> end.
        if AppModel.shared.isPresenting {
            if AppModel.shared.editorWindow?.isPresentationViewActive == false {
                AppModel.shared.startPresentation()
            } else {
                AppModel.shared.endPresentation()
            }
        } else {
            AppModel.shared.startPresentation()
        }
    }

    func updatePresentItem(presenting: Bool) {
        if presenting && (AppModel.shared.editorWindow?.isPresentationViewActive ?? false) {
            presentButton?.title = L10n.t("■ 结束演讲", "■ End Talk")
        } else if presenting {
            presentButton?.title = L10n.t("▶ 继续演讲", "▶ Resume")
        } else {
            presentButton?.title = L10n.t("▶ 开始演讲", "▶ Present")
        }
        guard let item = presentToolbarItem else { return }
        let viewActive = AppModel.shared.editorWindow?.isPresentationViewActive ?? false
        if presenting && viewActive {
            item.label = L10n.t("结束演讲", "End Talk")
            item.image = NSImage(systemSymbolName: "stop.circle.fill", accessibilityDescription: item.label)
            item.toolTip = L10n.t("结束演讲并回到编辑器（Esc）", "End the talk and return to the editor (Esc)")
        } else if presenting {
            item.label = L10n.t("继续演讲", "Resume")
            item.image = NSImage(systemSymbolName: "play.circle.fill", accessibilityDescription: item.label)
            item.toolTip = L10n.t("恢复讲者视图继续放映（⌘⏎）", "Reopen the presenter view and continue (⌘⏎)")
        } else {
            item.label = L10n.t("开始演讲", "Present")
            item.image = NSImage(systemSymbolName: "play.rectangle.fill", accessibilityDescription: item.label)
            item.toolTip = L10n.t("一键开始演讲：观众窗全屏 + 演讲者窗（⌘⏎）", "Start presenting: fullscreen audience + presenter window (⌘⏎)")
        }
    }
    @objc func toolbarAudience() { AppModel.shared.ensureAudienceWindow().showWindow(nil) }
    @objc func toolbarPresenter() { AppModel.shared.ensurePresenterWindow().showWindow(nil) }

    @objc func toolbarThemeChanged() {
        guard !isSyncingToolbar else { return }
        let i = Self.toolbarThemePopup.indexOfSelectedItem
        let list = DeckTemplates.themes()
        guard list.indices.contains(i) else { return }
        applyTheme(theme: list[i].id, transition: currentTransitionID())
    }

    @objc func toolbarTransitionChanged() {
        guard !isSyncingToolbar else { return }
        let i = Self.toolbarTransitionPopup.indexOfSelectedItem
        guard DeckTemplates.transitions.indices.contains(i) else { return }
        applyTheme(theme: currentThemeID(), transition: DeckTemplates.transitions[i].id)
    }

    // MARK: - state helpers

    /// Reflect the open document's config in the dropdowns (no actions fired).
    func syncToolbarToDocument() {
        isSyncingToolbar = true
        defer { isSyncingToolbar = false }
        let list = DeckTemplates.themes()
        // Users may drop new theme CSS in while the app runs — refresh the
        // popup contents when the discovered set changes.
        if Self.toolbarThemePopup.numberOfItems != list.count {
            Self.toolbarThemePopup.removeAllItems()
            for t in list { Self.toolbarThemePopup.addItem(withTitle: DeckTemplates.label(for: t)) }
        }
        let theme = currentThemeID()
        let tr = currentTransitionID()
        if let i = list.firstIndex(where: { $0.id == theme }) {
            Self.toolbarThemePopup.selectItem(at: i)
            headerThemePopup.selectItem(at: i)
        }
        if let i = DeckTemplates.transitions.firstIndex(where: { $0.id == tr }) {
            Self.toolbarTransitionPopup.selectItem(at: i)
            headerTransitionPopup.selectItem(at: i)
        }
    }

    func currentThemeID() -> String {
        let deck = MarkdownPipeline.render(text: textView.string)
        return (deck.config["theme"]?.value as? String) ?? "black"
    }

    func currentTransitionID() -> String {
        let deck = MarkdownPipeline.render(text: textView.string)
        return (deck.config["transition"]?.value as? String) ?? "slide"
    }
}

extension NSToolbarItem.Identifier {
    static let muyanNew = NSToolbarItem.Identifier("muyan.new")
    static let muyanOpen = NSToolbarItem.Identifier("muyan.open")
    static let muyanTheme = NSToolbarItem.Identifier("muyan.theme")
    static let muyanTransition = NSToolbarItem.Identifier("muyan.transition")
    static let muyanPresent = NSToolbarItem.Identifier("muyan.present")
    static let muyanAudience = NSToolbarItem.Identifier("muyan.audience")
    static let muyanPresenter = NSToolbarItem.Identifier("muyan.presenter")
}
