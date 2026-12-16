import AppKit

/// Unified export entry: one sheet for choosing format, range and options.
@MainActor
final class ExportCenterController: NSObject {
    static let shared = ExportCenterController()
    private weak var editor: EditorWindowController?
    private var alert: NSAlert?
    private let formatPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let rangePopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let rangeField = NSTextField(frame: NSRect(x: 0, y: 0, width: 190, height: 24))
    private let notesCheck = NSButton(checkboxWithTitle: L10n.t("PDF 含演讲备注与书签", "Include speaker notes & outlines in PDF"), target: nil, action: nil)
    private let fragmentsCheck = NSButton(checkboxWithTitle: L10n.t("每个动画片段单独一页", "One PDF page per fragment"), target: nil, action: nil)

    private let markdownFormats: [(String, String)] = [
        ("pdf", L10n.t("PDF", "PDF")),
        ("images", L10n.t("图片序列（PNG 文件夹）", "Image sequence (PNG folder)")),
        ("current-png", L10n.t("当前页 PNG", "Current slide as PNG")),
        ("pptx", L10n.t("PowerPoint（PPTX 图片版）", "PowerPoint (PPTX, images)")),
        ("pptx-editable", L10n.t("PowerPoint（PPTX 可编辑文字）", "PowerPoint (PPTX, editable text)")),
        ("html", L10n.t("单文件 HTML", "Standalone HTML")),
        ("notes-txt", L10n.t("演讲备注 TXT", "Speaker notes TXT")),
        ("package", L10n.t("数据包 .muyan", "Data package .muyan")),
    ]
    private let pdfFormats: [(String, String)] = [
        ("pdf-annotated", L10n.t("带批注 PDF", "Annotated PDF")),
        ("pdf-annotated-white", L10n.t("带批注 PDF（含白画布）", "Annotated PDF (with white canvas)")),
        ("pdf-annotated-ink", L10n.t("可编辑墨迹注释 PDF", "PDF with editable ink annotations")),
        ("current-png-ink", L10n.t("当前页（含批注）PNG", "Current slide (with ink) PNG")),
        ("annotations-json", L10n.t("批注数据 JSON", "Annotations JSON")),
        ("package", L10n.t("数据包 .muyan", "Data package .muyan")),
    ]

    private func formats() -> [(String, String)] {
        (editor?.currentDocumentIsPDF ?? false) ? pdfFormats : markdownFormats
    }

