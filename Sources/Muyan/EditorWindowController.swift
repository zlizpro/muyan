import AppKit
import Foundation
import WebKit

/// Split editor window: left = markdown source (NSTextView), right = live
/// Reveal.js preview (WKWebView). `⌘\` toggles the split.
@MainActor
final class EditorWindowController: NSWindowController {
    let textView = MarkdownTextView()
    private let scrollView = NSScrollView()
    private let preview = PreviewWebView()
    private var splitView: NSSplitView!
    private var watcher: FileWatcher!
    private var renderTask: Task<Void, Never>?
    private var selectionTask: Task<Void, Never>?
    private var previewSlideIndex = 0
    private var jumpOverride: Int?
    /// Set when a transition change should self-demonstrate on next render.
    private var demoNextRender = false
    /// Guards the toolbar popups while we programmatically sync them.
    var isSyncingToolbar = false
    private var autosaveTask: Task<Void, Never>?
    private var banner: ConflictBanner?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false)
        window.title = "幕演 — 未打开文档"
        window.center()
        window.toolbarStyle = .unified
        super.init(window: window)
        window.toolbar = makeToolbar()
        watcher = FileWatcher(onEvent: {
            AppModel.shared.externalFileChanged()
        })
        AppModel.shared.editorWindow = self
        layoutSplit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    // MARK: - layout

    private func layoutSplit() {
        let scroll = scrollView
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.autoresizingMask = [.width]
        textView.font = NSFont.monospacedSystemFont(ofSize: SettingsStore.editorFontSize, weight: .regular)
        textView.textContainerInset = NSSize(width: 12, height: 14)
        NotificationCenter.default.addObserver(
            forName: .muyanEditorFontChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.textView.font = NSFont.monospacedSystemFont(ofSize: SettingsStore.editorFontSize, weight: .regular)
                MarkdownHighlighter.apply(to: self.textView)
            }
        }
        // Editor is its own "paper" surface: warm off-white, ink black,
        // independent of the deck theme (themes only style the preview).
        textView.backgroundColor = NSColor(calibratedRed: 0.98, green: 0.976, blue: 0.965, alpha: 1)
        textView.textColor = NSColor(calibratedRed: 0.11, green: 0.12, blue: 0.13, alpha: 1)
        textView.insertionPointColor = NSColor(calibratedRed: 0.11, green: 0.12, blue: 0.13, alpha: 1)
        textView.allowsUndo = true
        textView.delegate = textView
        textView.onChange = { [weak self] in
            self?.onTextChanged()
        }
        textView.onSelectionChange = { [weak self] in
            self?.selectionMoved()
        }

        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false

        let left = NSView()
        left.addSubview(scroll)
        scroll.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: left.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: left.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: left.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: left.trailingAnchor),
        ])

        let right = NSView()
        preview.translatesAutoresizingMaskIntoConstraints = false
        right.addSubview(preview)
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: right.topAnchor),
            preview.bottomAnchor.constraint(equalTo: right.bottomAnchor),
            preview.leadingAnchor.constraint(equalTo: right.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: right.trailingAnchor),
        ])
        preview.configure()

        splitView = NSSplitView()
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        splitView.addSubview(left)
        splitView.addSubview(right)

        window?.contentView = splitView
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        if splitView.subviews.count == 2 {
            splitView.setPosition(window!.frame.width * 0.45, ofDividerAt: 0)
        }
    }

    func toggleSplit() {
        guard let sv = splitView else { return }
        if sv.subviews.count == 2 {
            sv.setPosition(0, ofDividerAt: 0)
        } else {
            sv.setPosition(sv.bounds.width, ofDividerAt: 0)
        }
    }

    func focusPreview() {
        window?.makeFirstResponder(preview)
    }

    // MARK: - document

    func reloadDocument() {
        guard let doc = AppModel.shared.document else {
            textView.string = ""
            return
        }
        textView.string = doc.text
        // Setting .string parks the caret at EOF — start at the top so the
        // preview opens on slide 1 and cursor-follow begins from there.
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        renderToPreview()
        updateWindowTitle()
        syncToolbarToDocument()
        startWatching()
    }

    func loadText(_ text: String) {
        textView.string = text
        AppModel.shared.document?.text = text
        AppModel.shared.document?.externalModified = 0
    }

    func renderToPreview() {
        guard let doc = AppModel.shared.document else { return }
        let deck = MarkdownPipeline.render(text: textView.string)
        doc.text = textView.string
        // Cursor-follows-preview: render, then land on the slide being edited.
        // jumpOverride wins once (theme switch keeps the current page).
        let idx = jumpOverride ?? currentCursorSlideIndex()
        jumpOverride = nil
        let demo = demoNextRender
        demoNextRender = false
        previewSlideIndex = idx
        preview.push(deck: deck, jumpTo: idx, demo: demo)
    }

    /// Slide index under the caret, clamped to the rendered deck.
    private func currentCursorSlideIndex() -> Int {
        MarkdownPipeline.slideIndex(forUTF16Offset: textView.selectedRange().location,
                                    in: textView.string)
    }

    /// Caret moved: jump the preview after a short debounce (arrow-key bursts
    /// shouldn't re-render anything, just Reveal.slide).
    private func selectionMoved() {
        selectionTask?.cancel()
        selectionTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled, let self else { return }
            // A pending render with its own jump target owns the preview.
            guard self.jumpOverride == nil else { return }
            let idx = self.currentCursorSlideIndex()
            guard idx != self.previewSlideIndex else { return }
            self.previewSlideIndex = idx
            self.preview.goToSlide(idx)
        }
    }

    func currentText() -> String { textView.string }

    /// Smoke diagnostics: editor geometry (font/layout sanity).
    func debugLayoutInfo() -> String {
        let clip = scrollView.contentView
        let frames = splitView.subviews.map { "[\(Int($0.frame.origin.x)),\(Int($0.frame.width))]" }.joined()
        return "origin=\(Int(clip.bounds.origin.x)),\(Int(clip.bounds.origin.y)) inset=\(textView.textContainerInset) split=\(frames) win=\(Int(window?.frame.width ?? 0))"
    }

    /// Apply theme/transition to the open document — frontmatter only,
    /// body untouched. Reuses the normal edit pipeline (undo, autosave).
    func applyTheme(theme: String, transition: String) {
        // Only a *changed* transition gets the flip demo; a theme swap is
        // already visible and shouldn't animate away what you're looking at.
        demoNextRender = (transition != currentTransitionID())
        let newText = MarkdownPipeline.updateFrontmatter(
            in: textView.string,
            updates: ["theme": theme, "transition": transition])
        guard newText != textView.string else { return }
        // The whole-buffer replace resets the caret; keep the page the user
        // was looking at and shift the caret by the frontmatter length delta
        // so the *next* selection change doesn't yank the preview elsewhere.
        jumpOverride = previewSlideIndex
        let oldNS = textView.string as NSString
        let newNS = newText as NSString
        let caret = textView.selectedRange().location
        var prefix = 0
        let shared = min(oldNS.length, newNS.length)
        while prefix < shared && oldNS.character(at: prefix) == newNS.character(at: prefix) { prefix += 1 }
        let delta = newNS.length - oldNS.length
        applyTextReplacement(newText)
        let restored = min(max(0, caret + delta), newNS.length)
        textView.setSelectedRange(NSRange(location: restored, length: 0))
        save()
        syncToolbarToDocument()
    }

    /// Replace the whole buffer through NSTextView's change/undo machinery
    /// so highlighting, preview sync and autosave all fire normally.
    func applyTextReplacement(_ newText: String) {
        guard let storage = textView.textStorage else { return }
        let whole = NSRange(location: 0, length: storage.length)
        if textView.shouldChangeText(in: whole, replacementString: newText) {
            storage.replaceCharacters(in: whole, with: newText)
            textView.didChangeText()
        }
    }

    /// Smoke-test helper: place the caret at the first match of `needle`.
    func smokePlaceCursor(matching needle: String) {
        let ns = textView.string as NSString
        let r = ns.range(of: needle)
        guard r.location != NSNotFound else { return }
        textView.setSelectedRange(NSRange(location: r.location, length: 0))
        textView.scrollRangeToVisible(r)
    }

    func isBufferClean() -> Bool {
        textView.string == (AppModel.shared.document?.text ?? "")
    }

    // MARK: - watching

    func startWatching() {
        guard let doc = AppModel.shared.document else { return }
        watcher.watch(dir: doc.folderURL.path)
    }

    // MARK: - text editing pipeline

    private func onTextChanged() {
        MarkdownHighlighter.apply(to: textView)
        renderTask?.cancel()
        renderTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            self?.renderToPreview()
        }
        autosaveTask?.cancel()
        if SettingsStore.autosave {
            autosaveTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                guard !Task.isCancelled else { return }
                self?.save()
            }
        }
        updateWindowTitle()
    }

    func save() {
        guard let doc = AppModel.shared.document else { return }
        doc.text = textView.string
        doc.save()
        updateWindowTitle()
    }

    private func updateWindowTitle() {
        guard let doc = AppModel.shared.document else {
            window?.title = "幕演 — 未打开文档"
            return
        }
        window?.title = "幕演 — \(doc.fileURL.lastPathComponent)"
    }

    // MARK: - conflict banner

    func showConflictBanner(diskText: String) {
        hideConflictBanner()
        guard let doc = AppModel.shared.document else { return }
        let banner = ConflictBanner(text: "外部已更新 \(doc.fileURL.lastPathComponent)", onApply: { [weak self] in
            self?.loadText(diskText)
            AppModel.shared.reloadAll()
            self?.hideConflictBanner()
        }, onKeep: { [weak self] in
            self?.save()
            AppModel.shared.document?.externalModified = 0
            self?.hideConflictBanner()
        })
        self.banner = banner
        if let host = window?.contentView {
            banner.frame = NSRect(x: host.bounds.minX, y: host.bounds.maxY - banner.fittingSize.height,
                                  width: host.bounds.width, height: banner.fittingSize.height)
            banner.autoresizingMask = [.width, .minYMargin]
            host.addSubview(banner, positioned: .above, relativeTo: nil)
        }
    }

    func hideConflictBanner() {
        banner?.removeFromSuperview()
        banner = nil
    }

    func webView(_ webView: WKWebView, didReceive message: WKScriptMessage) {
        // reserved for future slidechanged sync
    }
}

