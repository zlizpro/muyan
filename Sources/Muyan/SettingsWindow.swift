import AppKit
import Foundation
import UniformTypeIdentifiers

/// Settings window (⌘,): General · Editor · Themes.
@MainActor
final class SettingsWindowController: NSWindowController {
    private let tabController = NSTabViewController()
    private var themeTable: NSTableView!
    private var themes: [(id: String, title: String, builtin: Bool)] = []

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 430),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false)
        window.title = "设置"
        window.center()
        window.toolbarStyle = .preference
        super.init(window: window)
        tabController.tabStyle = .toolbar
        tabController.addTabViewItem(NSTabViewItem(viewController: GeneralSettingsTab()))
        tabController.addTabViewItem(NSTabViewItem(viewController: EditorSettingsTab()))
        tabController.addTabViewItem(NSTabViewItem(viewController: themesTab()))
        window.contentViewController = tabController
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - themes tab

    private func themesTab() -> NSViewController {
        let vc = NSViewController()
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 380))
        vc.view = v

        let title = NSTextField(labelWithString: "主题管理")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 24, y: 336, width: 300, height: 20)
        v.addSubview(title)

        let hint = NSTextField(labelWithString: "Reveal 主题就是一份 CSS —— 导入后立即出现在工具栏与「主题」面板。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 24, y: 314, width: 560, height: 16)
        v.addSubview(hint)

        let table = NSTableView()
        let nameCol = NSTableColumn(identifier: .init("name"))
        nameCol.title = "主题"
        nameCol.width = 340
        let srcCol = NSTableColumn(identifier: .init("source"))
        srcCol.title = "来源"
        srcCol.width = 140
        table.addTableColumn(nameCol)
        table.addTableColumn(srcCol)
        table.headerView = NSTableHeaderView()
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(applySelectedTheme)
        themeTable = table

        let scroll = NSScrollView()
        scroll.frame = NSRect(x: 24, y: 96, width: 572, height: 208)
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        v.addSubview(scroll)

        let row1Y: CGFloat = 56
        let importBtn = NSButton(title: "导入 CSS…", target: self, action: #selector(importTheme))
        importBtn.frame = NSRect(x: 24, y: row1Y, width: 110, height: 28)
        importBtn.bezelStyle = .rounded
        v.addSubview(importBtn)

        let urlBtn = NSButton(title: "从 URL 导入…", target: self, action: #selector(importFromURL))
        urlBtn.frame = NSRect(x: 140, y: row1Y, width: 130, height: 28)
        urlBtn.bezelStyle = .rounded
        v.addSubview(urlBtn)

        let openBtn = NSButton(title: "打开主题目录", target: self, action: #selector(openThemeDir))
        openBtn.frame = NSRect(x: 276, y: row1Y, width: 120, height: 28)
        openBtn.bezelStyle = .rounded
        v.addSubview(openBtn)

        let delBtn = NSButton(title: "删除导入主题", target: self, action: #selector(deleteTheme))
        delBtn.frame = NSRect(x: 402, y: row1Y, width: 120, height: 28)
        delBtn.bezelStyle = .rounded
        v.addSubview(delBtn)

        let applyBtn = NSButton(title: "应用到当前文档", target: self, action: #selector(applySelectedTheme))
        applyBtn.frame = NSRect(x: 24, y: 18, width: 150, height: 28)
        applyBtn.bezelStyle = .rounded
        v.addSubview(applyBtn)

        reloadThemes()
        return vc
    }

    private func reloadThemes() {
        let builtinIDs = Set(DeckTemplates.knownThemes.map(\.id))
        themes = DeckTemplates.themes().map { t in
            (id: t.id, title: t.title, builtin: builtinIDs.contains(t.id))
        }
        themeTable?.reloadData()
    }

    // MARK: - actions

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
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 360, height: 24))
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
                    let dest = dir.appendingPathComponent(name)
                    do {
                        try data.write(to: dest)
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
        let id = themes[row].id
        AppModel.shared.editorWindow?.applyTheme(
            theme: id,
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

// MARK: - simple tab views

@MainActor
final class GeneralSettingsTab: NSViewController {
    private let themePopup = NSPopUpButton()
    private let transitionPopup = NSPopUpButton()
    private let slideNumberPopup = NSPopUpButton()

    override func loadView() {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 380))
        self.view = v

        let title = NSTextField(labelWithString: "新幻灯片默认设置")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 24, y: 330, width: 300, height: 20)
        v.addSubview(title)

        var y: CGFloat = 280
        func row(_ label: String, _ control: NSView) {
            let l = NSTextField(labelWithString: label)
            l.alignment = .right
            l.frame = NSRect(x: 24, y: y + 3, width: 120, height: 18)
            control.frame = NSRect(x: 150, y: y, width: 260, height: 26)
            v.addSubview(l)
            v.addSubview(control)
            y -= 40
        }

        for t in DeckTemplates.themes() { themePopup.addItem(withTitle: t.title) }
        let curTheme = SettingsStore.defaultTheme
        if let i = DeckTemplates.themes().firstIndex(where: { $0.id == curTheme }) {
            themePopup.selectItem(at: i)
        }
        themePopup.target = self
        themePopup.action = #selector(themeChanged)
        row("默认主题", themePopup)

        for t in DeckTemplates.transitions { transitionPopup.addItem(withTitle: t.title) }
        if let i = DeckTemplates.transitions.firstIndex(where: { $0.id == SettingsStore.defaultTransition }) {
            transitionPopup.selectItem(at: i)
        }
        transitionPopup.target = self
        transitionPopup.action = #selector(transitionChanged)
        row("默认换页动画", transitionPopup)

        for v2 in ["c/t", "c", "h.v", "false"] { slideNumberPopup.addItem(withTitle: v2) }
        if let i = ["c/t", "c", "h.v", "false"].firstIndex(of: SettingsStore.defaultSlideNumber) {
            slideNumberPopup.selectItem(at: i)
        }
        slideNumberPopup.target = self
        slideNumberPopup.action = #selector(slideNumberChanged)
        row("页码格式", slideNumberPopup)

        let hint = NSTextField(labelWithString: "新建幻灯片时生效；已有文件仍以各自的 frontmatter 为准。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 24, y: 120, width: 560, height: 16)
        v.addSubview(hint)
    }

    @objc private func themeChanged() {
        let list = DeckTemplates.themes()
        if list.indices.contains(themePopup.indexOfSelectedItem) {
            SettingsStore.defaultTheme = list[themePopup.indexOfSelectedItem].id
        }
    }

    @objc private func transitionChanged() {
        let i = transitionPopup.indexOfSelectedItem
        if DeckTemplates.transitions.indices.contains(i) {
            SettingsStore.defaultTransition = DeckTemplates.transitions[i].id
        }
    }

    @objc private func slideNumberChanged() {
        SettingsStore.defaultSlideNumber = slideNumberPopup.titleOfSelectedItem ?? "c/t"
    }
}

@MainActor
final class EditorSettingsTab: NSViewController {
    private let sizeLabel = NSTextField(labelWithString: "13")
    private let slider = NSSlider(value: 13, minValue: 11, maxValue: 18,
                                  target: nil, action: nil)
    private let autosaveBox = NSButton(checkboxWithTitle: "自动保存（2 秒防抖）", target: nil, action: nil)

    override func loadView() {
        let v = NSView(frame: NSRect(x: 0, y: 0, width: 620, height: 380))
        self.view = v

        let title = NSTextField(labelWithString: "编辑器")
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        title.frame = NSRect(x: 24, y: 330, width: 300, height: 20)
        v.addSubview(title)

        let sizeTitle = NSTextField(labelWithString: "字号")
        sizeTitle.alignment = .right
        sizeTitle.frame = NSRect(x: 24, y: 293, width: 120, height: 18)
        v.addSubview(sizeTitle)

        slider.frame = NSRect(x: 150, y: 288, width: 260, height: 24)
        slider.target = self
        slider.action = #selector(sizeChanged)
        slider.numberOfTickMarks = 8
        slider.allowsTickMarkValuesOnly = true
        slider.doubleValue = SettingsStore.editorFontSize
        v.addSubview(slider)

        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        sizeLabel.frame = NSRect(x: 418, y: 293, width: 60, height: 18)
        sizeLabel.stringValue = "\(Int(SettingsStore.editorFontSize)) pt"
        v.addSubview(sizeLabel)

        autosaveBox.frame = NSRect(x: 150, y: 240, width: 300, height: 20)
        autosaveBox.state = SettingsStore.autosave ? .on : .off
        autosaveBox.target = self
        autosaveBox.action = #selector(autosaveChanged)
        v.addSubview(autosaveBox)

        let hint = NSTextField(labelWithString: "编辑器始终使用等宽字体与浅色纸感配色 —— 与幻灯片主题无关。")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.frame = NSRect(x: 24, y: 120, width: 560, height: 16)
        v.addSubview(hint)
    }

    @objc private func sizeChanged() {
        let size = slider.doubleValue
        SettingsStore.editorFontSize = size
        sizeLabel.stringValue = "\(Int(size)) pt"
        NotificationCenter.default.post(name: .muyanEditorFontChanged, object: nil)
    }

    @objc private func autosaveChanged() {
        SettingsStore.autosave = (autosaveBox.state == .on)
    }
}
