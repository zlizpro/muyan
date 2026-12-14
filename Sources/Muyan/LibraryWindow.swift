import AppKit

/// A file-tree browser over a user-chosen library folder. Decks live in
/// folders (slides.md + images), so a tree mirrors how people keep them.
final class DeckNode {
    let url: URL
    let isDirectory: Bool
    private var loaded: [DeckNode]?
    init(url: URL, isDirectory: Bool) { self.url = url; self.isDirectory = isDirectory }
    var children: [DeckNode] {
        if let loaded { return loaded }
        guard isDirectory else { loaded = []; return [] }
        let keys: [URLResourceKey] = [.isDirectoryKey]
        let items = (try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        var nodes: [DeckNode] = []
        for item in items {
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir {
                nodes.append(DeckNode(url: item, isDirectory: true))
            } else if item.pathExtension.lowercased() == "md" {
                nodes.append(DeckNode(url: item, isDirectory: false))
            }
        }
        nodes.sort { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
        loaded = nodes
        return nodes
    }
    func invalidate() { loaded = nil }
}

final class LibraryWindowController: NSWindowController, NSOutlineViewDataSource, NSOutlineViewDelegate {
    private var rootURL: URL
    private var root: DeckNode
    private let outline = NSOutlineView()
    private let pathLabel = NSTextField(labelWithString: "")
    private var countLabel = NSTextField(labelWithString: "")

    init() {
        let saved = UserDefaults.standard.string(forKey: "muyan.libraryRoot")
        var url = URL(fileURLWithPath: saved ?? NSHomeDirectory())
        if saved == nil {
            if let doc = AppModel.shared.document?.fileURL {
                url = doc.deletingLastPathComponent()
            } else {
                url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents")
            }
        }
        var isDir: ObjCBool = false
        if !FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) || !isDir.boolValue {
            url = URL(fileURLWithPath: NSHomeDirectory())
        }
        rootURL = url
        root = DeckNode(url: url, isDirectory: true)

        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 520),
                              styleMask: [.titled, .closable, .resizable, .miniaturizable],
                              backing: .buffered, defer: false)
        window.title = L10n.t("演示库", "Deck Library")
        window.minSize = NSSize(width: 520, height: 360)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        window.center()
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func build() {
        guard let content = window?.contentView else { return }

        let column = NSTableColumn(identifier: .init("name"))
        column.title = L10n.t("名称", "Name")
        column.width = 560
        outline.addTableColumn(column)
        outline.outlineTableColumn = column
        outline.headerView = nil
        outline.rowHeight = 22
        outline.dataSource = self
        outline.delegate = self
        outline.target = self
        outline.doubleAction = #selector(openSelection)
        let scroll = NSScrollView()
        scroll.documentView = outline
        scroll.hasVerticalScroller = true
        scroll.translatesAutoresizingMaskIntoConstraints = false

        let choose = NSButton(title: L10n.t("选择文件夹…", "Choose Folder…"), target: self, action: #selector(chooseFolder))
        choose.bezelStyle = .rounded
        let refresh = NSButton(title: L10n.t("刷新", "Refresh"), target: self, action: #selector(refresh))
        refresh.bezelStyle = .rounded
        let open = NSButton(title: L10n.t("打开选中", "Open"), target: self, action: #selector(openSelection))
        open.bezelStyle = .rounded
        open.keyEquivalent = "\r"

        pathLabel.font = .systemFont(ofSize: 11)
        pathLabel.textColor = .secondaryLabelColor
        pathLabel.lineBreakMode = .byTruncatingMiddle
        pathLabel.stringValue = (rootURL.path as NSString).abbreviatingWithTildeInPath
        countLabel.font = .systemFont(ofSize: 11)
        countLabel.textColor = .tertiaryLabelColor

        let top = NSStackView(views: [choose, refresh, open])
        top.orientation = .horizontal
        top.spacing = 8
        let bottom = NSStackView(views: [pathLabel, countLabel])
        bottom.orientation = .horizontal
        bottom.spacing = 12
        bottom.distribution = .fill
        pathLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let stack = NSStackView(views: [top, scroll, bottom])
        stack.orientation = .vertical
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
        ])
        window?.setContentSize(NSSize(width: 720, height: 520))
        updateCount()
    }

    private func updateCount() {
        let mdCount = countDecks(in: root)
        countLabel.stringValue = L10n.t("\(mdCount) 份演示", "\(mdCount) decks")
    }

    private func countDecks(in node: DeckNode) -> Int {
        node.children.reduce(0) { $0 + ($1.isDirectory ? countDecks(in: $1) : 1) }
    }

    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.t("设为演示库", "Use as Library")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        rootURL = url
        root = DeckNode(url: url, isDirectory: true)
        UserDefaults.standard.set(url.path, forKey: "muyan.libraryRoot")
        pathLabel.stringValue = (url.path as NSString).abbreviatingWithTildeInPath
        outline.reloadData()
        updateCount()
    }

    func reloadRoot() {
        let url = AppModel.shared.libraryRootURL()
        rootURL = url
        root = DeckNode(url: url, isDirectory: true)
        pathLabel.stringValue = (url.path as NSString).abbreviatingWithTildeInPath
        outline.reloadData()
        updateCount()
    }

    @objc private func refresh() {
        root.invalidate()
        outline.reloadData()
        updateCount()
    }

    @objc private func openSelection() {
        let row = outline.selectedRow
        guard row >= 0, let node = outline.item(atRow: row) as? DeckNode else { return }
        if node.isDirectory {
            if outline.isItemExpanded(node) { outline.collapseItem(node) } else { outline.expandItem(node) }
            return
        }
        AppModel.shared.openPath(node.url.path)
    }

    // MARK: - data source / delegate

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        (item as? DeckNode)?.children.count ?? root.children.count
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        (item as? DeckNode)?.isDirectory == true && !((item as? DeckNode)?.children.isEmpty ?? true)
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        (item as? DeckNode)?.children[index] ?? root.children[index]
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? DeckNode else { return nil }
        let id = NSUserInterfaceItemIdentifier("cell")
        let cell: NSTableCellView
        if let reused = outlineView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let image = NSImageView()
            image.translatesAutoresizingMaskIntoConstraints = false
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingMiddle
            cell.addSubview(image)
            cell.addSubview(label)
            cell.imageView = image
            cell.textField = label
            NSLayoutConstraint.activate([
                image.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                image.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                image.widthAnchor.constraint(equalToConstant: 16),
                image.heightAnchor.constraint(equalToConstant: 16),
                label.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 6),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        cell.textField?.stringValue = node.url.lastPathComponent
        cell.textField?.font = .systemFont(ofSize: 12.5)
        let symbol = node.isDirectory ? "folder" : "doc.richtext"
        cell.imageView?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        cell.imageView?.contentTintColor = node.isDirectory ? .systemBlue : .secondaryLabelColor
        return cell
    }

    func outlineView(_ outlineView: NSOutlineView, shouldSelectItem item: Any) -> Bool { true }

    func debugInfo() -> String {
        "root=\(rootURL.path) decks=\(countDecks(in: root))"
    }
}