/// Conflict prompt: external file changed while the buffer has unsaved edits.
@MainActor
final class ConflictBanner: NSView {
    private let onApply: () -> Void
    private let onKeep: () -> Void

    init(text: String, onApply: @escaping () -> Void, onKeep: @escaping () -> Void) {
        self.onApply = onApply
        self.onKeep = onKeep
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.systemYellow.cgColor

        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.translatesAutoresizingMaskIntoConstraints = false

        let apply = NSButton(title: "覆盖我的", target: nil, action: nil)
        apply.font = .systemFont(ofSize: 12)
        apply.bezelStyle = .rounded
        let keep = NSButton(title: "保持我的", target: nil, action: nil)
        keep.font = .systemFont(ofSize: 12)
        keep.bezelStyle = .rounded

        [label, apply, keep].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            addSubview($0)
        }
        apply.target = self
        apply.action = #selector(applyTapped)
        keep.target = self
        keep.action = #selector(keepTapped)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 32),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
            keep.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            keep.centerYAnchor.constraint(equalTo: centerYAnchor),
            apply.trailingAnchor.constraint(equalTo: keep.leadingAnchor, constant: -8),
            apply.centerYAnchor.constraint(equalTo: centerYAnchor),
            apply.leadingAnchor.constraint(greaterThanOrEqualTo: label.trailingAnchor, constant: 12),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func applyTapped() { onApply() }
    @objc private func keepTapped() { onKeep() }
}


