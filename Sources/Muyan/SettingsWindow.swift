import AppKit
import Foundation
import UniformTypeIdentifiers

/// Settings window (⌘,): 通用 · 编辑器 · 主题.
/// Plain NSTabView so the tab titles are real labels (the NSTabViewController
/// toolbar style showed class names like "Muyan.GeneralSettingsTab").
@MainActor
final class SettingsWindowController: NSWindowController {
    private let tabView = NSTabView()
    private var themeTable: NSTableView!
    private var themePreviewSwatch: ThemeSwatchView?
    private var themePreviewLabel: NSTextField?
    private var libraryPathLabel: NSTextField?
    private var themes: [(id: String, title: String, builtin: Bool)] = []

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 560),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false)
        window.title = L10n.t("设置", "Settings")
        window.center()
        super.init(window: window)

        tabView.frame = NSRect(x: 0, y: 0, width: 700, height: 560)
        tabView.autoresizingMask = [.width, .height]

        let general = NSTabViewItem(identifier: "general")
        general.label = L10n.t("通用", "General")
        general.view = makeGeneralView()
        tabView.addTabViewItem(general)

        let libraryItem = NSTabViewItem(identifier: "library")
        libraryItem.label = L10n.t("演示库", "Library")
        libraryItem.view = makeLibraryView()
        tabView.addTabViewItem(libraryItem)

        let editor = NSTabViewItem(identifier: "editor")
        editor.label = L10n.t("编辑器", "Editor")
        editor.view = makeEditorView()
        tabView.addTabViewItem(editor)

        let themesItem = NSTabViewItem(identifier: "themes")
        themesItem.label = L10n.t("主题中心", "Theme Center")
        themesItem.view = makeThemesView()
        tabView.addTabViewItem(themesItem)

        let presentationItem = NSTabViewItem(identifier: "presentation")
        presentationItem.label = L10n.t("演示", "Presentation")
        presentationItem.view = makePresentationView()
        tabView.addTabViewItem(presentationItem)

        let dataItem = NSTabViewItem(identifier: "data")
        dataItem.label = L10n.t("数据", "Data")
        dataItem.view = makeDataView()
        tabView.addTabViewItem(dataItem)

        window.contentView = tabView
        reloadThemes()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - tabs

    private func makePresentationView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))
        let title = NSTextField(labelWithString: L10n.t("当前演示高级配置（写入 frontmatter）", "Current Deck Advanced Settings (frontmatter)"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 520, height: 20)
        v.addSubview(title)
        var y: CGFloat = 400
        func row(_ label: String, _ control: NSView, width: CGFloat = 280) {
            let l = NSTextField(labelWithString: label)
            l.alignment = .right
            l.frame = NSRect(x: 28, y: y + 3, width: 160, height: 18)
            control.frame = NSRect(x: 202, y: y, width: width, height: 26)
            v.addSubview(l)
            v.addSubview(control)
            y -= 38
        }
        let ed = AppModel.shared.editorWindow
        func popup(_ key: String, _ options: [(title: String, value: String)], _ fallback: String, width: CGFloat = 280) -> NSPopUpButton {
            let p = NSPopUpButton()
            for opt in options {
                p.addItem(withTitle: opt.title)
                p.lastItem?.representedObject = opt.value
            }
            let cur = ed?.deckConfigString(key, default: fallback) ?? fallback
            if let idx = p.itemArray.firstIndex(where: { ($0.representedObject as? String) == cur }) {
                p.selectItem(at: idx)
            }
            p.target = self
            p.action = #selector(deckPopupChanged(_:))
            p.identifier = NSUserInterfaceItemIdentifier(key)
            p.toolTip = L10n.t("对应 muyan: \(key) / 顶层 \(key)", "Equivalent to muyan: \(key) / top-level \(key)")
            return p
        }
        func opts(_ key: String) -> [(title: String, value: String)] {
            Self.presentationPopupOptions(for: key)
        }
        row(L10n.t("导航模式", "Navigation mode"), popup("navigationMode", opts("navigationMode"), "default"))
        row(L10n.t("换页速度", "Transition speed"), popup("transitionSpeed", opts("transitionSpeed"), "default"))
        row(L10n.t("页码显示位置", "Slide numbers"), popup("slideNumber", opts("slideNumber"), "false"))
        row(L10n.t("代码高亮主题", "Code highlight theme"), popup("codeTheme", opts("codeTheme"), "monokai"))
        let aspect = NSPopUpButton()
        let aspectOptions = opts("aspectRatio")
        for opt in aspectOptions {
            aspect.addItem(withTitle: opt.title)
            aspect.lastItem?.representedObject = opt.value
        }
        let curW = ed?.deckConfigString("width", default: "1280") ?? "1280"
        let curH = ed?.deckConfigString("height", default: "720") ?? "720"
        let curAspect: String
        if curW == "1024" && curH == "768" { curAspect = "4:3" }
        else if curW == "720" && curH == "1280" { curAspect = "9:16" }
        else { curAspect = "16:9" }
        if let idx = aspect.itemArray.firstIndex(where: { ($0.representedObject as? String) == curAspect }) {
            aspect.selectItem(at: idx)
        }
        aspect.target = self
        aspect.action = #selector(deckAspectChanged(_:))
        aspect.toolTip = L10n.t("对应 muyan.size（如 \"4:3\"）/ width + height", "Equivalent to muyan.size (e.g. \"4:3\") / width + height")
        row(L10n.t("画幅比例", "Aspect ratio"), aspect)
        row(L10n.t("方向键模式", "Arrow key mode"), popup("arrowMode", opts("arrowMode"), "standard"), width: 180)

        func check(_ title: String, _ key: String, _ fallback: Bool) -> NSButton {
            let b = NSButton(checkboxWithTitle: title, target: self, action: #selector(deckCheckChanged(_:)))
            b.identifier = NSUserInterfaceItemIdentifier(key)
            let cur = ed?.deckConfigString(key, default: fallback ? "true" : "false") ?? (fallback ? "true" : "false")
            b.state = cur.lowercased() == "true" ? .on : .off
            b.toolTip = L10n.t("对应 muyan: \(key) / 顶层 \(key)", "Equivalent to muyan: \(key) / top-level \(key)")
            return b
        }
        let c1 = check(L10n.t("鼠标滚轮翻页", "Mouse wheel navigation"), "mouseWheel", false)
        let c2 = check(L10n.t("循环播放", "Loop"), "loop", false)
        let c3 = check(L10n.t("显示进度条", "Show progress bar"), "progress", true)
        let c4 = check(L10n.t("整份自动播放媒体", "Autoplay media"), "autoPlayMedia", false)
        for c in [c1, c2, c3, c4] {
            c.frame = NSRect(x: 202, y: y, width: 300, height: 24)
            v.addSubview(c)
            y -= 36
        }
        let hint = NSTextField(wrappingLabelWithString: L10n.t("这些选项会写入当前文档开头的 frontmatter（等价于 muyan: 文档配置）；无打开文档时控件不可用。", "These options are written to the document frontmatter (equivalent to a muyan: deck block); controls are disabled when no document is open."))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 30, width: 640, height: 36)
        v.addSubview(hint)
        return v
    }

    /// Localized display labels for the Presentation settings popups.
    /// The `value` stays the raw frontmatter/Reveal key value.
    nonisolated static func presentationPopupOptions(for key: String) -> [(title: String, value: String)] {
        switch key {
        case "navigationMode":
            return [
                (L10n.t("默认（按页面布局自动）", "Default (auto layout)"), "default"),
                (L10n.t("线性（所有方向键翻页）", "Linear (all arrows navigate)"), "linear"),
                (L10n.t("网格（横向翻页保留纵向位置）", "Grid (keep vertical position)"), "grid"),
            ]
        case "transitionSpeed":
            return [
                (L10n.t("默认", "Default"), "default"),
                (L10n.t("快速", "Fast"), "fast"),
                (L10n.t("慢速", "Slow"), "slow"),
            ]
        case "slideNumber":
            return [
                (L10n.t("关闭", "Off"), "false"),
                (L10n.t("当前页 / 总页数（c/t）", "Current / total (c/t)"), "c/t"),
                (L10n.t("仅当前页（c）", "Current only (c)"), "c"),
                (L10n.t("横纵索引（h/v）", "Horizontal / vertical (h/v)"), "h/v"),
            ]
        case "codeTheme":
            return [
                (L10n.t("Monokai（深色）", "Monokai (dark)"), "monokai"),
                (L10n.t("Zenburn（暖灰）", "Zenburn (warm gray)"), "zenburn"),
            ]
        case "aspectRatio":
            return [
                (L10n.t("16:9 宽屏", "16:9 Widescreen"), "16:9"),
                (L10n.t("4:3 标准", "4:3 Standard"), "4:3"),
                (L10n.t("9:16 竖屏", "9:16 Portrait"), "9:16"),
            ]
        case "arrowMode":
            return [
                (L10n.t("标准（Reveal 默认行为）", "Standard (Reveal default)"), "standard"),
                (L10n.t("分离：←/→ 只控片段，↑/↓ 翻页", "Split: ←/→ fragments, ↑/↓ slides"), "split"),
            ]
        default:
            return []
        }
    }

    func selectThemeTab() {
        for item in tabView.tabViewItems where (item.identifier as? String) == "themes" {
            tabView.selectTabViewItem(item)
            break
        }
    }

    func selectPresentationTab() {
        for item in tabView.tabViewItems where (item.identifier as? String) == "presentation" {
            tabView.selectTabViewItem(item)
            break
        }
    }

    @objc private func deckPopupChanged(_ sender: NSPopUpButton) {
        guard let key = sender.identifier?.rawValue,
              let value = sender.selectedItem?.representedObject as? String else { return }
        if key == "slideNumber" {
            AppModel.shared.editorWindow?.applyDeckConfig(["slideNumber": value == "false" ? "" : value])
        } else {
            AppModel.shared.editorWindow?.applyDeckConfig([key: value])
        }
    }

    @objc private func deckAspectChanged(_ sender: NSPopUpButton) {
        let preset = (sender.selectedItem?.representedObject as? String) ?? "16:9"
        switch preset {
        case "4:3": AppModel.shared.editorWindow?.applyDeckConfig(["width": "1024", "height": "768"])
        case "9:16": AppModel.shared.editorWindow?.applyDeckConfig(["width": "720", "height": "1280"])
        default: AppModel.shared.editorWindow?.applyDeckConfig(["width": "1280", "height": "720"])
        }
    }

    @objc private func deckCheckChanged(_ sender: NSButton) {
        guard let key = sender.identifier?.rawValue else { return }
        AppModel.shared.editorWindow?.applyDeckConfig([key: sender.state == .on ? "true" : "false"])
    }

    private func makeDataView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))
        let title = NSTextField(labelWithString: L10n.t("文档数据与数据包", "Document Data & Packages"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 360, height: 20)
        v.addSubview(title)
        let desc = NSTextField(wrappingLabelWithString: L10n.t("当前 PDF 的备注、笔迹和 OCR 缓存存在同目录旁车文件；可打包为一个 .muyan 数据文件用于备份或迁移（不包含 PDF 本身）。已存文档数据可查看并清理孤立数据。",
                                                                "Notes, ink and OCR cache for the current PDF live in sidecar files next to it. Bundle them into one .muyan data package for backup or migration (the PDF itself is not included). Stored Document Data lists and cleans up orphaned data."))
        desc.font = .systemFont(ofSize: 12)
        desc.textColor = .secondaryLabelColor
        desc.frame = NSRect(x: 28, y: 360, width: 640, height: 70)
        v.addSubview(desc)
        func addButton(_ title: String, _ action: Selector, y: CGFloat, tip: String) {
            let b = NSButton(title: title, target: self, action: action)
            b.bezelStyle = .rounded
            b.controlSize = .large
            b.font = .systemFont(ofSize: 13, weight: .medium)
            b.frame = NSRect(x: 28, y: y, width: 340, height: 36)
            b.toolTip = tip
            v.addSubview(b)
        }
        addButton(L10n.t("导出当前 PDF 数据包（.muyan）…", "Export Current PDF Data Package (.muyan)…"), #selector(exportDataFromSettings), y: 292,
                  tip: L10n.t("把备注、笔迹、OCR 与演示设置打包为一个文件", "Bundle notes, ink, OCR and presentation settings into one file"))
        addButton(L10n.t("导入数据包（.muyan）…", "Import Data Package (.muyan)…"), #selector(importDataFromSettings), y: 244,
                  tip: L10n.t("用数据包替换当前 PDF 的数据", "Replace the current PDF's data from a package"))
        addButton(L10n.t("已存文档数据（查看 / 清理）…", "Stored Document Data (view / clean up)…"), #selector(showStoredDataFromSettings), y: 196,
                  tip: L10n.t("查看当前文件夹中所有 PDF 的旁车数据，移除孤立数据", "List sidecar data for PDFs in the current folder and remove orphans"))
        return v
    }

    @objc private func exportDataFromSettings() { AppModel.shared.showExportDataPackagePanel() }
    @objc private func importDataFromSettings() { AppModel.shared.showImportDataPackagePanel() }
    @objc private func showStoredDataFromSettings() { AppModel.shared.showStoredDataManager() }

    private func makeGeneralView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: L10n.t("新幻灯片默认设置", "Defaults for New Presentations"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 300, height: 20)
        v.addSubview(title)

        var y: CGFloat = 392
        func row(_ label: String, _ control: NSView) {
            let l = NSTextField(labelWithString: label)
            l.alignment = .right
            l.frame = NSRect(x: 28, y: y + 3, width: 130, height: 18)
            control.frame = NSRect(x: 172, y: y, width: 280, height: 26)
            v.addSubview(l)
            v.addSubview(control)
            y -= 42
        }

        // Day / night first: it's the most-changed preference.
        let appearancePopup = NSPopUpButton()
        for m in Self.appearanceOptions { appearancePopup.addItem(withTitle: m.label) }
        if let i = Self.appearanceOptions.firstIndex(where: { $0.id == SettingsStore.appearance }) {
            appearancePopup.selectItem(at: i)
        }
        appearancePopup.target = self
        appearancePopup.action = #selector(appearanceChanged(_:))
        row(L10n.t("外观", "Appearance"), appearancePopup)

        let themePopup = NSPopUpButton()
        for t in DeckTemplates.themes() { themePopup.addItem(withTitle: DeckTemplates.label(for: t)) }
        if let i = DeckTemplates.themes().firstIndex(where: { $0.id == SettingsStore.defaultTheme }) {
            themePopup.selectItem(at: i)
        }
        themePopup.target = self
        themePopup.action = #selector(defaultThemeChanged(_:))
        row(L10n.t("默认主题", "Default theme"), themePopup)

        let trPopup = NSPopUpButton()
        for t in DeckTemplates.transitions { trPopup.addItem(withTitle: t.title) }
        if let i = DeckTemplates.transitions.firstIndex(where: { $0.id == SettingsStore.defaultTransition }) {
            trPopup.selectItem(at: i)
        }
        trPopup.target = self
        trPopup.action = #selector(defaultTransitionChanged(_:))
        row(L10n.t("默认换页动画", "Default transition"), trPopup)

        let snPopup = NSPopUpButton()
        for opt in Self.slideNumberOptions { snPopup.addItem(withTitle: opt.label) }
        if let i = Self.slideNumberOptions.firstIndex(where: { $0.value == SettingsStore.defaultSlideNumber }) {
            snPopup.selectItem(at: i)
        }
        snPopup.target = self
        snPopup.action = #selector(defaultSlideNumberChanged(_:))
        row(L10n.t("页码格式", "Slide number"), snPopup)
        snPopup.toolTip = L10n.t("页码显示样式：\"3/6\" 表示第 3 页、共 6 页。", "Slide number style: \"3/6\" means slide 3 of 6.")

        let langPopup = NSPopUpButton()
        for l in L10n.Lang.allCases { langPopup.addItem(withTitle: l.label) }
        if let i = L10n.Lang.allCases.firstIndex(of: L10n.override) {
            langPopup.selectItem(at: i)
        }
        langPopup.target = self
        langPopup.action = #selector(languageChanged(_:))
        row(L10n.t("语言", "Language"), langPopup)

        let splitPopup = NSPopUpButton()
        splitPopup.addItem(withTitle: L10n.t("左右并排（编辑 | 预览）", "Side by side (Editor | Preview)"))
        splitPopup.addItem(withTitle: L10n.t("上方预览 · 下方编辑", "Preview on top, editor below"))
        splitPopup.selectItem(at: SettingsStore.presentationSplitVertical ? 1 : 0)
        splitPopup.target = self
        splitPopup.action = #selector(presentationSplitChanged(_:))
        row(L10n.t("演讲分栏", "Presenter split"), splitPopup)
        splitPopup.toolTip = L10n.t("演讲者窗口中源编辑器与预览的排列方式；PDF 演示不受影响。", "How the source editor and preview are arranged in the presenter window; PDF decks are unaffected.")

        let cross = NSButton(checkboxWithTitle: L10n.t("跨页淡入（0.4s，Markdown 与 PDF 演示）", "Cross-slide fade (0.4s, Markdown & PDF)"), target: self, action: #selector(crossfadeChanged(_:)))
        cross.state = SettingsStore.crossfade ? .on : .off
        cross.frame = NSRect(x: 172, y: 82, width: 380, height: 22)
        v.addSubview(cross)

        let hint = NSTextField(labelWithString: L10n.t("新建幻灯片时生效；已有文件仍以各自的 frontmatter 为准。", "Applies to new decks; existing files keep their own frontmatter."))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 48, width: 620, height: 16)
        v.addSubview(hint)
        return v
    }

    private func makeLibraryView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: L10n.t("演示库位置", "Deck Library"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 300, height: 20)
        v.addSubview(title)

        let desc = NSTextField(wrappingLabelWithString: L10n.t(
            "新建的演示默认保存到这个文件夹；编辑器侧边栏与「演示库」窗口都显示这里的 .md。",
            "New decks are saved here by default, and both the editor sidebar and the library window list the .md files in this folder."))
        desc.font = .systemFont(ofSize: 11)
        desc.textColor = .secondaryLabelColor
        desc.frame = NSRect(x: 28, y: 408, width: 640, height: 32)
        v.addSubview(desc)

        let label = NSTextField(labelWithString: L10n.t("文件夹", "Folder"))
        label.alignment = .right
        label.frame = NSRect(x: 28, y: 371, width: 70, height: 18)
        v.addSubview(label)

        let path = NSTextField(labelWithString: "")
        path.font = .monospacedSystemFont(ofSize: 11.5, weight: .regular)
        path.lineBreakMode = .byTruncatingMiddle
        path.frame = NSRect(x: 104, y: 371, width: 430, height: 18)
        path.toolTip = AppModel.shared.libraryRootURL().path
        libraryPathLabel = path
        v.addSubview(path)
        updateLibraryPath()

        let choose = NSButton(title: L10n.t("选择…", "Choose…"), target: self, action: #selector(chooseLibraryFolderSetting))
        choose.bezelStyle = .rounded
        choose.frame = NSRect(x: 544, y: 363, width: 120, height: 28)
        v.addSubview(choose)

        let reveal = NSButton(title: L10n.t("在 Finder 中显示", "Show in Finder"), target: self, action: #selector(revealLibraryFolder))
        reveal.bezelStyle = .rounded
        reveal.frame = NSRect(x: 104, y: 320, width: 150, height: 28)
        v.addSubview(reveal)

        let reset = NSButton(title: L10n.t("使用默认位置", "Use Default Location"), target: self, action: #selector(resetLibraryRootSetting))
        reset.bezelStyle = .rounded
        reset.frame = NSRect(x: 262, y: 320, width: 160, height: 28)
        v.addSubview(reset)

        let hint = NSTextField(wrappingLabelWithString: L10n.t(
            "默认：当前文档所在文件夹；没有打开文档时为 ~/Documents/幕演。更改会立即同步到侧边栏和演示库窗口。",
            "Default: the open deck's folder, or ~/Documents/幕演 when no deck is open. Changes apply to the sidebar and library window immediately."))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .tertiaryLabelColor
        hint.frame = NSRect(x: 28, y: 264, width: 640, height: 34)
        v.addSubview(hint)
        return v
    }

    private func updateLibraryPath() {
        let path = AppModel.shared.libraryRootURL().path
        libraryPathLabel?.stringValue = (path as NSString).abbreviatingWithTildeInPath
        libraryPathLabel?.toolTip = path
    }

    @objc private func chooseLibraryFolderSetting() {
        AppModel.shared.chooseLibraryRoot()
        updateLibraryPath()
    }

    @objc private func resetLibraryRootSetting() {
        AppModel.shared.resetLibraryRoot()
        updateLibraryPath()
    }

    @objc private func revealLibraryFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([AppModel.shared.libraryRootURL()])
    }

    func debugSelectLibraryTab() {
        for item in tabView.tabViewItems where item.identifier as? String == "library" {
            tabView.selectTabViewItem(item)
        }
        updateLibraryPath()
    }

    func debugLibraryPath() -> String { libraryPathLabel?.stringValue ?? "nil" }

    private func makeEditorView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: L10n.t("编辑器", "Editor"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 300, height: 20)
        v.addSubview(title)

        var y: CGFloat = 392
        func rowLabel(_ text: String) {
            let l = NSTextField(labelWithString: text)
            l.alignment = .right
            l.frame = NSRect(x: 28, y: y + 4, width: 130, height: 18)
            v.addSubview(l)
        }

        // 字体
        rowLabel(L10n.t("字体", "Font"))
        let fontPopup = NSPopUpButton(frame: NSRect(x: 172, y: y, width: 260, height: 26))
        let choices = EditorStyle.fontChoices
        for c in choices { fontPopup.addItem(withTitle: c.title) }
        if let i = choices.firstIndex(where: { $0.family == SettingsStore.editorFontFamily }) {
            fontPopup.selectItem(at: i)
        }
        fontPopup.target = self
        fontPopup.action = #selector(editorFontFamilyChanged(_:))
        v.addSubview(fontPopup)
        y -= 46

        // 字号
        rowLabel(L10n.t("字号", "Size"))
        let sizeSlider = NSSlider(value: SettingsStore.editorFontSize, minValue: 11, maxValue: 20,
                                  target: self, action: #selector(editorSizeChanged(_:)))
        sizeSlider.frame = NSRect(x: 172, y: y, width: 260, height: 24)
        sizeSlider.numberOfTickMarks = 10
        sizeSlider.allowsTickMarkValuesOnly = true
        v.addSubview(sizeSlider)
        let sizeValue = NSTextField(labelWithString: "\(Int(SettingsStore.editorFontSize)) pt")
        sizeValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        sizeValue.textColor = .secondaryLabelColor
        sizeValue.frame = NSRect(x: 440, y: y + 4, width: 80, height: 18)
        sizeValue.tag = 2001
        v.addSubview(sizeValue)
        y -= 46

        // 行高
        rowLabel(L10n.t("行高", "Line height"))
        let lhSlider = NSSlider(value: SettingsStore.editorLineHeight, minValue: 1.0, maxValue: 1.8,
                                target: self, action: #selector(editorLineHeightChanged(_:)))
        lhSlider.frame = NSRect(x: 172, y: y, width: 260, height: 24)
        lhSlider.numberOfTickMarks = 9
        v.addSubview(lhSlider)
        let lhValue = NSTextField(labelWithString: String(format: "%.2f×", SettingsStore.editorLineHeight))
        lhValue.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        lhValue.textColor = .secondaryLabelColor
        lhValue.frame = NSRect(x: 440, y: y + 4, width: 80, height: 18)
        lhValue.tag = 2002
        v.addSubview(lhValue)
        y -= 46

        // 外观
        rowLabel(L10n.t("编辑器外观", "Appearance"))
        let seg = NSSegmentedControl(labels: [L10n.t("浅色", "Light"), L10n.t("深色", "Dark")], trackingMode: .selectOne,
                                     target: self, action: #selector(editorAppearanceChanged(_:)))
        seg.selectedSegment = SettingsStore.editorDark ? 1 : 0
        seg.frame = NSRect(x: 172, y: y, width: 160, height: 26)
        v.addSubview(seg)
        y -= 46

        // 自动保存
        let auto = NSButton(checkboxWithTitle: L10n.t("自动保存（2 秒防抖）", "Autosave (2 s debounce)"), target: self, action: #selector(autosaveChanged(_:)))
        auto.state = SettingsStore.autosave ? .on : .off
        auto.frame = NSRect(x: 172, y: y, width: 320, height: 20)
        v.addSubview(auto)
        y -= 30

        let clean = NSButton(checkboxWithTitle: L10n.t("保存时清理行尾空白与多余空行", "Trim trailing spaces & extra blank lines on save"), target: self, action: #selector(cleanOnSaveChanged(_:)))
        clean.state = SettingsStore.cleanOnSave ? .on : .off
        clean.frame = NSRect(x: 172, y: y, width: 460, height: 20)
        v.addSubview(clean)
        y -= 30

        let spell = NSButton(checkboxWithTitle: L10n.t("拼写检查", "Spell checking"), target: self, action: #selector(spellCheckChanged(_:)))
        spell.state = SettingsStore.spellCheck ? .on : .off
        spell.frame = NSRect(x: 172, y: y, width: 320, height: 20)
        v.addSubview(spell)
        y -= 30

        let typewriter = NSButton(checkboxWithTitle: L10n.t("打字机模式（光标垂直居中）", "Typewriter mode (center caret)"), target: self, action: #selector(typewriterChanged(_:)))
        typewriter.state = SettingsStore.typewriter ? .on : .off
        typewriter.frame = NSRect(x: 172, y: y, width: 420, height: 20)
        v.addSubview(typewriter)
        y -= 30

        let fold = NSButton(checkboxWithTitle: L10n.t("折叠设置块（简洁视图，光标进入自动展开）", "Fold settings blocks (simple view, expands on cursor)"), target: self, action: #selector(foldDirectiveBlocksChanged(_:)))
        fold.state = SettingsStore.foldDirectiveBlocks ? .on : .off
        fold.frame = NSRect(x: 172, y: y, width: 460, height: 20)
        v.addSubview(fold)

        let hint = NSTextField(labelWithString: L10n.t("编辑器是独立的写作面，永不跟随幻灯片主题；字体/字号/行高/外观实时生效。", "The editor is its own writing surface and never follows the deck theme; changes apply instantly."))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 54, width: 620, height: 16)
        v.addSubview(hint)
        return v
    }

    private func makeThemesView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: L10n.t("主题中心（内置 / Marp 兼容 / 自定义 CSS）", "Theme Center (Built-in / Marp / Custom CSS)"))
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 300, height: 20)
        v.addSubview(title)

        let hint = NSTextField(labelWithString: L10n.t("Reveal 主题就是一份 CSS —— 导入后立即出现在工具栏与「主题」面板。", "A Reveal theme is just a CSS file — imported themes appear in the toolbar and Theme panel immediately."))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 426, width: 620, height: 16)
        v.addSubview(hint)

        let table = NSTableView()
        let nameCol = NSTableColumn(identifier: .init("name"))
        nameCol.title = L10n.t("主题", "Theme")
        nameCol.width = 380
        let srcCol = NSTableColumn(identifier: .init("source"))
        srcCol.title = L10n.t("来源", "Source")
        srcCol.width = 120
        table.addTableColumn(nameCol)
        table.addTableColumn(srcCol)
        table.headerView = NSTableHeaderView()
        table.rowHeight = 24
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(applySelectedTheme)
        themeTable = table

        let scroll = NSScrollView(frame: NSRect(x: 28, y: 108, width: 420, height: 300))
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        v.addSubview(scroll)

        let prevTitle = NSTextField(labelWithString: L10n.t("预览", "Preview"))
        prevTitle.font = .systemFont(ofSize: 11, weight: .semibold)
        prevTitle.textColor = .secondaryLabelColor
        prevTitle.frame = NSRect(x: 468, y: 386, width: 180, height: 16)
        v.addSubview(prevTitle)
        let desc = NSTextField(wrappingLabelWithString: "")
        desc.font = .systemFont(ofSize: 11)
        desc.textColor = .secondaryLabelColor
        desc.frame = NSRect(x: 468, y: 112, width: 196, height: 90)
        themePreviewLabel = desc
        v.addSubview(desc)

        let y1: CGFloat = 66
        let importBtn = NSButton(title: L10n.t("导入 CSS…", "Import CSS…"), target: self, action: #selector(importTheme))
        importBtn.frame = NSRect(x: 28, y: y1, width: 108, height: 28)
        importBtn.bezelStyle = .rounded
        v.addSubview(importBtn)

        let urlBtn = NSButton(title: L10n.t("从 URL 导入…", "Import from URL…"), target: self, action: #selector(importFromURL))
        urlBtn.frame = NSRect(x: 144, y: y1, width: 128, height: 28)
        urlBtn.bezelStyle = .rounded
        v.addSubview(urlBtn)

        let openBtn = NSButton(title: L10n.t("打开主题目录", "Open Theme Folder"), target: self, action: #selector(openThemeDir))
        openBtn.frame = NSRect(x: 280, y: y1, width: 120, height: 28)
        openBtn.bezelStyle = .rounded
        v.addSubview(openBtn)

        let delBtn = NSButton(title: L10n.t("删除导入主题", "Delete Imported Theme"), target: self, action: #selector(deleteTheme))
        delBtn.frame = NSRect(x: 408, y: y1, width: 120, height: 28)
        delBtn.bezelStyle = .rounded
        v.addSubview(delBtn)

        let applyBtn = NSButton(title: L10n.t("应用到当前文档", "Apply to Current Document"), target: self, action: #selector(applySelectedTheme))
        applyBtn.frame = NSRect(x: 536, y: y1, width: 136, height: 28)
        applyBtn.bezelStyle = .rounded
        v.addSubview(applyBtn)

        let tip = NSTextField(labelWithString: L10n.t("双击主题行也可直接应用到当前文档。", "Double-click a theme row to apply it to the current document."))
        tip.font = .systemFont(ofSize: 11)
        tip.textColor = .secondaryLabelColor
        tip.frame = NSRect(x: 28, y: 22, width: 620, height: 16)
        v.addSubview(tip)
        return v
    }

    // MARK: - general actions

    /// Human-readable slide-number options (reveal values under the hood).
    static let slideNumberOptions: [(label: String, value: String)] = [
        (L10n.t("3/6 · 当前页 / 总页数", "3/6 · current / total"), "c/t"),
        (L10n.t("3 · 仅当前页码", "3 · current slide only"), "c"),
        (L10n.t("3.1 · 横向.纵向", "3.1 · horizontal.vertical"), "h.v"),
        (L10n.t("不显示页码", "Hide slide numbers"), "false"),
    ]

    @objc private func defaultThemeChanged(_ sender: NSPopUpButton) {
        let list = DeckTemplates.themes()
        if list.indices.contains(sender.indexOfSelectedItem) {
            SettingsStore.defaultTheme = list[sender.indexOfSelectedItem].id
        }
    }

    @objc private func defaultTransitionChanged(_ sender: NSPopUpButton) {
        let i = sender.indexOfSelectedItem
        if DeckTemplates.transitions.indices.contains(i) {
            SettingsStore.defaultTransition = DeckTemplates.transitions[i].id
        }
    }

    static let appearanceOptions: [(id: String, label: String)] = [
        ("system", L10n.t("跟随系统", "System")),
        ("light", L10n.t("白天（浅色）", "Light")),
        ("dark", L10n.t("黑夜（深色）", "Dark")),
    ]

    @objc private func appearanceChanged(_ sender: NSPopUpButton) {
        guard Self.appearanceOptions.indices.contains(sender.indexOfSelectedItem) else { return }
        AppModel.shared.applyAppearance(Self.appearanceOptions[sender.indexOfSelectedItem].id)
    }

    @objc private func languageChanged(_ sender: NSPopUpButton) {
        let all = L10n.Lang.allCases
        guard all.indices.contains(sender.indexOfSelectedItem) else { return }
        let old = L10n.override
        L10n.override = all[sender.indexOfSelectedItem]
        if old != L10n.override {
            AppModel.shared.languageDidChange()
        }
    }

    @objc private func presentationSplitChanged(_ sender: NSPopUpButton) {
        SettingsStore.presentationSplitVertical = sender.indexOfSelectedItem == 1
        NotificationCenter.default.post(name: .muyanPresentationSplitChanged, object: nil)
    }

    @objc private func defaultSlideNumberChanged(_ sender: NSPopUpButton) {
        let opts = Self.slideNumberOptions
        guard opts.indices.contains(sender.indexOfSelectedItem) else { return }
        SettingsStore.defaultSlideNumber = opts[sender.indexOfSelectedItem].value
    }

    // MARK: - editor actions

    @objc private func editorFontFamilyChanged(_ sender: NSPopUpButton) {
        let choices = EditorStyle.fontChoices
        if choices.indices.contains(sender.indexOfSelectedItem) {
            SettingsStore.editorFontFamily = choices[sender.indexOfSelectedItem].family
            NotificationCenter.default.post(name: .muyanEditorStyleChanged, object: nil)
        }
    }

    @objc private func editorSizeChanged(_ sender: NSSlider) {
        SettingsStore.editorFontSize = sender.doubleValue
        if let l = sender.superview?.viewWithTag(2001) as? NSTextField {
            l.stringValue = "\(Int(sender.doubleValue)) pt"
        }
        NotificationCenter.default.post(name: .muyanEditorStyleChanged, object: nil)
    }

    @objc private func editorLineHeightChanged(_ sender: NSSlider) {
        SettingsStore.editorLineHeight = (sender.doubleValue * 20).rounded() / 20
        if let l = sender.superview?.viewWithTag(2002) as? NSTextField {
            l.stringValue = String(format: "%.2f×", SettingsStore.editorLineHeight)
        }
        NotificationCenter.default.post(name: .muyanEditorStyleChanged, object: nil)
    }

    @objc private func editorAppearanceChanged(_ sender: NSSegmentedControl) {
        SettingsStore.editorDark = (sender.selectedSegment == 1)
        NotificationCenter.default.post(name: .muyanEditorStyleChanged, object: nil)
    }

    @objc private func cleanOnSaveChanged(_ sender: NSButton) {
        SettingsStore.cleanOnSave = (sender.state == .on)
    }

    @objc private func spellCheckChanged(_ sender: NSButton) {
        SettingsStore.spellCheck = (sender.state == .on)
        AppModel.shared.editorWindow?.applyEditorSettings()
    }

    @objc private func autosaveChanged(_ sender: NSButton) {
        SettingsStore.autosave = (sender.state == .on)
    }

    @objc private func typewriterChanged(_ sender: NSButton) {
        SettingsStore.typewriter = (sender.state == .on)
        AppModel.shared.editorWindow?.applyTypewriterSetting()
    }

    @objc private func foldDirectiveBlocksChanged(_ sender: NSButton) {
        let on = sender.state == .on
        SettingsStore.foldDirectiveBlocks = on
        AppModel.shared.editorWindow?.setDirectiveFoldingEnabled(on)
    }

    @objc private func crossfadeChanged(_ sender: NSButton) {
        SettingsStore.crossfade = (sender.state == .on)
        AppModel.shared.editorWindow?.renderToPreview()
    }

    // MARK: - theme actions

    private func reloadThemes() {
        let builtinIDs = Set(DeckTemplates.knownThemes.map(\.id))
        themes = DeckTemplates.themes().map { t in
            (id: t.id, title: t.title, builtin: builtinIDs.contains(t.id))
        }
        themeTable?.reloadData()
        let currentTheme = (AppModel.shared.editorWindow?.deckConfigString("theme", default: SettingsStore.defaultTheme) ?? SettingsStore.defaultTheme).lowercased()
        var targetRow = themes.firstIndex(where: { $0.id == currentTheme }) ?? 0
        if targetRow < 0 { targetRow = 0 }
        if !themes.isEmpty {
            themeTable?.selectRowIndexes(IndexSet(integer: targetRow), byExtendingSelection: false)
            updateThemePreview(themeID: themes[targetRow].id)
        }
    }

    private func updateThemePreview(themeID: String) {
        themePreviewSwatch?.removeFromSuperview()
        themePreviewSwatch = nil
        guard let theme = DeckTemplates.themes().first(where: { $0.id == themeID }) else {
            themePreviewLabel?.stringValue = L10n.t("自定义 CSS 主题（无可视色板预览）", "Custom CSS theme (no color swatch preview)")
            return
        }
        let sw = ThemeSwatchView(theme: theme, frame: NSRect(x: 468, y: 240, width: 196, height: 134))
        sw.isSelected = true
        themePreviewSwatch = sw
        if let themesTab = tabView.tabViewItems.first(where: { ($0.identifier as? String) == "themes" })?.view {
            themesTab.addSubview(sw)
        }
        themePreviewSwatch?.frame = NSRect(x: 468, y: 240, width: 196, height: 134)
        let label = DeckTemplates.label(for: theme)
        let desc = DeckTemplates.description(for: theme.id)
        themePreviewLabel?.stringValue = desc.isEmpty ? label : "\(label)\n\(desc)"
    }

    @objc private func importTheme() {
        guard let window, let dir = SlideViewAssets.themeDir() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "css") ?? .plainText]
        panel.allowsMultipleSelection = true
        panel.message = L10n.t("选择 Reveal 主题 CSS 文件", "Choose Reveal theme CSS files")
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK else { return }
            var imported = 0
            for src in panel.urls {
                let dest = dir.appendingPathComponent(src.lastPathComponent)
                try? FileManager.default.removeItem(at: dest)
                if (try? FileManager.default.copyItem(at: src, to: dest)) != nil { imported += 1 }
            }
            self?.afterThemeChange(count: imported)
        }
    }

    @objc private func importFromURL() {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = L10n.t("从 URL 导入主题", "Import Theme from URL")
        alert.informativeText = L10n.t("粘贴一份 Reveal 主题 CSS 的直链（http/https）。", "Paste a direct link to a Reveal theme CSS file (http/https).")
        alert.addButton(withTitle: L10n.t("下载", "Download"))
        alert.addButton(withTitle: L10n.t("取消", "Cancel"))
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 380, height: 24))
        field.placeholderString = "https://example.com/theme.css"
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .alertFirstButtonReturn,
                  let url = URL(string: field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)),
                  url.scheme == "http" || url.scheme == "https",
                  let dir = SlideViewAssets.themeDir() else { return }
            self?.downloadTheme(from: url, into: dir)
        }
    }

    private func downloadTheme(from url: URL, into dir: URL) {
        URLSession.shared.dataTask(with: url) { [weak self] data, _, error in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let self else { return }
                    guard let data, error == nil, !data.isEmpty else {
                        NSAlert(error: NSError(domain: "Muyan", code: 10,
                                               userInfo: [NSLocalizedDescriptionKey: L10n.t("下载失败：\(error?.localizedDescription ?? "无数据")", "Download failed: \(error?.localizedDescription ?? "No data")")])).runModal()
                        return
                    }
                    var name = url.lastPathComponent.isEmpty ? "imported-theme.css" : url.lastPathComponent
                    if !name.lowercased().hasSuffix(".css") { name += ".css" }
                    do {
                        try data.write(to: dir.appendingPathComponent(name))
                        self.afterThemeChange(count: 1)
                    } catch {
                        NSAlert(error: error).runModal()
                    }
                }
            }
        }.resume()
    }

    private func afterThemeChange(count: Int) {
        reloadThemes()
        AppModel.shared.editorWindow?.syncToolbarToDocument()
        if count > 0 {
            window?.title = L10n.t("设置 — 已导入 \(count) 个主题", "Settings — imported \(count) theme(s)")
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.window?.title = L10n.t("设置", "Settings")
            }
        }
    }

    @objc private func openThemeDir() {
        if let dir = SlideViewAssets.themeDir() {
            NSWorkspace.shared.activateFileViewerSelecting([dir])
        }
    }

    @objc private func deleteTheme() {
        let row = themeTable.selectedRow
        guard themes.indices.contains(row) else { return }
        let t = themes[row]
        guard !t.builtin else {
            NSAlert(error: NSError(domain: "Muyan", code: 11,
                                   userInfo: [NSLocalizedDescriptionKey: L10n.t("内置主题不能删除（可删除导入的）", "Built-in themes can't be deleted (imported ones can).")])).runModal()
            return
        }
        if let dir = SlideViewAssets.themeDir() {
            try? FileManager.default.removeItem(at: dir.appendingPathComponent(t.id + ".css"))
        }
        afterThemeChange(count: 1)
    }

    @objc private func applySelectedTheme() {
        let row = themeTable.selectedRow
        guard themes.indices.contains(row) else { return }
        AppModel.shared.editorWindow?.applyTheme(
            theme: themes[row].id,
            transition: AppModel.shared.editorWindow?.currentTransitionID() ?? "slide")
    }
}

extension SettingsWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int { themes.count }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard (notification.object as? NSTableView) === themeTable else { return }
        let row = themeTable.selectedRow
        if themes.indices.contains(row) { updateThemePreview(themeID: themes[row].id) }
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let t = themes[row]
        let text: String
        switch tableColumn?.identifier.rawValue {
        case "name":
            if let theme = DeckTemplates.themes().first(where: { $0.id == t.id }) {
                text = DeckTemplates.label(for: theme) + (t.builtin ? "" : "  ★")
            } else {
                text = t.title
            }
        default: text = t.builtin ? L10n.t("内置", "Built-in") : L10n.t("导入", "Imported")
        }
        let cell = NSTextField(labelWithString: text)
        cell.font = .systemFont(ofSize: 12)
        return cell
    }
}
