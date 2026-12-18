import AppKit
import Foundation

/// Help → "Reveal 速查表…" (⌘/): browse every Reveal feature Muyan supports,
/// search by keyword, preview the exact syntax and insert it at the caret.
@MainActor
final class RevealHelpWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    private let searchField = NSSearchField()
    private let categoryPopup = NSPopUpButton()
    private let table = NSTableView()
    private let preview = NSTextView()
    private let detailLabel = NSTextField(labelWithString: "")
    private let insertButton = NSButton(title: "", target: nil, action: nil)
    private let categoryList: [String] = {
        var list = RevealCatalog.categories.map { cat -> String in
            cat == L10n.t("兼容语法（Marp）", "Compatibility (Marp)") ? L10n.t("兼容语法", "Compatibility") : cat
        }
        list.append(L10n.t("Muyan 原生", "Muyan Native"))
        list.append(L10n.t("默认差异", "Defaults"))
        return list
    }()
    private var allEntries: [RevealEntry] = RevealCatalog.entries + RevealHelpWindowController.muyanEntries
    private var rows: [RevealEntry] = []

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 780, height: 560),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered, defer: false)
        window.title = L10n.t("Reveal 速查表", "Reveal Cheat Sheet")
        window.minSize = NSSize(width: 620, height: 440)
        window.center()
        window.level = .floating
        window.hidesOnDeactivate = false
        super.init(window: window)
        rows = allEntries

        let root = NSView()
        window.contentView = root

        searchField.placeholderString = L10n.t("搜索功能，例如：动画、背景、公式…", "Search features, e.g. fragment, background, math…")
        searchField.delegate = self
        searchField.controlSize = .large
        searchField.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(searchField)

        categoryPopup.addItems(withTitles: categoryList)
        categoryPopup.target = self
        categoryPopup.action = #selector(filterChanged)
        categoryPopup.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(categoryPopup)

        let colTitle = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("title"))
        colTitle.title = L10n.t("功能", "Feature")
        colTitle.width = 230
        let colSyntax = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("syntax"))
        colSyntax.title = L10n.t("写法", "Syntax")
        colSyntax.width = 470
        table.addTableColumn(colTitle)
        table.addTableColumn(colSyntax)
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 26
        table.usesAlternatingRowBackgroundColors = true
        table.target = self
        table.doubleAction = #selector(insertSelected)
        table.translatesAutoresizingMaskIntoConstraints = false

        let tableScroll = NSScrollView()
        tableScroll.documentView = table
        tableScroll.hasVerticalScroller = true
        tableScroll.borderType = .bezelBorder
        tableScroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(tableScroll)

        detailLabel.font = .systemFont(ofSize: 12)
        detailLabel.textColor = .secondaryLabelColor
        detailLabel.lineBreakMode = .byWordWrapping
        detailLabel.maximumNumberOfLines = 2
        detailLabel.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(detailLabel)

        preview.isEditable = false
        preview.isSelectable = true
        preview.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        preview.textColor = .labelColor
        preview.backgroundColor = .textBackgroundColor
        preview.textContainerInset = NSSize(width: 8, height: 8)
        preview.autoresizingMask = [.width]
        let previewScroll = NSScrollView()
        previewScroll.documentView = preview
        previewScroll.hasVerticalScroller = true
        previewScroll.borderType = .bezelBorder
        previewScroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(previewScroll)

        insertButton.title = L10n.t("插入到编辑器", "Insert into Editor")
        insertButton.bezelStyle = .rounded
        insertButton.controlSize = .large
        insertButton.keyEquivalent = "\r"
        insertButton.target = self
        insertButton.action = #selector(insertSelected)
        insertButton.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(insertButton)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: root.topAnchor, constant: 14),
            searchField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            categoryPopup.leadingAnchor.constraint(equalTo: searchField.trailingAnchor, constant: 8),
            categoryPopup.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            categoryPopup.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            categoryPopup.widthAnchor.constraint(equalToConstant: 170),
            tableScroll.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 10),
            tableScroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            tableScroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            tableScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 180),
            detailLabel.topAnchor.constraint(equalTo: tableScroll.bottomAnchor, constant: 8),
            detailLabel.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            detailLabel.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            previewScroll.topAnchor.constraint(equalTo: detailLabel.bottomAnchor, constant: 6),
            previewScroll.leadingAnchor.constraint(equalTo: tableScroll.leadingAnchor),
            previewScroll.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            previewScroll.heightAnchor.constraint(equalToConstant: 96),
            insertButton.topAnchor.constraint(equalTo: previewScroll.bottomAnchor, constant: 10),
            insertButton.trailingAnchor.constraint(equalTo: tableScroll.trailingAnchor),
            insertButton.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12),
        ])
        table.reloadData()
        if !rows.isEmpty {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            updatePreview()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(searchField)
    }

    func controlTextDidChange(_ obj: Notification) { filterChanged() }

    @objc private func filterChanged() {
        let q = searchField.stringValue.trimmingCharacters(in: .whitespaces).lowercased()
        let categoryIndex = categoryPopup.indexOfSelectedItem
        let category = categoryIndex > 0 && categoryIndex < categoryList.count
            ? categoryList[categoryIndex] : nil
        let compatCategory = L10n.t("兼容语法", "Compatibility")
        rows = allEntries.filter { e in
            if let c = category {
                if c == compatCategory { return e.legacy }
                if e.category != c { return false }
            }
            else if e.legacy { return false } // "All" shows canonical entries; compatibility has its own category
            if q.isEmpty { return true }
            if q.isEmpty { return true }
            return e.title.lowercased().contains(q) || e.detail.lowercased().contains(q)
                || e.snippet.lowercased().contains(q) || e.category.lowercased().contains(q)
        }
        table.reloadData()
        if rows.isEmpty {
            detailLabel.stringValue = L10n.t("没有匹配的功能", "No matching feature")
            preview.string = ""
        } else {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
            updatePreview()
        }
    }

    private func currentEntry() -> RevealEntry? {
        let r = table.selectedRow
        return rows.indices.contains(r) ? rows[r] : nil
    }

    private func updatePreview() {
        guard let e = currentEntry() else { return }
        if e.legacy {
            detailLabel.stringValue = L10n.t("兼容写法 · 只读参考（不再插入）",
                                             "Compatibility · read-only reference (no insert)") + " · " + e.detail
            insertButton.isEnabled = false
            insertButton.title = L10n.t("兼容写法仅作参考", "Read-only compatibility")
        } else {
            detailLabel.stringValue = e.detail
            insertButton.isEnabled = true
            insertButton.title = L10n.t("插入到编辑器", "Insert into Editor")
        }
        preview.string = RevealCatalog.prepared(e).text
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard rows.indices.contains(row), let col = tableColumn else { return nil }
        let id = NSUserInterfaceItemIdentifier("rev-\(col.identifier.rawValue)")
        let cell: NSTextField
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTextField {
            cell = reused
        } else {
            cell = NSTextField(labelWithString: "")
            cell.identifier = id
            cell.lineBreakMode = .byTruncatingTail
        }
        let e = rows[row]
        if col.identifier.rawValue == "title" {
            cell.stringValue = "\(e.category) · \(e.title)"
            cell.font = .systemFont(ofSize: 12, weight: .medium)
            cell.textColor = .labelColor
        } else {
            let oneLine = e.snippet.replacingOccurrences(of: "\n", with: " ⏎ ")
            cell.stringValue = oneLine
            cell.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
            cell.textColor = .secondaryLabelColor
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updatePreview()
    }

    static var muyanEntries: [RevealEntry] {
        let cat = L10n.t("Muyan 原生", "Muyan Native")
        let notePlaceholder = L10n.t("演讲者备注", "Speaker note")
        let rows: [(String, String, String, String, String, String, String)] = [
            ("layout", "center", "布局 Layout", "Layout", "布局名", "Layout name", "layout: center"),
            ("transition", "slide", "换页 Transition", "Transition", "换页动画", "Slide transition", "transition: slide"),
            ("visibility", "uncounted", "可见性 Visibility", "Visibility", "hidden 隐藏 / uncounted 不计入总页数", "hidden hides / uncounted skips total", "visibility: uncounted"),
            ("paginate", "skip", "页码 Paginate", "Paginate", "本页显示或隐藏页码", "Show or hide page number on this slide", "paginate: skip"),
            ("list", "steps", "列表 List", "List", "列表是否逐条出现", "Reveal list items step by step", "list: steps"),
            ("autoScaling", "true", "自动缩放 Auto scaling", "Auto scaling", "内容溢出时自动缩放", "Fit overflowing content automatically", "autoScaling: true"),
            ("autoAnimate", "true", "自动动画 Auto animate", "Auto animate", "同 id 元素自动补间", "Morph elements with the same id", "autoAnimate: true"),
            ("notes", "\"\(notePlaceholder)\"", "演讲者备注 Notes", "Speaker notes", "本页备注", "Speaker notes for this slide", "notes: \"\(notePlaceholder)\""),
        ]
        let deckRows: [(String, String, String, String, String, String, String)] = [
            ("size", "16:9", "文档画幅 Size", "Deck size", "写入 muyan.size 画幅", "Set muyan.size", "size: \"16:9\""),
            ("theme", "league", "文档主题 Theme", "Deck theme", "写入 muyan.theme", "Set muyan.theme", "theme: league"),
            ("transition", "slide", "全局换页 Transition", "Deck transition", "写入 muyan.transition", "Set muyan.transition", "transition: slide"),
            ("arrowMode", "split", "方向键模式 Arrow mode", "Arrow mode", "写入 muyan.arrowMode", "Set muyan.arrowMode", "arrowMode: split"),
            ("codeTheme", "monokai", "代码高亮主题 Code theme", "Code theme", "写入 muyan.codeTheme", "Set muyan.codeTheme", "codeTheme: monokai"),
        ]
        let bgRows: [(String, String, String, String, String, String)] = [
            ("gradient", "渐变背景 Gradient background", "Gradient background", "嵌套 background.gradient", "Nested background.gradient", "background:\n  gradient: \"linear-gradient(135deg, #0f172a, #1e3a8a)\""),
            ("color", "纯色背景 Solid color background", "Solid color background", "background 简写颜色", "background shorthand color", "background: \"#111827\""),
            ("image", "图片背景 Image background", "Image background", "嵌套 background.image/size", "Nested background.image/size", "background:\n  image: ./assets/bg.jpg\n  size: cover"),
        ]
        var out = rows.map { key, value, zhTitle, enTitle, zhDetail, enDetail, line in
            RevealEntry(id: "muyan:\(key)=\(value)", category: cat,
                        title: L10n.t(zhTitle, enTitle),
                        detail: L10n.t(zhDetail, enDetail),
                        snippet: "```muyan\n\(line)\n```")
        }
        out += bgRows.map { kind, zhTitle, enTitle, zhDetail, enDetail, line in
            RevealEntry(id: "muyanbg:\(kind)", category: cat,
                        title: L10n.t(zhTitle, enTitle),
                        detail: L10n.t(zhDetail, enDetail),
                        snippet: "```muyan\n\(line)\n```")
        }
        out += deckRows.map { key, value, zhTitle, enTitle, zhDetail, enDetail, line in
            RevealEntry(id: "muyandeck:\(key)=\(value)", category: cat,
                        title: L10n.t(zhTitle, enTitle),
                        detail: L10n.t(zhDetail, enDetail),
                        snippet: "---\nmuyan:\n  version: 1\n  \(line)\n---")
        }
        let defaultsCat = L10n.t("默认差异", "Defaults")
        let diffRows: [(String, String, String, String, String, String)] = [
            ("canvas", "默认画布 1280×720", "Default canvas 1280×720",
             "幕演默认 width 1280 / height 720 / margin 0.06，并自动等比缩放适配窗口；Reveal 默认 960×700 / margin 0.04",
             "Muyan defaults to 1280×720 with margin 0.06 and scales to fit; Reveal defaults to 960×700 with margin 0.04",
             "---\nwidth: 1280\nheight: 720\n---"),
            ("bgtransition", "背景切换默认 none", "Background transition default: none",
             "Reveal 默认 fade；幕演默认 none，可显式写 backgroundTransition: fade",
             "Reveal defaults to fade; Muyan defaults to none. Set backgroundTransition: fade explicitly",
             "---\nbackgroundTransition: fade\n---"),
            ("controls", "控制条由幕演接管", "Controls are handled by Muyan",
             "幕演默认 controls: false（Reveal 默认 true），演示控制由幕演 HUD 提供；需要 Reveal 自带控制条可在 advanced.controls 设 true",
             "Muyan defaults controls:false (Reveal: true); playback UI is provided by Muyan's HUD. Set advanced.controls: true to restore Reveal controls",
             "<!-- controls 由幕演 HUD 接管 -->"),
            ("hidden", "编辑预览保留隐藏页", "Hidden slides stay in edit preview",
             "桥接层固定 showHiddenSlides: true（Reveal 默认 false），方便编辑 hidden 页；导出行为另行处理",
             "The bridge forces showHiddenSlides:true (Reveal default false) so hidden slides remain editable; export handling is separate",
             "<!-- showHiddenSlides 固定 true（编辑预览） -->"),
            ("origin", "参数来源标签", "Parameter origin labels",
             "补全列表会标注「Reveal 原生」或「幕演扩展」；幕演扩展包括 size、arrowMode、autoScaling、codeTheme、layout、::: col 等",
             "Completion items are tagged Reveal native or Muyan extension (size, arrowMode, autoScaling, codeTheme, layout, ::: col, ...)",
             "<!-- 补全里可看 Reveal 原生 / 幕演扩展 -->"),
        ]
        out += diffRows.map { id, zhTitle, enTitle, zhDetail, enDetail, snippet in
            RevealEntry(id: "defaultdiff:\(id)", category: defaultsCat,
                        title: L10n.t(zhTitle, enTitle),
                        detail: L10n.t(zhDetail, enDetail),
                        snippet: snippet)
        }
        return out
    }

    @objc private func insertSelected() {
        guard let e = currentEntry() else { return }
        guard !e.legacy else { NSSound.beep(); return }
        if e.id.hasPrefix("muyanbg:") {
            AppModel.shared.editorWindow?.insertOrUpdateMuyanBackground(kind: String(e.id.dropFirst("muyanbg:".count)))
        } else if e.id.hasPrefix("muyandeck:"), let eq = e.id.firstIndex(of: "=") {
            let key = String(e.id[e.id.index(e.id.startIndex, offsetBy: "muyandeck:".count)..<eq])
            let value = String(e.id[e.id.index(after: eq)...])
            AppModel.shared.editorWindow?.insertOrUpdateMuyanDeckDirective(key: key, value: value)
        } else if e.id.hasPrefix("muyan:"), let eq = e.id.firstIndex(of: "=") {
            let key = String(e.id[e.id.index(e.id.startIndex, offsetBy: 6)..<eq])
            let value = String(e.id[e.id.index(after: eq)...])
            AppModel.shared.editorWindow?.insertOrUpdateMuyanDirective(key: key, value: value)
        } else {
            AppModel.shared.editorWindow?.insertRevealSnippet(e.id)
        }
        AppModel.shared.showEditorWindow()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            window?.orderOut(nil)
        } else {
            super.keyDown(with: event)
        }
    }
}
