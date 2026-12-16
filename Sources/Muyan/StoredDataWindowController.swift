import AppKit
import Foundation

struct StoredDataEntry {
    let baseName: String
    let pdfURL: URL?
    let sidecars: [URL]
    let kinds: [String]
    let bytes: Int64
    let modified: Date
}

/// Lists `*.muyan-notes.json`, `*.muyan-ink.json`, `*.muyan-ocr.json`
/// sidecars in a folder, marks PDFs that no longer exist, and lets the
/// user delete data. Deletion moves files to the Trash.
@MainActor
final class StoredDataWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate {
    private var entries: [StoredDataEntry] = []
    private let tableView = NSTableView()
    private let folderLabel = NSTextField(labelWithString: "")
    private var folderURL: URL?

    init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 720, height: 480),
                              styleMask: [.titled, .closable, .resizable],
                              backing: .buffered, defer: false)
        window.title = L10n.t("已存文档数据", "Stored Document Data")
        window.center()
        window.minSize = NSSize(width: 560, height: 360)
        super.init(window: window)
        buildUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        guard let content = window?.contentView else { return }
        folderLabel.font = .systemFont(ofSize: 12)
        folderLabel.textColor = .secondaryLabelColor
        folderLabel.lineBreakMode = .byTruncatingMiddle
        folderLabel.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(folderLabel)

        let scanBtn = NSButton(title: L10n.t("选择文件夹…", "Choose Folder…"), target: self, action: #selector(chooseFolder))
        scanBtn.bezelStyle = .rounded
        let revealBtn = NSButton(title: L10n.t("打开所在文件夹", "Reveal in Finder"), target: self, action: #selector(revealSelected))
        revealBtn.bezelStyle = .rounded
        let deleteBtn = NSButton(title: L10n.t("删除所选数据…", "Delete Selected Data…"), target: self, action: #selector(deleteSelected))
        deleteBtn.bezelStyle = .rounded
        deleteBtn.contentTintColor = .systemRed
        let closeBtn = NSButton(title: L10n.t("关闭", "Close"), target: self, action: #selector(closeWindow))
        closeBtn.bezelStyle = .rounded
        let buttons = NSStackView(views: [scanBtn, revealBtn, NSView(), deleteBtn, closeBtn])
        buttons.orientation = .horizontal
        buttons.spacing = 8
        buttons.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(buttons)

        let scroll = NSScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .bezelBorder
        tableView.dataSource = self
        tableView.delegate = self
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.rowHeight = 24
        for (title, width) in [(L10n.t("文档", "Document"), 240.0),
                               (L10n.t("数据", "Data"), 160.0),
                               (L10n.t("大小", "Size"), 80.0),
                               (L10n.t("修改时间", "Modified"), 150.0)] {
            let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(title))
            col.title = title
            col.width = width
            tableView.addTableColumn(col)
        }
        scroll.documentView = tableView
        content.addSubview(scroll)

        NSLayoutConstraint.activate([
            folderLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            folderLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
            folderLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
            scroll.topAnchor.constraint(equalTo: folderLabel.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -10),
            buttons.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
            buttons.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
            buttons.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -12),
        ])
    }

    func show(folder: URL?) {
        showWindow(nil)
        if let folder { scan(folder: folder) }
        else if let f = folderURL { scan(folder: f) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    @objc private func closeWindow() { window?.orderOut(nil) }

    @objc private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.t("扫描", "Scan")
        if panel.runModal() == .OK, let url = panel.url { scan(folder: url) }
    }

    static func scan(folder: URL) -> [StoredDataEntry] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey], options: [.skipsHiddenFiles]) else { return [] }
        struct Group { var base: String; var pdfName: String; var sidecars: [URL] = []; var kinds: [String] = []; var bytes: Int64 = 0; var modified = Date.distantPast }
        var groups: [String: Group] = [:]
        for f in files {
            let name = f.lastPathComponent
            let suffix: String
            let kind: String
            if name.hasSuffix(".muyan-notes.json") { suffix = ".muyan-notes.json"; kind = L10n.t("备注", "Notes") }
            else if name.hasSuffix(".muyan-ink.json") { suffix = ".muyan-ink.json"; kind = L10n.t("笔迹", "Ink") }
            else if name.hasSuffix(".muyan-ocr.json") { suffix = ".muyan-ocr.json"; kind = L10n.t("OCR", "OCR") }
            else { continue }
            let base = String(name.dropLast(suffix.count))
            let vals = try? f.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            var g = groups[base] ?? Group(base: base, pdfName: base)
            g.sidecars.append(f)
            g.kinds.append(kind)
            g.bytes += Int64(vals?.fileSize ?? 0)
            if let d = vals?.contentModificationDate, d > g.modified { g.modified = d }
            groups[base] = g
        }
        return groups.values.map { g in
            let pdf = folder.appendingPathComponent(g.base + ".pdf")
            let exists = fm.fileExists(atPath: pdf.path)
            return StoredDataEntry(baseName: exists ? g.base + ".pdf" : g.base + ".pdf " + L10n.t("（PDF 缺失）", "(PDF missing)"),
                                   pdfURL: exists ? pdf : nil,
                                   sidecars: g.sidecars,
                                   kinds: Array(Set(g.kinds)).sorted(),
                                   bytes: g.bytes,
                                   modified: g.modified)
        }.sorted { $0.modified > $1.modified }
    }

    private func scan(folder: URL) {
        folderURL = folder
        folderLabel.stringValue = L10n.t("当前文件夹：", "Folder: ") + folder.path
        entries = Self.scan(folder: folder)
        tableView.reloadData()
        window?.title = L10n.t("已存文档数据（\(entries.count)）", "Stored Document Data (\(entries.count))")
    }

    func numberOfRows(in tableView: NSTableView) -> Int { entries.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard entries.indices.contains(row), let col = tableColumn?.identifier.rawValue else { return nil }
        let e = entries[row]
        let text: String
        switch col {
        case L10n.t("文档", "Document"): text = e.baseName
        case L10n.t("数据", "Data"): text = e.kinds.joined(separator: " · ")
        case L10n.t("大小", "Size"): text = ByteCountFormatter.string(fromByteCount: e.bytes, countStyle: .file)
        default:
            let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH:mm"
            text = f.string(from: e.modified)
        }
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12)
        label.lineBreakMode = .byTruncatingMiddle
        return label
    }

    @objc private func revealSelected() {
        let row = tableView.selectedRow
        guard entries.indices.contains(row), let first = entries[row].sidecars.first else { return }
        NSWorkspace.shared.activateFileViewerSelecting([first])
    }

    @objc private func deleteSelected() {
        let rows = tableView.selectedRowIndexes
        guard !rows.isEmpty else { return }
        let names = rows.map { entries[$0].baseName }
        let a = NSAlert()
        a.messageText = L10n.t("删除所选文档数据？", "Delete selected document data?")
        a.informativeText = L10n.t("将把以下文档的备注、笔迹与 OCR 缓存移到废纸篓（PDF 本身不动）：\n\(names.joined(separator: "\n"))",
                                   "Notes, ink and OCR caches for these documents will be moved to the Trash (PDFs are untouched):\n\(names.joined(separator: "\n"))")
        a.addButton(withTitle: L10n.t("删除", "Delete"))
        a.addButton(withTitle: L10n.t("取消", "Cancel"))
        guard a.runModal() == .alertFirstButtonReturn else { return }
        let fm = FileManager.default
        for r in rows where entries.indices.contains(r) {
            for url in entries[r].sidecars {
                try? fm.trashItem(at: url, resultingItemURL: nil)
            }
        }
        if let folder = folderURL { scan(folder: folder) }
        NotificationCenter.default.post(name: Notification.Name("MuyanStoredDataChanged"), object: nil)
    }

    // Debug helpers for probes
    var debugEntryCount: Int { entries.count }
    func debugSummaries() -> [String] {
        entries.map { "\($0.baseName)|\($0.kinds.joined(separator: "+"))|\($0.bytes)|pdf=\($0.pdfURL != nil)" }
    }
}
