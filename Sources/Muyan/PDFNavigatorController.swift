import AppKit

/// Floating thumbnail navigator for PDF decks (SlidePilot-style page strip).
/// Mirrors the current page and jumps the main presentation when a page is clicked.
@MainActor
final class PDFNavigatorController: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    weak var editor: EditorWindowController?

    private let panel: NSPanel
    private let table = NSTableView()
    private let scroll = NSScrollView()
    private var pageCount = 0
    private var syncingSelection = false

    init(editor: EditorWindowController) {
        self.editor = editor
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 224, height: 540),
                        styleMask: [.titled, .closable, .resizable, .utilityWindow],
                        backing: .buffered, defer: false)
        panel.title = L10n.t("PDF 页面缩略图", "PDF Page Thumbnails")
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.minSize = NSSize(width: 196, height: 280)
        panel.center()

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("page"))
        col.resizingMask = .autoresizingMask
        table.addTableColumn(col)
        table.headerView = nil
        table.rowHeight = 116
        table.intercellSpacing = NSSize(width: 0, height: 6)
        table.selectionHighlightStyle = .regular
        table.allowsEmptySelection = false

        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.drawsBackground = false
        scroll.borderType = .noBorder
        panel.contentView = scroll
        super.init()
        table.dataSource = self
        table.delegate = self
    }

    var isVisible: Bool { panel.isVisible }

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

    func hide() { panel.orderOut(nil) }

    func refresh() {
        if let doc = AppModel.shared.document, let pdf = doc.pdfDeck {
            pageCount = pdf.pageCount
        } else {
            pageCount = 0
        }
        table.reloadData()
        if pageCount > 0 {
            updateSelection(editor?.currentPreviewSlideIndex ?? 0)
        }
    }

    func updateSelection(_ index: Int) {
        guard pageCount > 0 else { return }
        let row = min(max(0, index), pageCount - 1)
        guard table.selectedRow != row else { return }
        syncingSelection = true
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
        syncingSelection = false
    }

    func numberOfRows(in tableView: NSTableView) -> Int { pageCount }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let id = NSUserInterfaceItemIdentifier("pdfPageCell")
        let cell = (tableView.makeView(withIdentifier: id, owner: self) as? PDFThumbCell) ?? {
            let c = PDFThumbCell()
            c.identifier = id
            return c
        }()
        let pdf = AppModel.shared.document?.pdfDeck
        let note = (pdf?.notesByPage["\(row)"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        cell.configure(index: row, image: pdf?.pageImage(at: row), hasNote: !note.isEmpty)
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !syncingSelection, table.clickedRow >= 0 else { return }
        let row = table.selectedRow
        guard row >= 0, row < pageCount else { return }
        editor?.jumpPresentationToPage(row)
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
        label.stringValue = L10n.t("第 \(index + 1) 页", "Page \(index + 1)") + note
        label.textColor = hasNote ? .systemTeal : .secondaryLabelColor
    }
}
