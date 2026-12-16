import AppKit
import Foundation

/// Unified search across the current Markdown file, the current deck's slides,
/// or all Markdown decks in the current folder.
struct UnifiedSearchHit {
    let title: String
    let subtitle: String
    let line: Int?
    let slide: Int?
    let path: String?
}

enum UnifiedSearchEngine {
    static func lineHits(in text: String, query: String, limit: Int = 200) -> [UnifiedSearchHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var hits: [UnifiedSearchHit] = []
        let lines = text.components(separatedBy: "\n")
        for (idx, line) in lines.enumerated() {
            guard line.range(of: q, options: [.caseInsensitive]) != nil else { continue }
            hits.append(UnifiedSearchHit(title: L10n.t("第 \(idx + 1) 行", "Line \(idx + 1)"),
                                         subtitle: line.trimmingCharacters(in: .whitespaces),
                                         line: idx + 1, slide: nil, path: nil))
            if hits.count >= limit { break }
        }
        return hits
    }

    static func slideHits(htmls: [String], query: String, limit: Int = 200) -> [UnifiedSearchHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        var hits: [UnifiedSearchHit] = []
        for (i, raw) in htmls.enumerated() {
            let text = raw.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "&nbsp;", with: " ")
                .replacingOccurrences(of: "&amp;", with: "&")
                .replacingOccurrences(of: "&lt;", with: "<")
                .replacingOccurrences(of: "&gt;", with: ">")
            guard let r = text.range(of: q, options: [.caseInsensitive]) else { continue }
            let start = text.index(r.lowerBound, offsetBy: -24, limitedBy: text.startIndex) ?? text.startIndex
            let end = text.index(r.upperBound, offsetBy: 60, limitedBy: text.endIndex) ?? text.endIndex
            let snippet = text[start..<end].replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
            hits.append(UnifiedSearchHit(title: L10n.t("第 \(i + 1) 页", "Slide \(i + 1)"),
                                         subtitle: snippet, line: nil, slide: i, path: nil))
            if hits.count >= limit { break }
        }
        return hits
    }
}

