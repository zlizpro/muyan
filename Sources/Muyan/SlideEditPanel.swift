import AppKit
import Foundation

/// Small floating panel for editing ONE slide while presenting. Live-syncs
/// the slide source back to the document (only that block is replaced) and
/// floats above the presentation window so the deck stays visible.
@MainActor
final class SlideEditPanelController: NSWindowController, NSTextViewDelegate, NSWindowDelegate {
    var onLiveEdit: ((_ source: String) -> Void)?
    var onClose: (() -> Void)?

    private let editor = NSTextView()
    private var debounceTask: Task<Void, Never>?
    private var escMonitor: Any?
    private let slideIndex: Int
    private let totalSlides: Int

    init(slideIndex: Int, totalSlides: Int, source: String) {
        self.slideIndex = slideIndex
        self.totalSlides = totalSlides

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 420),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered, defer: false)
        panel.title = L10n.t("编辑第 \(slideIndex + 1) 页", "Edit Slide \(slideIndex + 1)")
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = false
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.titlebarAppearsTransparent = false
        super.init(window: panel)
        panel.delegate = self
        build(source: source)
        panel.center()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func build(source: String) {
        guard let content = window?.contentView else { return }

        let header = NSTextField(labelWithString: L10n.t(
            "第 \(slideIndex + 1) / \(totalSlides) 页 · 修改只影响本页，实时同步预览",
            "Slide \(slideIndex + 1) of \(totalSlides) · changes affect this slide only, live preview"))
        header.font = .systemFont(ofSize: 11)
        header.textColor = .secondaryLabelColor

        editor.isRichText = false
        editor.allowsUndo = true
        editor.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        editor.textColor = .textColor
        editor.backgroundColor = .textBackgroundColor
        editor.textContainerInset = NSSize(width: 10, height: 10)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.textContainer?.widthTracksTextView = true
        // Set the content BEFORE becoming the delegate: assigning .string on a
        // delegate would schedule a phantom "edit" that normalizes the page
        // and re-renders the deck.
        editor.string = source
        editor.delegate = self
        let scroll = NSScrollView()
        scroll.documentView = editor
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let done = NSButton(title: L10n.t("完成（⌘⏎）", "Done (⌘⏎)"), target: self, action: #selector(doneTapped))
        done.keyEquivalent = "\r"
        done.bezelStyle = .rounded
        let cancel = NSButton(title: L10n.t("关闭（Esc）", "Close (Esc)"), target: self, action: #selector(cancelTapped))
        cancel.keyEquivalent = "\u{1b}"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let footer = NSStackView(views: [spacer, cancel, done])
        footer.orientation = .horizontal
        footer.spacing = 8

        header.translatesAutoresizingMaskIntoConstraints = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        footer.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(header)
        content.addSubview(scroll)
        content.addSubview(footer)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: content.topAnchor, constant: 10),
            header.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
            header.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
            scroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
            scroll.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
            scroll.bottomAnchor.constraint(equalTo: footer.topAnchor, constant: -8),
            footer.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 14),
            footer.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -14),
            footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -10),
        ])
        editor.frame = NSRect(x: 0, y: 0, width: 520, height: 320)
    }

    // MARK: - lifecycle

    override func showWindow(_ sender: Any?) {
        if let host = AppModel.shared.editorWindow?.window {
            let hostFrame = host.frame
            let size = window?.frame.size ?? NSSize(width: 560, height: 420)
            let origin = NSPoint(x: hostFrame.midX - size.width / 2,
                                 y: hostFrame.midY - size.height / 2 + 40)
            window?.setFrameOrigin(origin)
        }
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(editor)
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Esc closes the panel only
                self.dismiss()
                return nil
            }
            return event
        }
    }

    @objc private func doneTapped() { dismiss() }
    @objc private func cancelTapped() { dismiss() }

    func windowWillClose(_ notification: Notification) {
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        onClose?()
    }

    func dismiss() {
        window?.close()
    }

    func focus(lineOffset: Int?) {
        window?.makeKeyAndOrderFront(nil)
        if let offset = lineOffset {
            let length = (editor.string as NSString).length
            let loc = min(offset, length)
            editor.setSelectedRange(NSRange(location: loc, length: 0))
            editor.scrollRangeToVisible(NSRange(location: loc, length: 1))
        }
        window?.makeFirstResponder(editor)
    }

    // MARK: - live sync

    func textDidChange(_ notification: Notification) {
        guard (notification.object as? NSTextView) === editor else { return }
        debounceTask?.cancel()
        let text = editor.string
        debounceTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled, self != nil else { return }
            self?.onLiveEdit?(text)
        }
    }

    // MARK: - debug

    func debugInfo() -> String {
        "panelVisible=\(window?.isVisible ?? false) slide=\(slideIndex + 1) len=\(editor.string.count)"
    }

    func debugAppend(_ extra: String) {
        editor.string += extra
        textDidChange(Notification(name: NSText.didChangeNotification, object: editor))
    }
}
