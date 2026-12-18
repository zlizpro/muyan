import AppKit

/// Container view that re-resolves its layer colours whenever the effective
/// appearance changes (day/night), instead of caching CGColors at init.
@MainActor
final class CompletionContainerView: NSView {
    override var wantsUpdateLayer: Bool { true }

    override func updateLayer() {
        layer?.cornerRadius = 10
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        layer?.masksToBounds = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
        layer?.setNeedsDisplay()
    }
}

/// Lightweight, non-activating suggestion list anchored at the editor caret.
/// Used by slash commands, frontmatter completion, code-fence languages and
/// local image/link path completion.
@MainActor
final class CompletionPopup: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    struct Item {
        let title: String
        let detail: String
        let isHeader: Bool
        let action: () -> Void

        init(title: String, detail: String, isHeader: Bool = false, action: @escaping () -> Void) {
            self.title = title
            self.detail = detail
            self.isHeader = isHeader
            self.action = action
        }

        static func header(_ title: String) -> Item {
            Item(title: title, detail: "", isHeader: true, action: {})
        }
    }

    private let panel: NSPanel
    private let container = CompletionContainerView()
    private let scrollView = NSScrollView()
    private let tableView = NSTableView()
    private let emptyLabel = NSTextField(labelWithString: "")
    private var items: [Item] = []
    private(set) var selectedIndex = 0
    private let rowHeight: CGFloat = 28
    private let headerRowHeight: CGFloat = 24
    private let maxVisibleRows = 8
    private let popupWidth: CGFloat = 380

    var isVisible: Bool { panel.isVisible }
    var count: Int { items.count }

    override init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 380, height: 200),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        super.init()
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .transient, .ignoresCycle]

        container.wantsLayer = true
        panel.contentView = container

        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("completion"))
        col.resizingMask = .autoresizingMask
        tableView.addTableColumn(col)
        tableView.headerView = nil
        tableView.rowHeight = rowHeight
        tableView.intercellSpacing = NSSize(width: 0, height: 0)
        tableView.backgroundColor = .clear
        tableView.selectionHighlightStyle = .regular
        tableView.allowsEmptySelection = false
        tableView.allowsMultipleSelection = false
        tableView.style = .plain
        tableView.columnAutoresizingStyle = .uniformColumnAutoresizingStyle
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(rowClicked(_:))

        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(scrollView)
        emptyLabel.font = .systemFont(ofSize: 12)
        emptyLabel.textColor = .secondaryLabelColor
        emptyLabel.alignment = .center
        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.isHidden = true
        container.addSubview(emptyLabel)
        NSLayoutConstraint.activate([
            scrollView.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 4),
            scrollView.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -4),
            scrollView.topAnchor.constraint(equalTo: container.topAnchor, constant: 4),
            scrollView.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -4),
            emptyLabel.centerXAnchor.constraint(equalTo: container.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: container.centerYAnchor),
        ])
    }

    private func syncAppearance() {
        panel.appearance = NSApp.appearance
        container.needsDisplay = true
        container.updateLayer()
    }

    /// Debug: background luminance and title text color for the current theme.
    func debugAppearanceInfo() -> String {
        let dark = panel.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        var bgLum = -1.0
        if let cg = container.layer?.backgroundColor, let c = NSColor(cgColor: cg)?.usingColorSpace(.deviceRGB) {
            bgLum = 0.2126 * Double(c.redComponent) + 0.7152 * Double(c.greenComponent) + 0.0722 * Double(c.blueComponent)
        }
        let cell = tableView.view(atColumn: 0, row: 0, makeIfNecessary: false) as? NSTableCellView
        let tf = cell?.viewWithTag(101) as? NSTextField
        var titleLight = false
        if let c = tf?.textColor?.usingColorSpace(.deviceRGB) {
            let lum = 0.2126 * Double(c.redComponent) + 0.7152 * Double(c.greenComponent) + 0.0722 * Double(c.blueComponent)
            titleLight = lum > 0.5
        }
        return "dark=\(dark) bgLum=\(String(format: "%.2f", bgLum)) titleLight=\(titleLight) visible=\(panel.isVisible)"
    }

    func show(items: [Item], near caretScreenRect: NSRect, selected: Int = 0) {
        self.items = items
        syncAppearance()
        tableView.reloadData()
        guard !items.isEmpty else { hide(); return }
        selectedIndex = nearestSelectable(to: min(max(0, selected), items.count - 1))
        tableView.selectRowIndexes(IndexSet(integer: selectedIndex), byExtendingSelection: false)
        let height = popupHeight()
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSPoint(x: caretScreenRect.minX, y: caretScreenRect.midY)) })
            ?? NSScreen.main
        var x = caretScreenRect.minX
        var y = caretScreenRect.minY - height - 4
        if let vf = screen?.visibleFrame {
            if y < vf.minY + 4 { y = caretScreenRect.maxY + 4 }
            x = max(vf.minX + 4, min(x, vf.maxX - popupWidth - 4))
            y = max(vf.minY + 4, min(y, vf.maxY - height - 4))
        }
        panel.setFrame(NSRect(x: x, y: y, width: popupWidth, height: height), display: true)
        panel.level = .floating
        panel.orderFrontRegardless()
        scrollView.flashScrollers()
    }

    func update(items: [Item], near caretScreenRect: NSRect) {
        self.items = items
        syncAppearance()
        tableView.reloadData()
        guard !items.isEmpty else { hide(); return }
        if selectedIndex >= items.count { selectedIndex = items.count - 1 }
        if selectedIndex < 0 { selectedIndex = 0 }
        selectedIndex = nearestSelectable(to: selectedIndex)
        tableView.selectRowIndexes(IndexSet(integer: selectedIndex), byExtendingSelection: false)
        tableView.scrollRowToVisible(selectedIndex)
        var frame = panel.frame
        frame.size.height = popupHeight()
        frame.origin.x = caretScreenRect.minX
        frame.origin.y = caretScreenRect.minY - frame.height - 4
        if let vf = NSScreen.main?.visibleFrame {
            if frame.origin.y < vf.minY + 4 { frame.origin.y = caretScreenRect.maxY + 4 }
            frame.origin.x = max(vf.minX + 4, min(frame.origin.x, vf.maxX - popupWidth - 4))
            frame.origin.y = max(vf.minY + 4, min(frame.origin.y, vf.maxY - frame.height - 4))
        }
        panel.setFrame(frame, display: true)
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() {
        panel.orderOut(nil)
        items = []
        selectedIndex = 0
        tableView.reloadData()
    }

    private func nearestSelectable(to index: Int) -> Int {
        guard !items.isEmpty else { return 0 }
        let start = min(max(0, index), items.count - 1)
        if !items[start].isHeader { return start }
        var d = 1
        while d < items.count {
            if start - d >= 0, !items[start - d].isHeader { return start - d }
            if start + d < items.count, !items[start + d].isHeader { return start + d }
            d += 1
        }
        return start
    }

    private func popupHeight() -> CGFloat {
        let maxHeight = CGFloat(maxVisibleRows) * rowHeight + headerRowHeight * 2 + 8
        var h: CGFloat = 8
        for item in items {
            let rh = item.isHeader ? headerRowHeight : rowHeight
            if h + rh > maxHeight { break }
            h += rh
        }
        return max(h, rowHeight + 8)
    }

    func moveSelection(_ delta: Int) {
        guard !items.isEmpty else { return }
        let count = items.count
        var idx = selectedIndex
        for _ in 0..<count {
            idx = (idx + delta + count) % count
            if !items[idx].isHeader {
                selectedIndex = idx
                tableView.selectRowIndexes(IndexSet(integer: selectedIndex), byExtendingSelection: false)
                tableView.scrollRowToVisible(selectedIndex)
                return
            }
        }
    }

    func acceptSelected() {
        guard items.indices.contains(selectedIndex), !items[selectedIndex].isHeader else { hide(); return }
        let item = items[selectedIndex]
        hide()
        item.action()
    }

    @objc private func rowClicked(_ sender: Any?) {
        let row = tableView.clickedRow
        guard items.indices.contains(row), !items[row].isHeader else { return }
        selectedIndex = row
        acceptSelected()
    }

    func numberOfRows(in tableView: NSTableView) -> Int { items.count }

    func tableView(_ tableView: NSTableView, heightOfRow row: Int) -> CGFloat {
        guard items.indices.contains(row) else { return rowHeight }
        return items[row].isHeader ? headerRowHeight : rowHeight
    }

    func tableView(_ tableView: NSTableView, shouldSelectRow row: Int) -> Bool {
        guard items.indices.contains(row) else { return false }
        return !items[row].isHeader
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard items.indices.contains(row) else { return nil }
        if items[row].isHeader {
            let hid = NSUserInterfaceItemIdentifier("CompletionHeaderCell")
            let hcell: NSTableCellView
            if let reused = tableView.makeView(withIdentifier: hid, owner: self) as? NSTableCellView {
                hcell = reused
            } else {
                hcell = NSTableCellView()
                hcell.identifier = hid
                let label = NSTextField(labelWithString: "")
                label.tag = 103
                label.font = .systemFont(ofSize: 10.5, weight: .semibold)
                label.textColor = .secondaryLabelColor
                label.lineBreakMode = .byTruncatingTail
                label.translatesAutoresizingMaskIntoConstraints = false
                hcell.addSubview(label)
                NSLayoutConstraint.activate([
                    label.leadingAnchor.constraint(equalTo: hcell.leadingAnchor, constant: 10),
                    label.trailingAnchor.constraint(lessThanOrEqualTo: hcell.trailingAnchor, constant: -10),
                    label.centerYAnchor.constraint(equalTo: hcell.centerYAnchor),
                ])
            }
            (hcell.viewWithTag(103) as? NSTextField)?.stringValue = items[row].title
            return hcell
        }
        let id = NSUserInterfaceItemIdentifier("CompletionCell")
        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: id, owner: self) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let title = NSTextField(labelWithString: "")
            title.tag = 101
            title.textColor = .labelColor
            title.font = .systemFont(ofSize: 12.5, weight: .medium)
            title.lineBreakMode = .byTruncatingTail
            title.translatesAutoresizingMaskIntoConstraints = false
            let detail = NSTextField(labelWithString: "")
            detail.tag = 102
            detail.font = .systemFont(ofSize: 10.5)
            detail.textColor = .secondaryLabelColor
            detail.lineBreakMode = .byTruncatingTail
            detail.alignment = .right
            detail.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(title)
            cell.addSubview(detail)
            NSLayoutConstraint.activate([
                title.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 10),
                title.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                detail.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -10),
                detail.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                detail.leadingAnchor.constraint(greaterThanOrEqualTo: title.trailingAnchor, constant: 8),
            ])
        }
        guard items.indices.contains(row) else { return cell }
        (cell.viewWithTag(101) as? NSTextField)?.stringValue = items[row].title
        (cell.viewWithTag(102) as? NSTextField)?.stringValue = items[row].detail
        return cell
    }
}