    func present(for editor: EditorWindowController) {
        guard let window = editor.window else { return }
        self.editor = editor
        let items = formats()
        formatPopup.removeAllItems()
        formatPopup.addItems(withTitles: items.map(\.1))
        formatPopup.target = self
        formatPopup.action = #selector(formatChanged)

        rangePopup.removeAllItems()
        let total = editor.slideCountForExport
        rangePopup.addItems(withTitles: [L10n.t("全部（共 \(total) 页）", "All (\(total) slides)"), L10n.t("当前页", "Current slide"), L10n.t("自定义", "Custom")])
        rangeField.stringValue = "1-\(total)"
        rangeField.placeholderString = "1,3-5,8"
        rangeField.isEnabled = false

        notesCheck.state = .on
        fragmentsCheck.state = .off

        let form = NSStackView()
        form.orientation = .vertical
        form.alignment = .leading
        form.spacing = 10
        func row(_ label: String, _ control: NSView) -> NSStackView {
            let l = NSTextField(labelWithString: label)
            l.font = .systemFont(ofSize: 12)
            l.textColor = .secondaryLabelColor
            l.widthAnchor.constraint(equalToConstant: 72).isActive = true
            let r = NSStackView(views: [l, control])
            r.orientation = .horizontal
            r.alignment = .centerY
            r.spacing = 8
            return r
        }
        formatPopup.widthAnchor.constraint(equalToConstant: 300).isActive = true
        rangePopup.widthAnchor.constraint(equalToConstant: 150).isActive = true
        rangeField.widthAnchor.constraint(equalToConstant: 150).isActive = true
        form.addArrangedSubview(row(L10n.t("格式", "Format"), formatPopup))
        form.addArrangedSubview(row(L10n.t("范围", "Range"), rangePopup))
        form.addArrangedSubview(row(L10n.t("页码", "Slides"), rangeField))
        form.addArrangedSubview(notesCheck)
        form.addArrangedSubview(fragmentsCheck)

        let a = NSAlert()
        a.messageText = L10n.t("导出", "Export")
        a.informativeText = L10n.t("选择格式、范围与选项后继续", "Choose a format, range and options to continue")
        a.accessoryView = form
        a.addButton(withTitle: L10n.t("导出…", "Export…"))
        a.addButton(withTitle: L10n.t("取消", "Cancel"))
        self.alert = a
        updateOptionState()
        a.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .alertFirstButtonReturn, let self, let editor = self.editor else { return }
            self.performExport(editor: editor, items: items)
        }
    }

    @objc private func formatChanged() { updateOptionState() }

    private var selectedFormatKey: String {
        let idx = formatPopup.indexOfSelectedItem
        let items = formats()
        return items.indices.contains(idx) ? items[idx].0 : "pdf"
    }

    private func updateOptionState() {
        let key = selectedFormatKey
        let isPDF = (editor?.currentDocumentIsPDF ?? false)
        let rangeRelevant = isPDF || key == "pdf" || key == "images"
        rangePopup.isEnabled = rangeRelevant
        rangeField.isEnabled = rangeRelevant && rangePopup.indexOfSelectedItem == 2
        notesCheck.isEnabled = key == "pdf"
        fragmentsCheck.isEnabled = key == "pdf" && rangePopup.indexOfSelectedItem != 2
    }

    private func performExport(editor: EditorWindowController, items: [(String, String)]) {
        let key = selectedFormatKey
        let rangeIndex = rangePopup.indexOfSelectedItem
        let total = editor.slideCountForExport
        var indices: [Int]? = nil
        if rangeIndex == 1 { indices = [editor.currentPreviewSlideIndex] }
        else if rangeIndex == 2 {
            guard let parsed = EditorWindowController.parseSlideRange(rangeField.stringValue, total: total) else {
                let w = NSAlert()
                w.messageText = L10n.t("页码范围无效", "Invalid slide range")
                w.informativeText = L10n.t("请使用 1,3-5 这样的格式", "Use a format like 1,3-5")
                w.beginSheetModal(for: editor.window!)
                return
            }
            indices = parsed
        }
        switch key {
        case "pdf":
            exportPDF(editor: editor, indices: indices)
        case "images":
            editor.presentExport(asPDF: false)
        case "current-png":
            editor.presentExportCurrentSlidePNG()
        case "pptx":
            editor.presentExportPPTX()
        case "pptx-editable":
            editor.presentExportEditablePPTX()
        case "html":
            editor.presentExportStandaloneHTML()
        case "notes-txt":
            editor.presentExportNotesTXT()
        case "package":
            AppModel.shared.showExportDataPackagePanel()
        case "pdf-annotated":
            (NSApp.delegate as? AppDelegate)?.exportAnnotatedPDFAction()
        case "pdf-annotated-white":
            (NSApp.delegate as? AppDelegate)?.exportAnnotatedPDFWhiteAction()
        case "pdf-annotated-ink":
            (NSApp.delegate as? AppDelegate)?.exportAnnotatedPDFInkAction()
        case "current-png-ink":
            (NSApp.delegate as? AppDelegate)?.exportAnnotatedPNGAction()
        case "annotations-json":
            (NSApp.delegate as? AppDelegate)?.exportAnnotationsJSONAction()
        default:
            break
        }
    }

    private func exportPDF(editor: EditorWindowController, indices: [Int]?) {
        guard let window = editor.window else { return }
        let panel = NSSavePanel()
        let base = AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck"
        panel.nameFieldStringValue = base + ".pdf"
        panel.allowedContentTypes = [.pdf]
        let includeNotes = notesCheck.state == .on
        let fragments = fragmentsCheck.state == .on && indices == nil
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            let done: (Result<Int, Error>) -> Void = { result in
                let a = NSAlert()
                switch result {
                case .success(let n):
                    a.messageText = L10n.t("导出完成", "Export finished")
                    a.informativeText = L10n.t("\(n) 页 → \(url.path)", "\(n) pages → \(url.path)")
                case .failure(let error):
                    a.messageText = L10n.t("导出失败", "Export failed")
                    a.informativeText = error.localizedDescription
                }
                a.beginSheetModal(for: window)
            }
            if let indices {
                editor.exportSlideRange(asPDF: true, to: url, indices: indices, completion: done)
            } else {
                editor.exportSlides(asPDF: true, to: url, includeNotes: includeNotes, separateFragments: fragments, completion: done)
            }
            _ = self
        }
    }
}
