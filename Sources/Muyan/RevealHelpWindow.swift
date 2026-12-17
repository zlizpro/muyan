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
        detailLabel.stringValue = e.detail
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
        let rows: [(String, String, String, String, String)] = [
            ("layout", "center", "布局 Layout", "文字说明：布局名", "layout: center"),
            ("transition", "slide", "换页 Transition", "文字说明：换页动画", "transition: slide"),
            ("visibility", "uncounted", "可见性 Visibility", "hidden 隐藏 / uncounted 不计入总页数", "visibility: uncounted"),
            ("paginate", "skip", "页码 Paginate", "本页显示或隐藏页码", "paginate: skip"),
            ("list", "steps", "列表 List", "列表是否逐条出现", "list: steps"),
            ("autoScaling", "true", "自动缩放 Auto scaling", "内容溢出时自动缩放", "autoScaling: true"),
            ("autoAnimate", "true", "自动动画 Auto animate", "同 id 元素自动补间", "autoAnimate: true"),
            ("notes", "\"演讲者备注\"", "演讲者备注 Notes", "本页备注", "notes: \"演讲者备注\""),
        ]
        let deckRows: [(String, String, String, String, String)] = [
            ("size", "16:9", "文档画幅 Size", "写入 muyan.size 画幅", "size: \"16:9\""),
            ("theme", "league", "文档主题 Theme", "写入 muyan.theme", "theme: league"),
            ("transition", "slide", "全局换页 Transition", "写入 muyan.transition", "transition: slide"),
            ("arrowMode", "split", "方向键模式 Arrow mode", "写入 muyan.arrowMode", "arrowMode: split"),
            ("codeTheme", "monokai", "代码高亮主题 Code theme", "写入 muyan.codeTheme", "codeTheme: monokai"),
        ]
        let bgRows: [(String, String, String, String)] = [
            ("gradient", "渐变背景 Gradient background", "嵌套 background.gradient", "background:\n  gradient: \"linear-gradient(135deg, #0f172a, #1e3a8a)\""),
            ("color", "纯色背景 Solid color background", "background 简写颜色", "background: \"#111827\""),
            ("image", "图片背景 Image background", "嵌套 background.image/size", "background:\n  image: ./assets/bg.jpg\n  size: cover"),
        ]
        var out = rows.map { key, value, title, detail, line in
            RevealEntry(id: "muyan:\(key)=\(value)", category: cat,
                        title: L10n.t(title, title),
                        detail: detail,
                        snippet: "```muyan\n\(line)\n```")
        }
        out += bgRows.map { kind, title, detail, line in
            RevealEntry(id: "muyanbg:\(kind)", category: cat,
                        title: L10n.t(title, title),
                        detail: detail,
                        snippet: "```muyan\n\(line)\n```")
        }
        out += deckRows.map { key, value, title, detail, line in
            RevealEntry(id: "muyandeck:\(key)=\(value)", category: cat,
                        title: L10n.t(title, title),
                        detail: detail,
                        snippet: "---\nmuyan:\n  version: 1\n  \(line)\n---")
        }
        return out
    }

    @objc private func insertSelected() {
        guard let e = currentEntry() else { return }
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
