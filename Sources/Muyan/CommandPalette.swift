import AppKit

/// Visible command palette (searchable actions). It reuses the existing slash
/// menu actions instead of duplicating document logic.
@MainActor
final class CommandPaletteController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    struct Entry {
        let title: String
        let detail: String
        var keywords: [String] = []
        let run: () -> Void
    }

    private let searchField = NSSearchField()
    private let table = NSTableView()
    private var allEntries: [Entry] = []
    private var rows: [Entry] = []

    init(entries: [Entry]) {
        allEntries = entries
        rows = entries
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 560, height: 380),
                            styleMask: [.titled, .closable, .utilityWindow, .resizable],
                            backing: .buffered, defer: false)
        panel.title = L10n.t("命令", "Commands")
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.center()
        super.init(window: panel)

        let root = NSView()
        panel.contentView = root

        searchField.placeholderString = L10n.t("输入命令，例如：两栏、隐藏、淡入、深蓝、备注…",
                                               "Type a command, e.g. two columns, hide, fade, navy, notes…")
        searchField.delegate = self
        searchField.controlSize = .large
        searchField.font = .systemFont(ofSize: 14)
        searchField.target = self
        searchField.action = #selector(acceptSelected)
        searchField.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(searchField)

        let titleCol = NSTableColumn(identifier: .init("title"))
        titleCol.title = L10n.t("命令", "Command")
        titleCol.width = 300
        let detailCol = NSTableColumn(identifier: .init("detail"))
        detailCol.title = L10n.t("范围", "Scope")
        detailCol.width = 200
        table.addTableColumn(titleCol)
        table.addTableColumn(detailCol)
        table.headerView = nil
        table.rowHeight = 28
        table.usesAlternatingRowBackgroundColors = true
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.doubleAction = #selector(acceptSelected)
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(scroll)

        let hint = NSTextField(labelWithString: L10n.t("↑↓ 选择 · Enter 执行 · Esc 关闭",
                                                       "↑↓ select · Enter run · Esc close"))
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor
        hint.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(hint)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: root.topAnchor, constant: 14),
            searchField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            searchField.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            scroll.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: hint.topAnchor, constant: -8),
            hint.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            hint.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -10),
        ])
        applyFilter("")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(searchField)
    }

    func focusSearch() {
        window?.makeFirstResponder(searchField)
    }

    func update(entries: [Entry]) {
        allEntries = entries
        applyFilter(searchField.stringValue)
    }

    nonisolated static func filter(_ entries: [Entry], query: String) -> [Entry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return entries }
        let terms = q.split(separator: " ").map(String.init)
        return entries.filter { e in
            let hay = ([e.title, e.detail] + e.keywords).joined(separator: " ").lowercased()
            return terms.allSatisfy { hay.contains($0) }
        }
    }

    private func applyFilter(_ query: String) {
        rows = Self.filter(allEntries, query: query)
        table.reloadData()
        if rows.isEmpty {
            table.deselectAll(nil)
        } else {
            table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false)
        }
    }

    func controlTextDidChange(_ obj: Notification) {
        applyFilter(searchField.stringValue)
    }

    @objc private func acceptSelected() {
        let row = table.selectedRow >= 0 ? table.selectedRow : 0
        guard rows.indices.contains(row) else { return }
        let entry = rows[row]
        close()
        entry.run()
    }

    override func cancelOperation(_ sender: Any?) {
        close()
    }

    // MARK: table

    func numberOfRows(in tableView: NSTableView) -> Int { rows.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard rows.indices.contains(row), let col = tableColumn else { return nil }
        let id = NSUserInterfaceItemIdentifier("cmd-\(col.identifier.rawValue)")
        let cell: NSTextField
        if let reuse = tableView.makeView(withIdentifier: id, owner: nil) as? NSTextField {
            cell = reuse
        } else {
            cell = NSTextField(labelWithString: "")
            cell.identifier = id
            cell.lineBreakMode = .byTruncatingTail
        }
        let e = rows[row]
        if col.identifier.rawValue == "title" {
            cell.stringValue = e.title
            cell.font = .systemFont(ofSize: 12, weight: .medium)
            cell.textColor = .labelColor
        } else {
            cell.stringValue = e.detail
            cell.font = .systemFont(ofSize: 11)
            cell.textColor = .secondaryLabelColor
        }
        return cell
    }
}