// MARK: - smoke test hooks (SD_SMOKE=1)

extension EditorWindowController {
    /// Runs a scripted check inside the preview WebView and reports back.
    func smokeProbe(_ completion: @escaping (String) -> Void) {
        let js = """
        (function(){
          try {
            var r = {
              url: location.href.substring(0, 120),
              hasReveal: typeof window.Reveal,
              hasMuyan: typeof window.Muyan,
              hasHLJS: typeof window.hljs,
              mathId: (window.RevealMath && window.RevealMath.id) || 'none',
              hasKatex: typeof window.katex,
              hasRenderMath: typeof window.renderMathInElement,
              headLinks: document.head.querySelectorAll('link').length,
              katexCount: document.querySelectorAll('.katex').length,
              hljsClasses: (function(){var c=document.querySelector('pre code');return c?c.className:'none';})(),
              tableCount: document.querySelectorAll('table').length,
              ready: !!(window.Reveal && Reveal.isReady && Reveal.isReady()),
              total: (window.Reveal && Reveal.getTotalSlides) ? Reveal.getTotalSlides() : -1,
              sdTotal: (window.Muyan ? window.Muyan.total : -1),
              cur: (window.Muyan && window.Muyan.current) ? window.Muyan.current[0] : -1,
              idx: (window.Reveal && Reveal.getIndices) ? Reveal.getIndices().h : -2,
              tr: (window.Reveal && Reveal.getConfig) ? Reveal.getConfig().transition : 'none2',
              demo: (window.Muyan && window.Muyan.demoRan) ? true : false,
              themeCss: (function(){var l=document.getElementById('sd-theme');return l?l.href.split('/').pop():'none';})(),
              h1: (document.querySelector('section h1, section h2, h1, h2')||{}).textContent || '',
              bodyLen: document.body ? document.body.innerHTML.length : -1,
              scripts: Array.from(document.scripts).map(function(s){return s.src || 'inline';}),
              err: ''
            };
            return JSON.stringify(r);
          } catch(e) { return JSON.stringify({err: String(e)}); }
        })()
        """
        preview.evaluateJavaScript(js) { result, error in
            if let error {
                completion("JS ERROR: \(error.localizedDescription)")
            } else {
                completion(String(describing: result))
            }
        }
    }
}
