import AppKit
import Foundation

/// Full-text search across every .md deck in the current library folder.
/// Results show `file:line` and the matching line; clicking opens the deck
/// and jumps the editor to that line (and its slide).
@MainActor
final class LibrarySearchWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    struct Hit {
        let path: String
        let line: Int
        let snippet: String
    }

    private let searchField = NSSearchField()
    private let table = NSTableView()
    private let status = NSTextField(labelWithString: "")
    private var hits: [Hit] = []
    private var task: Task<Void, Never>?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 460),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered, defer: false)
        window.title = L10n.t("搜索幻灯片", "Search Slides")
        window.minSize = NSSize(width: 420, height: 260)
        window.center()
        super.init(window: window)

        let root = NSView()
        window.contentView = root

        searchField.placeholderString = L10n.t("搜索演示库中所有 Markdown 文件…", "Search all Markdown decks in the library…")
        searchField.controlSize = .large
        searchField.font = .systemFont(ofSize: 14)
        searchField.delegate = self
        searchField.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(searchField)

        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        status.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(status)

        let colFile = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("file"))
        colFile.title = L10n.t("文件 / 行", "File / Line")
        colFile.width = 190
        let colText = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("text"))
        colText.title = L10n.t("内容", "Match")
        colText.width = 380
        table.addTableColumn(colFile)
        table.addTableColumn(colText)
        table.dataSource = self
        table.delegate = self
        table.rowHeight = 24
        table.usesAlternatingRowBackgroundColors = true
        table.allowsMultipleSelection = false
        table.doubleAction = #selector(openSelected)
        table.target = self
        table.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(scroll)

        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: root.topAnchor, constant: 14),
            searchField.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            searchField.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            status.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 6),
            status.leadingAnchor.constraint(equalTo: searchField.leadingAnchor),
            status.trailingAnchor.constraint(equalTo: searchField.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: status.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -14),
        ])
        status.stringValue = L10n.t("输入关键词开始搜索；双击或回车打开", "Type to search; double-click or press Enter to open")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(searchField)
    }

    func controlTextDidChange(_ obj: Notification) {
        runSearch(query: searchField.stringValue)
    }

    func getTask() -> Task<Void, Never>? { task }

    func runSearch(query: String) {
        task?.cancel()
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else {
            hits = []
            table.reloadData()
            status.stringValue = L10n.t("输入关键词开始搜索；双击或回车打开", "Type to search; double-click or press Enter to open")
            return
        }
        let root = AppModel.shared.libraryRootURL()
        task = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled else { return }
            let found = await Task.detached(priority: .userInitiated) {
                Self.searchLibrary(root: root, query: q, limit: 200)
            }.value
            guard !Task.isCancelled else { return }
            self?.hits = found
            self?.table.reloadData()
            self?.status.stringValue = found.isEmpty
                ? L10n.t("没有找到匹配项", "No matches")
                : L10n.t("\(found.count) 条结果（\(root.lastPathComponent)）", "\(found.count) results in \(root.lastPathComponent)")
        }
    }

    nonisolated static func searchLibrary(root: URL, query: String, limit: Int) -> [Hit] {
        var out: [Hit] = []
        let fm = FileManager.default
        guard let en = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey],
                                     options: [.skipsHiddenFiles]) else { return [] }
        for case let url as URL in en {
            if url.hasDirectoryPath { continue }
            guard url.pathExtension.lowercased() == "md" else { continue }
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { continue }
            let lines = text.components(separatedBy: "\n")
            for (i, line) in lines.enumerated() where line.localizedCaseInsensitiveContains(query) {
                var snippet = line.trimmingCharacters(in: .whitespaces)
                if snippet.count > 160 { snippet = String(snippet.prefix(160)) + "…" }
                out.append(Hit(path: url.path, line: i + 1, snippet: snippet))
                if out.count >= limit { return out }
            }
        }
        return out
    }

    func numberOfRows(in tableView: NSTableView) -> Int { hits.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard hits.indices.contains(row), let col = tableColumn else { return nil }
        let id = NSUserInterfaceItemIdentifier("cell-\(col.identifier.rawValue)")
        let cell: NSTextField
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTextField {
            cell = reused
        } else {
            cell = NSTextField(labelWithString: "")
            cell.identifier = id
            cell.lineBreakMode = .byTruncatingTail
            cell.font = .systemFont(ofSize: 12)
        }
        let hit = hits[row]
        if col.identifier.rawValue == "file" {
            let name = (hit.path as NSString).lastPathComponent
            cell.stringValue = "\(name):\(hit.line)"
            cell.textColor = .secondaryLabelColor
        } else {
            cell.stringValue = hit.snippet
            cell.textColor = .labelColor
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        // click selects; opening happens on double-click / Enter
    }

    @objc func openSelected() {
        let row = table.selectedRow >= 0 ? table.selectedRow : (table.clickedRow >= 0 ? table.clickedRow : -1)
        guard hits.indices.contains(row) else { return }
        let hit = hits[row]
        AppModel.shared.openPath(hit.path)
        AppModel.shared.editorWindow?.jumpToDiagnostic(line: hit.line)
        window?.orderOut(nil)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 36 { // Return
            openSelected()
        } else if event.keyCode == 53 {
            window?.orderOut(nil)
        } else {
            super.keyDown(with: event)
        }
    }
}
