import AppKit

/// Floating thumbnail navigator for PDF decks (SlidePilot-style page strip).
/// Mirrors the current page and jumps the main presentation when a page is clicked.
/// Also hosts full-text PDF search results.
@MainActor
final class PDFNavigatorController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    weak var editor: EditorWindowController?

    private let panel: NSPanel
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private let searchField = NSSearchField()
    private let nextButton = NSButton(title: "", target: nil, action: nil)
    private let statusLabel = NSTextField(labelWithString: "")
    private var pageCount = 0
    private var syncingSelection = false
    private var query = ""
    private var hits: [PDFDeck.SearchHit] = []
    private var currentHitIndex = 0
    private var lastPath: String?

    init(editor: EditorWindowController) {
        self.editor = editor
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 236, height: 580),
                        styleMask: [.titled, .closable, .resizable, .utilityWindow],
                        backing: .buffered, defer: false)
        panel.title = L10n.t("PDF 页面缩略图", "PDF Page Thumbnails")
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 208, height: 320)
        panel.center()

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("page"))
        col.resizingMask = .autoresizingMask
        table.addTableColumn(col)
        table.headerView = nil
        table.rowHeight = 116
        table.intercellSpacing = NSSize(width: 0, height: 6)
        table.selectionHighlightStyle = .regular
        table.allowsEmptySelection = true

        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder

        searchField.placeholderString = L10n.t("搜索 PDF 文本…", "Search PDF text…")
        searchField.sendsSearchStringImmediately = true
        searchField.sendsWholeSearchString = false
        searchField.font = .systemFont(ofSize: 12)
        searchField.translatesAutoresizingMaskIntoConstraints = false
        nextButton.title = L10n.t("下一个", "Next")
        nextButton.bezelStyle = .rounded
        nextButton.controlSize = .small
        nextButton.font = .systemFont(ofSize: 11)
        nextButton.translatesAutoresizingMaskIntoConstraints = false
        nextButton.isEnabled = false
        statusLabel.font = .systemFont(ofSize: 10.5)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.lineBreakMode = .byTruncatingTail
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let container = NSView()
        container.addSubview(searchField)
        container.addSubview(nextButton)
        container.addSubview(statusLabel)
        container.addSubview(scroll)
        panel.contentView = container
        super.init()

        searchField.target = self
        searchField.action = #selector(searchChanged)
        nextButton.target = self
        nextButton.action = #selector(nextHitPressed)
        table.dataSource = self
        table.delegate = self
        NSLayoutConstraint.activate([
            searchField.topAnchor.constraint(equalTo: container.topAnchor, constant: 8),
            searchField.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 8),
            nextButton.leadingAnchor.constraint(equalTo: searchField.trailingAnchor, constant: 4),
            nextButton.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            nextButton.centerYAnchor.constraint(equalTo: searchField.centerYAnchor),
            nextButton.widthAnchor.constraint(equalToConstant: 50),
            statusLabel.topAnchor.constraint(equalTo: searchField.bottomAnchor, constant: 4),
            statusLabel.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 10),
            statusLabel.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -8),
            scroll.topAnchor.constraint(equalTo: statusLabel.bottomAnchor, constant: 4),
            scroll.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        refreshLocalized()
    }

    private func refreshLocalized() {
        panel.title = L10n.t("PDF 页面缩略图", "PDF Page Thumbnails")
        searchField.placeholderString = L10n.t("搜索 PDF 文本…", "Search PDF text…")
        nextButton.title = L10n.t("下一个", "Next")
        statusLabel.stringValue = L10n.t("共 \(pageCount) 页", "\(pageCount) pages")
    }

    var isVisible: Bool { panel.isVisible }
    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var rowCount: Int { isSearching ? hits.count : pageCount }

    var debugInfo: String {
        "visible=\(panel.isVisible) rows=\(table.numberOfRows) sel=\(table.selectedRow)"
    }

    func toggle() {
        if panel.isVisible { panel.orderOut(nil) } else { show() }
    }

    func show() {
        refresh()
        panel.orderFront(nil)
    }

    func showSearch() {
        show()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(searchField)
    }

    func hide() {
        editor?.clearPDFSearchHighlights()
        panel.orderOut(nil)
    }

    func refresh() {
        let doc = AppModel.shared.document
        let path = doc?.fileURL.path
        if path != lastPath {
            lastPath = path
            query = ""
            searchField.stringValue = ""
            currentHitIndex = 0
        }
        if let pdf = doc?.pdfDeck {
            pageCount = pdf.pageCount
            hits = isSearching ? pdf.search(query) : []
        } else {
            pageCount = 0
            hits = []
        }
        nextButton.isEnabled = isSearching && !hits.isEmpty
        if isSearching {
            statusLabel.stringValue = hits.isEmpty
                ? L10n.t("没有匹配结果", "No matches")
                : L10n.t("\(hits.count) 个结果 · 第 \(min(currentHitIndex + 1, hits.count))/\(hits.count) 个",
                         "\(hits.count) results · \(min(currentHitIndex + 1, hits.count))/\(hits.count)")
        } else {
            statusLabel.stringValue = L10n.t("共 \(pageCount) 页", "\(pageCount) pages")
        }
        table.reloadData()
        if !isSearching && pageCount > 0 {
            updateSelection(editor?.currentPreviewSlideIndex ?? 0)
        } else if isSearching, !hits.isEmpty, table.selectedRow != currentHitIndex {
            syncingSelection = true
            table.selectRowIndexes(IndexSet(integer: min(currentHitIndex, hits.count - 1)), byExtendingSelection: false)
            table.scrollRowToVisible(min(currentHitIndex, hits.count - 1))
            syncingSelection = false
        }
    }

    @objc private func searchChanged() {
        editor?.clearPDFSearchHighlights()
        let isReturn = NSApp.currentEvent?.type == .keyDown
            && (NSApp.currentEvent?.keyCode == 36 || NSApp.currentEvent?.keyCode == 76)
        query = searchField.stringValue
        currentHitIndex = 0
        refresh()
        if isReturn, !hits.isEmpty {
            jump(toHit: 0)
        }
    }

    @objc private func nextHitPressed() {
        guard !hits.isEmpty else { return }
        let next = (currentHitIndex + 1) % hits.count
        jump(toHit: next)
    }

    private func jump(toHit index: Int) {
        guard hits.indices.contains(index) else { return }
        currentHitIndex = index
        refresh()
        editor?.jumpToPDFSearchHit(pageIndex: hits[index].pageIndex, range: hits[index].range)
    }

    func updateSelection(_ index: Int) {
        guard rowCount > 0 else { return }
        let row: Int
        if isSearching {
            guard let match = hits.firstIndex(where: { $0.pageIndex == index }) else { return }
            row = match
        } else {
            row = min(max(0, index), rowCount - 1)
        }
        guard table.selectedRow != row else { return }
        syncingSelection = true
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
        syncingSelection = false
    }

    func numberOfRows(in tableView: NSTableView) -> Int { rowCount }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("pdfPageCell")
        let cell = (tableView.makeView(withIdentifier: id, owner: self) as? PDFThumbCell) ?? {
            let c = PDFThumbCell()
            c.identifier = id
            return c
        }()
        let pdf = AppModel.shared.document?.pdfDeck
        if isSearching {
            guard hits.indices.contains(row) else { return cell }
            let hit = hits[row]
            cell.configureResult(pageIndex: hit.pageIndex, snippet: hit.snippet, image: pdf?.pageImage(at: hit.pageIndex))
        } else {
            let note = (pdf?.notesByPage["\(row)"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let embedded = pdf?.embeddedNotes(at: row) ?? ""
            cell.configure(index: row, image: pdf?.pageImage(at: row), hasNote: !note.isEmpty || !embedded.isEmpty)
        }
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !syncingSelection, table.clickedRow >= 0 else { return }
        let row = table.selectedRow
        guard row >= 0, row < rowCount else { return }
        if isSearching {
            jump(toHit: row)
        } else {
            editor?.clearPDFSearchHighlights()
            editor?.jumpPresentationToPage(row)
        }
    }

    // MARK: - probe helpers

    func debugSearch(_ text: String) -> String {
        searchField.stringValue = text
        query = text
        currentHitIndex = 0
        refresh()
        return "rows=\(rowCount) hits=\(hits.count) first=\(hits.first?.pageIndex ?? -1) status=[\(statusLabel.stringValue)]"
    }

    func debugNextHit() {
        nextHitPressed()
    }
}

