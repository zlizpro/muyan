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
    private var themes: [(id: String, title: String, builtin: Bool)] = []

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 700, height: 560),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false)
        window.title = "设置"
        window.center()
        super.init(window: window)

        tabView.frame = NSRect(x: 0, y: 0, width: 700, height: 560)
        tabView.autoresizingMask = [.width, .height]

        let general = NSTabViewItem(identifier: "general")
        general.label = "通用"
        general.view = makeGeneralView()
        tabView.addTabViewItem(general)

        let editor = NSTabViewItem(identifier: "editor")
        editor.label = "编辑器"
        editor.view = makeEditorView()
        tabView.addTabViewItem(editor)

        let themesItem = NSTabViewItem(identifier: "themes")
        themesItem.label = "主题"
        themesItem.view = makeThemesView()
        tabView.addTabViewItem(themesItem)

        window.contentView = tabView
        reloadThemes()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - tabs

    private func makeGeneralView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: "新幻灯片默认设置")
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

        let themePopup = NSPopUpButton()
        for t in DeckTemplates.themes() { themePopup.addItem(withTitle: t.title) }
        if let i = DeckTemplates.themes().firstIndex(where: { $0.id == SettingsStore.defaultTheme }) {
            themePopup.selectItem(at: i)
        }
        themePopup.target = self
        themePopup.action = #selector(defaultThemeChanged(_:))
        row("默认主题", themePopup)

        let trPopup = NSPopUpButton()
        for t in DeckTemplates.transitions { trPopup.addItem(withTitle: t.title) }
        if let i = DeckTemplates.transitions.firstIndex(where: { $0.id == SettingsStore.defaultTransition }) {
            trPopup.selectItem(at: i)
        }
        trPopup.target = self
        trPopup.action = #selector(defaultTransitionChanged(_:))
        row("默认换页动画", trPopup)

        let snPopup = NSPopUpButton()
        for s2 in ["c/t", "c", "h.v", "false"] { snPopup.addItem(withTitle: s2) }
        if let i = ["c/t", "c", "h.v", "false"].firstIndex(of: SettingsStore.defaultSlideNumber) {
            snPopup.selectItem(at: i)
        }
        snPopup.target = self
        snPopup.action = #selector(defaultSlideNumberChanged(_:))
        row("页码格式", snPopup)

        let hint = NSTextField(labelWithString: "新建幻灯片时生效；已有文件仍以各自的 frontmatter 为准。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 120, width: 620, height: 16)
        v.addSubview(hint)
        return v
    }

    private func makeEditorView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: "编辑器")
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
        rowLabel("字体")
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
        rowLabel("字号")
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
        rowLabel("行高")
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
        rowLabel("编辑器外观")
        let seg = NSSegmentedControl(labels: ["浅色", "深色"], trackingMode: .selectOne,
                                     target: self, action: #selector(editorAppearanceChanged(_:)))
        seg.selectedSegment = SettingsStore.editorDark ? 1 : 0
        seg.frame = NSRect(x: 172, y: y, width: 160, height: 26)
        v.addSubview(seg)
        y -= 46

        // 自动保存
        let auto = NSButton(checkboxWithTitle: "自动保存（2 秒防抖）", target: self, action: #selector(autosaveChanged(_:)))
        auto.state = SettingsStore.autosave ? .on : .off
        auto.frame = NSRect(x: 172, y: y, width: 320, height: 20)
        v.addSubview(auto)

        let hint = NSTextField(labelWithString: "编辑器是独立的写作面，永不跟随幻灯片主题；字体/字号/行高/外观实时生效。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 120, width: 620, height: 16)
        v.addSubview(hint)
        return v
    }

    private func makeThemesView() -> NSView {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 700, height: 500))

        let title = NSTextField(labelWithString: "主题管理")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 28, y: 448, width: 300, height: 20)
        v.addSubview(title)

        let hint = NSTextField(labelWithString: "Reveal 主题就是一份 CSS —— 导入后立即出现在工具栏与「主题」面板。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 28, y: 426, width: 620, height: 16)
        v.addSubview(hint)

        let table = NSTableView()
        let nameCol = NSTableColumn(identifier: .init("name"))
        nameCol.title = "主题"
        nameCol.width = 380
        let srcCol = NSTableColumn(identifier: .init("source"))
        srcCol.title = "来源"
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

        let scroll = NSScrollView(frame: NSRect(x: 28, y: 108, width: 644, height: 300))
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        v.addSubview(scroll)

        let y1: CGFloat = 66
        let importBtn = NSButton(title: "导入 CSS…", target: self, action: #selector(importTheme))
        importBtn.frame = NSRect(x: 28, y: y1, width: 108, height: 28)
        importBtn.bezelStyle = .rounded
        v.addSubview(importBtn)

        let urlBtn = NSButton(title: "从 URL 导入…", target: self, action: #selector(importFromURL))
        urlBtn.frame = NSRect(x: 144, y: y1, width: 128, height: 28)
        urlBtn.bezelStyle = .rounded
        v.addSubview(urlBtn)

        let openBtn = NSButton(title: "打开主题目录", target: self, action: #selector(openThemeDir))
        openBtn.frame = NSRect(x: 280, y: y1, width: 120, height: 28)
        openBtn.bezelStyle = .rounded
        v.addSubview(openBtn)

        let delBtn = NSButton(title: "删除导入主题", target: self, action: #selector(deleteTheme))
        delBtn.frame = NSRect(x: 408, y: y1, width: 120, height: 28)
        delBtn.bezelStyle = .rounded
        v.addSubview(delBtn)

        let applyBtn = NSButton(title: "应用到当前文档", target: self, action: #selector(applySelectedTheme))
        applyBtn.frame = NSRect(x: 536, y: y1, width: 136, height: 28)
        applyBtn.bezelStyle = .rounded
        v.addSubview(applyBtn)

        let tip = NSTextField(labelWithString: "双击主题行也可直接应用到当前文档。")
        tip.font = .systemFont(ofSize: 11)
        tip.textColor = .secondaryLabelColor
        tip.frame = NSRect(x: 28, y: 22, width: 620, height: 16)
        v.addSubview(tip)
        return v
    }

    // MARK: - general actions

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

    @objc private func defaultSlideNumberChanged(_ sender: NSPopUpButton) {
        SettingsStore.defaultSlideNumber = sender.titleOfSelectedItem ?? "c/t"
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

    @objc private func autosaveChanged(_ sender: NSButton) {
        SettingsStore.autosave = (sender.state == .on)
    }

    // MARK: - theme actions

    private func reloadThemes() {
        let builtinIDs = Set(DeckTemplates.knownThemes.map(\.id))
        themes = DeckTemplates.themes().map { t in
            (id: t.id, title: t.title, builtin: builtinIDs.contains(t.id))
        }
        themeTable?.reloadData()
    }

    @objc private func importTheme() {
        guard let window, let dir = SlideViewAssets.themeDir() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "css") ?? .plainText]
        panel.allowsMultipleSelection = true
        panel.message = "选择 Reveal 主题 CSS 文件"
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
        alert.messageText = "从 URL 导入主题"
        alert.informativeText = "粘贴一份 Reveal 主题 CSS 的直链（http/https）。"
        alert.addButton(withTitle: "下载")
        alert.addButton(withTitle: "取消")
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
                                               userInfo: [NSLocalizedDescriptionKey: "下载失败：\(error?.localizedDescription ?? "无数据")"])).runModal()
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
            window?.title = "设置 — 已导入 \(count) 个主题"
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.window?.title = "设置"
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
                                   userInfo: [NSLocalizedDescriptionKey: "内置主题不能删除（可删除导入的）"])).runModal()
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

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let t = themes[row]
        let text: String
        switch tableColumn?.identifier.rawValue {
        case "name": text = t.title + (t.builtin ? "" : "  ★")
        default: text = t.builtin ? "内置" : "导入"
        }
        let cell = NSTextField(labelWithString: text)
        cell.font = .systemFont(ofSize: 12)
        return cell
    }
}