@MainActor
final class UnifiedSearchWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    private let scopePopup = NSPopUpButton()
    private let searchField = NSSearchField()
    private let table = NSTableView()
    private let status = NSTextField(labelWithString: "")
    private var hits: [UnifiedSearchHit] = []
    private weak var editor: EditorWindowController?

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 680, height: 480),
                              styleMask: [.titled, .closable, .resizable],
                              backing: .buffered, defer: false)
        window.title = L10n.t("搜索", "Search")
        window.minSize = NSSize(width: 460, height: 280)
        window.center()
        super.init(window: window)
        let root = NSView()
        window.contentView = root

        scopePopup.addItems(withTitles: [L10n.t("当前文档", "Current Document"), L10n.t("当前演示", "Current Presentation"), L10n.t("当前文件夹（演示库）", "Current Folder (Library)")])
        scopePopup.target = self
        scopePopup.action = #selector(runSearch)
        scopePopup.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(scopePopup)

        searchField.placeholderString = L10n.t("输入搜索内容…", "Search…")
        searchField.controlSize = .large
        searchField.font = .systemFont(ofSize: 14)
        searchField.delegate = self
        searchField.target = self
        searchField.action = #selector(openSelected)
        searchField.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(searchField)

        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        status.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(status)

        let c1 = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("title")); c1.title = L10n.t("位置", "Location"); c1.width = 150
        let c2 = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("text")); c2.title = L10n.t("内容", "Match"); c2.width = 430
        table.addTableColumn(c1); table.addTableColumn(c2)
        table.dataSource = self; table.delegate = self; table.rowHeight = 24
        table.usesAlternatingRowBackgroundColors = true
        table.doubleAction = #selector(openSelected)
        table.target = self
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(scroll)

        NSLayoutConstraint.activate([
            scopePopup.topAnchor.constraint(equalTo: root.topAnchor, constant: 12),
            scopePopup.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            scopePopup.widthAnchor.constraint(equalToConstant: 200),
            searchField.centerYAnchor.constraint(equalTo: scopePopup.centerYAnchor),
            searchField.leadingAnchor.constraint(equalTo: scopePopup.trailingAnchor, constant: 8),
            searchField.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            status.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 6),
            status.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 14),
            status.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -14),
            scroll.topAnchor.constraint(equalTo: status.bottomAnchor, constant: 6),
            scroll.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 12),
            scroll.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -12),
            scroll.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -12)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(searchField)
    }

    func configure(editor: EditorWindowController?, scope: Int) {
        self.editor = editor
        if scope >= 0 && scope < scopePopup.numberOfItems { scopePopup.selectItem(at: scope) }
        runSearch()
    }

    func controlTextDidChange(_ obj: Notification) { runSearch() }

    @objc private func runSearch() {
        let q = searchField.stringValue
        guard let editor else { hits = []; table.reloadData(); return }
        let scope = scopePopup.indexOfSelectedItem
        if editor.currentDocumentIsPDF {
            hits = [UnifiedSearchHit(title: L10n.t("PDF 全文搜索", "PDF full-text search"),
                                     subtitle: L10n.t("点击此处或按回车打开 PDF 搜索面板（含 OCR）", "Click or press Return to open the PDF search panel (with OCR)"),
                                     line: nil, slide: nil, path: nil)]
            status.stringValue = L10n.t("PDF 文档：打开专用 PDF 搜索", "PDF document: opens the dedicated PDF search")
            table.reloadData(); return
        }
        guard !q.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            hits = []; status.stringValue = L10n.t("输入关键词开始搜索", "Type to search"); table.reloadData(); return
        }
        switch scope {
        case 1:
            let deck = MarkdownPipeline.render(text: editor.searchableMarkdownText(), baseURL: AppModel.shared.document?.fileURL)
            hits = UnifiedSearchEngine.slideHits(htmls: deck.slides.map(\.html), query: q)
        case 2:
            hits = []
            if let dir = AppModel.shared.document?.fileURL.deletingLastPathComponent() {
                let fm = FileManager.default
                let files = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
                for f in files.filter({ $0.pathExtension.lowercased() == "md" }).sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                    guard let text = try? String(contentsOf: f, encoding: .utf8) else { continue }
                    let found = UnifiedSearchEngine.lineHits(in: text, query: q, limit: 30)
                    for h in found {
                        hits.append(UnifiedSearchHit(title: "\(f.lastPathComponent) · \(h.title.replacingOccurrences(of: L10n.t("第 ", "Line "), with: L10n.t("第", "L")))".replacingOccurrences(of: L10n.t(" 行", ""), with: ""),
                                                     subtitle: h.subtitle, line: h.line, slide: nil, path: f.path))
                    }
                    if hits.count >= 200 { break }
                }
            }
        default:
            hits = UnifiedSearchEngine.lineHits(in: editor.searchableMarkdownText(), query: q)
        }
        status.stringValue = hits.isEmpty ? L10n.t("没有匹配结果", "No matches") : L10n.t("\(hits.count) 个结果 · 双击或回车打开", "\(hits.count) results · double-click or Return to open")
        table.reloadData()
        if !hits.isEmpty { table.selectRowIndexes(IndexSet(integer: 0), byExtendingSelection: false) }
    }

    @objc private func openSelected() {
        let row = table.selectedRow >= 0 ? table.selectedRow : 0
        guard hits.indices.contains(row), let editor else { return }
        let hit = hits[row]
        if editor.currentDocumentIsPDF {
            window?.close()
            editor.showPDFSearch()
            return
        }
        if let path = hit.path, let line = hit.line {
            window?.close()
            AppModel.shared.openPath(path)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                AppModel.shared.editorWindow?.jumpToDiagnostic(line: line)
            }
            return
        }
        if let slide = hit.slide {
            window?.close()
            editor.jumpToPreviewSlideFromSearch(slide)
            return
        }
        if let line = hit.line {
            editor.jumpToDiagnostic(line: line)
        }
    }

    func numberOfRows(in tableView: NSTableView) -> Int { hits.count }
    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard hits.indices.contains(row) else { return nil }
        let hit = hits[row]
        let isTitle = tableColumn?.identifier.rawValue == "title"
        let cell = NSTextField(labelWithString: isTitle ? hit.title : hit.subtitle)
        cell.lineBreakMode = .byTruncatingTail
        cell.font = isTitle ? .systemFont(ofSize: 12, weight: .medium) : .systemFont(ofSize: 12)
        cell.textColor = isTitle ? .labelColor : .secondaryLabelColor
        return cell
    }
}