@MainActor
final class PDFThumbCell: NSTableCellView {
    private let thumbView = NSImageView()
    private let label = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        thumbView.imageScaling = .scaleProportionallyUpOrDown
        thumbView.wantsLayer = true
        thumbView.layer?.backgroundColor = NSColor.black.cgColor
        thumbView.layer?.cornerRadius = 4
        thumbView.layer?.masksToBounds = true
        thumbView.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 11)
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(thumbView)
        addSubview(label)
        NSLayoutConstraint.activate([
            thumbView.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            thumbView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            thumbView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            thumbView.heightAnchor.constraint(equalToConstant: 92),
            label.topAnchor.constraint(equalTo: thumbView.bottomAnchor, constant: 2),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func configure(index: Int, image: NSImage?, hasNote: Bool) {
        thumbView.image = image
        let note = hasNote ? "  ●" : ""
        label.maximumNumberOfLines = 1
        label.stringValue = L10n.t("第 \(index + 1) 页", "Page \(index + 1)") + note
        label.textColor = hasNote ? .systemTeal : .secondaryLabelColor
    }

    func configureResult(pageIndex: Int, snippet: String, image: NSImage?) {
        thumbView.image = image
        label.maximumNumberOfLines = 2
        label.stringValue = L10n.t("第 \(pageIndex + 1) 页 · \(snippet)", "Page \(pageIndex + 1) · \(snippet)")
        label.textColor = .labelColor
    }
}
