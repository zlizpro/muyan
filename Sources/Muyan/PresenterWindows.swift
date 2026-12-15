import AppKit
import Foundation
import WebKit

/// Fullscreen audience window: passive follower, no notes/controls.
@MainActor
final class AudienceWindowController: NSWindowController, NSWindowDelegate {
    private let web: PreviewWebView = {
        let v = PreviewWebView()
        v.probeTag = "audience"
        return v
    }()
    private var currentIndex = 0
    var currentPageIndex: Int { currentIndex }
    private var isFilled = false
    private var savedWindowedFrame: NSRect?
    private var fillEscMonitor: Any?
    private var hoverBar: AudienceHoverBar?
    private var externalPresentation = false
    var isFullScreenFilled: Bool { isFilled }
    var isExternalFullscreen: Bool { externalPresentation }
    func debugFillState() -> String {
        "filled=\(isFilled) level=\(window?.level.rawValue ?? -1) hoverButtonsHidden=\(hoverBar?.debugButtonsHidden ?? true) hoverBar=\(hoverBar != nil) external=\(externalPresentation)"
    }

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1280, height: 720),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = L10n.t("幕演 — 观众窗", "Muyan — Audience")
        window.titleVisibility = .hidden
        window.center()
        super.init(window: window)
        web.configure()
        web.autoresizingMask = [.width, .height]
        web.frame = window.contentView!.bounds
        window.contentView!.addSubview(web)
        window.delegate = self
        web.setClickAdvance(true)
        web.onClickAdvance = { AppModel.shared.advancePresentation() }
        if let doc = AppModel.shared.document {
            web.push(deck: doc.deck)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func goToSlide(_ index: Int, fragment: Int) {
        currentIndex = index
        web.goToSlide(index, fragment: fragment)
    }

    func setBlackout(_ on: Bool) { web.setBlackout(on) }
    func setLaser(_ on: Bool) { web.setLaser(on) }
    func setInk(_ on: Bool) { web.setInk(on) }
    func clearInk() { web.clearInk(broadcast: false) }
    func laserAt(_ x: Double, _ y: Double, _ on: Bool) { web.laserAt(x, y, on) }
    func drawInk(x0: Double, y0: Double, x1: Double, y1: Double, color: String, width: Double) { web.drawInk(x0: x0, y0: y0, x1: x1, y1: y1, color: color, width: width) }
    func setInkStrokes(_ json: String) { web.setInkStrokes(json) }

    func debugEval(_ js: String, completion: @escaping (String) -> Void) {
        web.evaluateJavaScript(js) { result, _ in completion((result as? String) ?? "\(result ?? "nil")") }
    }

    func debugBlackout(_ completion: @escaping (String) -> Void) {
        web.evaluateJavaScript("JSON.stringify({blackout: document.documentElement.classList.contains('muyan-blackout'), f: Reveal.getIndices().f})") { result, _ in
            completion((result as? String) ?? "err")
        }
    }

    func debugFragmentState(_ completion: @escaping (String) -> Void) {
        web.evaluateJavaScript("JSON.stringify({idx: Reveal.getIndices(), visible: document.querySelectorAll('.fragment.visible').length})") { result, _ in
            completion((result as? String) ?? "err")
        }
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        // Manual open: fill the window's current screen without entering a
        // native fullscreen Space (that blacks out the other display when
        // "Displays have separate Spaces" is off).
        if let screen = window?.screen ?? NSScreen.main {
            present(on: screen)
        }
    }

    /// True while shown as a normal window (single-display mode).
    var isWindowedDisplay: Bool {
        guard let w = window else { return false }
        // Note: .borderless is the empty option set, so "contains(.borderless)"
        // is always true — test for the titled style instead.
        return w.styleMask.contains(.titled)
    }

    /// Single-display mode: show the audience view as a normal, movable,
    /// resizable window (not borderless fullscreen, which would bury the
    /// presenter's editor/HUD). Top-right corner, 16:9, clear of the HUD.
    func presentWindowed(on screen: NSScreen) {
        guard let window else { return }
        externalPresentation = false
        teardownFillState()
        window.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
        window.title = L10n.t("幕演 — 观众窗", "Muyan — Audience")
        // Show the title bar so the window can be dragged between desktops.
        window.titleVisibility = .visible
        window.titlebarAppearsTransparent = false
        window.level = .floating
        window.ignoresMouseEvents = false
        // Belongs to ONE desktop/space; the user decides which.
        window.collectionBehavior = [.managed]
        let visible = screen.visibleFrame
        let w = round(min(visible.width * 0.42, visible.height * 0.42 * 16 / 9))
        let h = round(w * 9 / 16)
        let frame = NSRect(
            x: visible.maxX - w - 20,
            y: visible.minY + 20,
            width: w, height: h)
        window.setFrame(frame, display: true)
        window.orderFrontRegardless()
        hookZoomButton()
    }

    /// Clicking the green zoom button (or View menu) makes the audience view
    /// truly edge-to-edge borderless fullscreen on its screen — no titlebar,
    /// no native fullscreen Space. Esc or the same command restores the window.
    private func hookZoomButton() {
        guard let zoom = window?.standardWindowButton(.zoomButton) else { return }
        zoom.target = self
        zoom.action = #selector(audienceZoomPressed)
    }

    @objc private func audienceZoomPressed() {
        toggleFill()
    }

    func toggleFill() {
        if isFilled { exitFill() } else if isWindowedDisplay { fillScreen() }
    }

    private func teardownFillState() {
        isFilled = false
        if let m = fillEscMonitor {
            NSEvent.removeMonitor(m)
            fillEscMonitor = nil
        }
        savedWindowedFrame = nil
        hoverBar?.removeFromSuperview()
        hoverBar = nil
    }

    private func installHoverBarIfNeeded() {
        guard hoverBar == nil, let w = window, let content = w.contentView else { return }
        let bar = AudienceHoverBar(frame: NSRect(x: 0, y: content.bounds.height - 44,
                                                 width: content.bounds.width, height: 44))
        bar.autoresizingMask = [.width, .minYMargin]
        bar.makeButtons(onClose: { [weak self] in self?.window?.close() },
                        onExitFullscreen: { [weak self] in self?.exitFill() },
                        onHoverChange: { [weak bar] hovering in
                            bar?.setHovering(hovering)
                        })
        content.addSubview(bar, positioned: .above, relativeTo: nil)
        hoverBar = bar
    }

    func fillScreen() {
        guard let w = window, let screen = w.screen ?? NSScreen.main, !isFilled else { return }
        savedWindowedFrame = w.frame
        isFilled = true
        externalPresentation = false
        w.styleMask = [.borderless]
        // Above the system menu bar so fullscreen is truly edge-to-edge;
        // top-edge hover controls replace the menu bar / traffic lights.
        w.level = .mainMenu + 1
        w.ignoresMouseEvents = false
        w.collectionBehavior = [.managed]
        w.setFrame(screen.frame, display: true)
        w.orderFrontRegardless()
        installHoverBarIfNeeded()
        if w.styleMask.contains(.titled) == false {
            fillEscMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard event.keyCode == 53 else { return event }
                var consumed = false
                MainActor.assumeIsolated {
                    consumed = self?.exitFillIfNeeded() == true
                }
                return consumed ? nil : event
            }
        }
    }

    /// Returns true if it was filled fullscreen and has now been restored.
    @discardableResult
    func exitFillIfNeeded() -> Bool {
        guard isFilled else { return false }
        exitFill()
        return true
    }

    func exitFill() {
        guard let w = window, isFilled else { return }
        let restoreFrame = savedWindowedFrame
        teardownFillState()
        w.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
        w.title = L10n.t("幕演 — 观众窗", "Muyan — Audience")
        w.titleVisibility = .visible
        w.titlebarAppearsTransparent = false
        w.level = .floating
        w.ignoresMouseEvents = false
        w.collectionBehavior = [.managed]
        if let f = restoreFrame { w.setFrame(f, display: true) }
        w.orderFrontRegardless()
        hookZoomButton()
    }

    func windowShouldZoom(_ window: NSWindow, toFrame newFrame: NSRect) -> Bool {
        if window === self.window, isWindowedDisplay, !isFilled {
            fillScreen()
            return false
        }
        return true
    }

    /// Fill a whole display, borderless and click-through, so the presenter
    /// window on the other screen stays visible and keeps keyboard focus.
    func present(on screen: NSScreen) {
        guard let window else { return }
        externalPresentation = true
        teardownFillState()
        window.styleMask = [.borderless]
        window.collectionBehavior = [.fullScreenAuxiliary]
        window.level = .mainMenu + 1
        window.ignoresMouseEvents = true
        window.setFrame(screen.frame, display: true)
        window.orderFrontRegardless()
    }

    /// Move the window to whatever desktop/space is active right now.
    func moveToActiveSpace() {
        guard let window else { return }
        let wasVisible = window.isVisible
        if wasVisible { window.orderOut(nil) }
        window.collectionBehavior = [.moveToActiveSpace]
        window.orderFrontRegardless()
        // Keep it anchored to that space afterwards.
        window.collectionBehavior = [.managed]
    }

    /// Restore a normal window so the controller can be reused later.
    func leavePresentationStyle() {
        guard let window else { return }
        externalPresentation = false
        teardownFillState()
        window.styleMask = [.titled, .closable, .resizable, .fullSizeContentView]
        window.level = .normal
        window.ignoresMouseEvents = false
        window.collectionBehavior = [.managed]
    }

    // Note: do NOT hide the cursor. CGDisplayHideCursor's display argument is
    // not honoured consistently — it hides the pointer on every screen, which
    // leaves the presenter stranded without a mouse.

    func windowWillClose(_ notification: Notification) {
        AppModel.shared.audienceWindowWillClose()
    }

    func reload(document: Document) {
        web.push(deck: document.deck)
        window?.title = L10n.t("幕演 — 观众窗 — \(document.fileURL.lastPathComponent)", "Muyan — Audience — \(document.fileURL.lastPathComponent)")
    }

    /// New deck content (keeps the audience's current page).
    func pushDeck(_ deck: MarkdownDeck) {
        web.push(deck: deck, jumpTo: currentIndex)
    }

    /// Presenter moved: mirror the page (no re-render, no notes).
    func goTo(_ index: Int) {
        currentIndex = index
        web.goToSlide(index)
    }

    /// Smoke hook: current slide index inside the audience webview.
    func debugIndex(_ completion: @escaping (String) -> Void) {
        web.evaluateJavaScript("JSON.stringify(window.Muyan ? Muyan.current : 'none')") { result, _ in
            completion((result as? String) ?? "err")
        }
    }
}

/// Presenter window: master control. Left = the running deck (keyboard
/// focus), right = editable notes + next-slide notes + timer + controls.
@MainActor
final class PresenterWindowController: NSWindowController, NSTextViewDelegate, NSWindowDelegate {
    private let deckView = PreviewWebView()
    /// Live thumbnail of the upcoming slide (second webview, same deck).
    private let nextView = PreviewWebView()
    private let notesLabel = NSTextView()
    private let nextNotesLabel = NSTextField(wrappingLabelWithString: "")
    private let pageLabel = NSTextField(labelWithString: "1/1")
    private let timerLabel = NSTextField(labelWithString: "00:00")
    private var timerStart = Date()
    private var timer: Timer?
    private var currentSlideIndex = 0
    private var totalSlides = 1
    private var noteTask: Task<Void, Never>?
    var currentIndex: Int { currentSlideIndex }
    private var savedFrame: NSRect?
    private var quickTask: Task<Void, Never>?
    private var quickContainer: NSView?
    private let quickEditor = NSTextView()
    private var quickVisible = false
    private var escMonitor: Any?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 760),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered, defer: false)
        window.title = L10n.t("幕演 — 演讲者窗", "Muyan — Presenter")
        window.contentMinSize = NSSize(width: 900, height: 600)
        window.center()
        super.init(window: window)
        window.delegate = self

        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin

        let left = NSView()
        deckView.configure()
        deckView.autoresizingMask = [.width, .height]
        left.addSubview(deckView)
        deckView.frame = left.bounds
        deckView.onSlideChanged = { [weak self] h, _ in
            self?.handleSlideChanged(h)
        }
        deckView.onFragmentChanged = { h, f in
            AppModel.shared.presenterFragmentMoved(slide: h, fragment: f)
        }
        deckView.onClickAdvance = {
            AppModel.shared.advancePresentation()
        }
        deckView.onLaserMoved = { x, y, on in
            AppModel.shared.presenterLaserMoved(x: x, y: y, on: on)
        }
        deckView.onInkSegment = { x0, y0, x1, y1, color, width in
            AppModel.shared.presenterInkSegment(x0: x0, y0: y0, x1: x1, y1: y1, color: color, width: width)
        }
        deckView.onInkClear = { AppModel.shared.presenterClearInk() }
        deckView.onInkRedraw = { json in AppModel.shared.presenterInkRedraw(json: json) }
        deckView.setClickAdvance(true)

        let right = NSView()
        right.wantsLayer = true
        let panel = NSStackView()
        panel.orientation = .vertical
        panel.alignment = .leading
        panel.spacing = 10
        panel.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: L10n.t("NOTES · 当前页（可直接编辑）", "NOTES · Current slide (editable)"))
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        title.textColor = .secondaryLabelColor

        notesLabel.font = .systemFont(ofSize: 14)
        notesLabel.isEditable = true
        notesLabel.delegate = self
        notesLabel.drawsBackground = false
        notesLabel.setFrameSize(NSSize(width: 340, height: 200))
        let notesScroll = NSScrollView()
        notesScroll.documentView = notesLabel
        notesScroll.hasVerticalScroller = true
        notesScroll.borderType = .bezelBorder

        let nextTitle = NSTextField(labelWithString: L10n.t("下一页预览", "Next slide"))
        nextTitle.font = .systemFont(ofSize: 11, weight: .semibold)
        nextTitle.textColor = .secondaryLabelColor

        nextView.configure()
        nextView.translatesAutoresizingMaskIntoConstraints = false
        let nextBox = NSView()
        nextBox.wantsLayer = true
        nextBox.layer?.borderWidth = 1
        nextBox.layer?.borderColor = NSColor.separatorColor.cgColor
        nextBox.translatesAutoresizingMaskIntoConstraints = false
        nextBox.addSubview(nextView)
        NSLayoutConstraint.activate([
            nextBox.widthAnchor.constraint(equalToConstant: 320),
            nextBox.heightAnchor.constraint(equalToConstant: 180),
            nextView.leadingAnchor.constraint(equalTo: nextBox.leadingAnchor),
            nextView.trailingAnchor.constraint(equalTo: nextBox.trailingAnchor),
            nextView.topAnchor.constraint(equalTo: nextBox.topAnchor),
            nextView.bottomAnchor.constraint(equalTo: nextBox.bottomAnchor),
        ])

        nextNotesLabel.font = .systemFont(ofSize: 11)
        nextNotesLabel.textColor = .secondaryLabelColor
        nextNotesLabel.preferredMaxLayoutWidth = 340

        timerLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .medium)
        timerLabel.textColor = NSColor(red: 0.25, green: 0.8, blue: 0.55, alpha: 1)

        pageLabel.font = .monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        pageLabel.textColor = .secondaryLabelColor

        let statusRow = NSStackView(views: [timerLabel, pageLabel])
        statusRow.orientation = .horizontal
        statusRow.spacing = 12

        let buttons = NSStackView(views: [
            NSButton(title: L10n.t("上一页 ←", "← Prev"), target: self, action: #selector(prevSlide)),
            NSButton(title: L10n.t("下一页 →", "Next →"), target: self, action: #selector(nextSlide)),
            NSButton(title: L10n.t("重置计时", "Reset Timer"), target: self, action: #selector(resetTimer)),
            NSButton(title: L10n.t("结束演讲", "End Talk"), target: self, action: #selector(endTalk)),
        ])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        panel.addArrangedSubview(title)
        panel.addArrangedSubview(notesScroll)
        panel.addArrangedSubview(nextTitle)
        panel.addArrangedSubview(nextBox)
        panel.addArrangedSubview(nextNotesLabel)
        panel.addArrangedSubview(statusRow)
        panel.addArrangedSubview(buttons)

        right.addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: right.topAnchor, constant: 14),
            panel.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 14),
            panel.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -14),
            notesScroll.widthAnchor.constraint(equalToConstant: 340),
            notesScroll.heightAnchor.constraint(equalToConstant: 220),
            nextNotesLabel.widthAnchor.constraint(equalToConstant: 340),
            buttons.leadingAnchor.constraint(equalTo: panel.leadingAnchor),
        ])

        split.addSubview(left)
        split.addSubview(right)
        window.contentView = split
        split.setPosition(780, ofDividerAt: 0)

        startTimer()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeFirstResponder(deckView)
    }

    func advance() {
        deckView.evaluateJavaScript("Reveal.next()", completionHandler: nil)
    }

    func setBlackout(_ on: Bool) { deckView.setBlackout(on) }
    func setLaser(_ on: Bool) { deckView.setLaser(on) }
    func setInk(_ on: Bool) { deckView.setInk(on) }
    func clearInk() { deckView.clearInk(broadcast: false) }
    func setInkStyle(color: String, width: Double) { deckView.setInkStyle(color: color, width: width) }
    func isTextEditing() -> Bool { window?.firstResponder is NSTextView }

    func debugEval(_ js: String, completion: @escaping (String) -> Void) {
        deckView.evaluateJavaScript(js) { result, _ in
            completion((result as? String) ?? "\(result ?? "nil")")
        }
    }

    // MARK: - actions

    @objc private func nextSlide() {
        deckView.evaluateJavaScript("Reveal.next()", completionHandler: nil)
    }

    @objc private func prevSlide() {
        deckView.evaluateJavaScript("Reveal.prev()", completionHandler: nil)
    }

    @objc private func endTalk() { AppModel.shared.endPresentation() }

    @objc private func resetTimer() {
        timerStart = Date()
        timerLabel.stringValue = "00:00"
    }

    func reload(document: Document) {
        deckView.push(deck: document.deck)
        totalSlides = max(1, document.deck.slides.count)
        nextView.push(deck: document.deck, jumpTo: nextTargetIndex())
        window?.title = L10n.t("幕演 — 演讲者窗 — \(document.fileURL.lastPathComponent)", "Muyan — Presenter — \(document.fileURL.lastPathComponent)")
        updatePageLabel()
        refreshNotesFromDocument()
    }

    /// New deck content from the editor (keeps the presenter's page).
    func pushDeck(_ deck: MarkdownDeck) {
        totalSlides = max(1, deck.slides.count)
        deckView.push(deck: deck, jumpTo: currentSlideIndex)
        nextView.push(deck: deck, jumpTo: nextTargetIndex())
        updatePageLabel()
        // Don't stomp the notes box while the presenter is typing into it.
        if window?.firstResponder !== notesLabel {
            refreshNotesFromDocument()
        }
    }

    // MARK: - slide sync

    private func handleSlideChanged(_ h: Int) {
        guard h != currentSlideIndex else { return }
        currentSlideIndex = h
        updatePageLabel()
        nextView.goToSlide(nextTargetIndex())
        refreshNotesFromDocument()
        AppModel.shared.presenterMoved(to: h)
    }

    private func nextTargetIndex() -> Int {
        min(currentSlideIndex + 1, max(0, totalSlides - 1))
    }

    private func updatePageLabel() {
        pageLabel.stringValue = "\(min(currentSlideIndex + 1, totalSlides))/\(totalSlides)"
    }

    private func refreshNotesFromDocument() {
        guard let doc = AppModel.shared.document else { return }
        let slides = doc.deck.slides
        guard slides.indices.contains(currentSlideIndex) else {
            notesLabel.string = ""
            nextNotesLabel.stringValue = ""
            return
        }
        notesLabel.string = slides[currentSlideIndex].notes.joined(separator: "\n")
        if slides.indices.contains(currentSlideIndex + 1) {
            let next = slides[currentSlideIndex + 1].notes.joined(separator: "\n")
            nextNotesLabel.stringValue = next.isEmpty
                ? ""
                : L10n.t("下一页：", "Next slide: ") + next
        } else {
            nextNotesLabel.stringValue = ""
        }
    }

    // MARK: - notes editing (write-back)

    func textDidChange(_ notification: Notification) {
        if (notification.object as? NSTextView) === quickEditor {
            quickTask?.cancel()
            let text = quickEditor.string
            quickTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: 350_000_000)
                guard !Task.isCancelled, self != nil else { return }
                AppModel.shared.updateTextFromPresenter(text)
            }
            return
        }
        guard (notification.object as? NSTextView) === notesLabel else { return }
        noteTask?.cancel()
        let index = currentSlideIndex
        let text = notesLabel.string
        noteTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled, self != nil else { return }
            AppModel.shared.applyNote(slideIndex: index, note: text)
        }
    }

    func windowWillClose(_ notification: Notification) {
        AppModel.shared.presenterWindowWillClose()
    }

    /// Borderless fill of one screen — looks fullscreen but is a normal
    /// window, so the other display keeps its desktop (no Space switch).
    func applyFill(_ fill: Bool, screen: NSScreen?) {
        guard let window else { return }
        if fill {
            if savedFrame == nil { savedFrame = window.frame }
            window.styleMask = [.borderless]
            window.level = .mainMenu + 1
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            if let screen { window.setFrame(screen.frame, display: true) }
            window.makeKeyAndOrderFront(nil)
        } else {
            window.styleMask = [.titled, .closable, .resizable]
            window.level = .normal
            window.collectionBehavior = [.managed]
            if let frame = savedFrame {
                window.setFrame(frame, display: true)
                savedFrame = nil
            }
        }
    }

    // MARK: - quick-edit panel (⌘E)

    func toggleQuickEdit() {
        if quickVisible { hideQuickEdit() } else { showQuickEdit() }
    }

    private func buildQuickPanel() {
        guard let content = window?.contentView else { return }
        let container = NSView()
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor(calibratedWhite: 0.09, alpha: 0.97).cgColor
        container.frame = NSRect(x: 0, y: 0,
                                 width: max(360, content.bounds.width * 0.46),
                                 height: content.bounds.height)
        container.autoresizingMask = [.height, .maxXMargin]

        quickEditor.isRichText = false
        quickEditor.allowsUndo = true
        quickEditor.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        quickEditor.textColor = NSColor(calibratedWhite: 0.92, alpha: 1)
        quickEditor.backgroundColor = .clear
        quickEditor.insertionPointColor = .white
        quickEditor.textContainerInset = NSSize(width: 10, height: 12)
        quickEditor.isVerticallyResizable = true
        quickEditor.isHorizontallyResizable = false
        quickEditor.textContainer?.widthTracksTextView = true
        quickEditor.delegate = self

        let scroll = NSScrollView(frame: container.bounds)
        scroll.autoresizingMask = [.width, .height]
        scroll.documentView = quickEditor
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        quickEditor.frame = scroll.bounds
        container.addSubview(scroll)
        container.isHidden = true
        content.addSubview(container, positioned: .above, relativeTo: nil)
        quickContainer = container
    }

    private func showQuickEdit() {
        if quickContainer == nil { buildQuickPanel() }
        guard let container = quickContainer else { return }
        container.isHidden = false
        quickVisible = true
        quickEditor.string = AppModel.shared.editorWindow?.currentText() ?? ""
        if let off = MarkdownPipeline.slideStartOffset(currentSlideIndex, in: quickEditor.string) {
            quickEditor.setSelectedRange(NSRange(location: off, length: 0))
            quickEditor.scrollRangeToVisible(NSRange(location: off, length: 1))
        }
        window?.makeFirstResponder(quickEditor)
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Esc
                self.hideQuickEdit()
                return nil
            }
            return event
        }
    }

    private func hideQuickEdit() {
        quickContainer?.isHidden = true
        quickVisible = false
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        window?.makeFirstResponder(deckView)
    }

    // MARK: - smoke hooks

    func debugMove(to index: Int) {
        deckView.evaluateJavaScript("Reveal.slide(\(index))", completionHandler: nil)
    }

    func debugQuickTest() {
        toggleQuickEdit()
        quickEditor.string += "\n\nQUICK-TEST 面板"
        textDidChange(Notification(name: NSText.didChangeNotification, object: quickEditor))
    }

    func debugSetNotes(_ text: String) {
        notesLabel.string = text
        textDidChange(Notification(name: NSText.didChangeNotification, object: notesLabel))
    }

    func debugButtonTitles() -> [String] {
        var out: [String] = []
        func walk(_ view: NSView) {
            if let button = view as? NSButton { out.append(button.title) }
            view.subviews.forEach(walk)
        }
        if let content = window?.contentView { walk(content) }
        return out
    }

    func debugNextInfo(_ completion: @escaping (String) -> Void) {
        nextView.evaluateJavaScript("JSON.stringify(window.Muyan ? Muyan.current : 'none')") { result, _ in
            completion((result as? String) ?? "err")
        }
    }

    func debugInfo() -> String {
        "page=\(pageLabel.stringValue) idx=\(currentSlideIndex) notes=\(notesLabel.string.count)"
    }

    // MARK: - timer

    private func startTimer() {
        timerStart = Date()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let secs = Int(Date().timeIntervalSince(self.timerStart))
                self.timerLabel.stringValue = String(format: "%02d:%02d", secs / 60, secs % 60)
            }
        }
    }
}


/// Invisible 44pt strip at the top of the borderless local fullscreen audience
/// window. Hovering reveals macOS-style close / exit-fullscreen buttons.
final class AudienceHoverBar: NSView {
    private var onHoverChange: ((Bool) -> Void)?
    private var onClose: (() -> Void)?
    private var onExit: (() -> Void)?
    private var closeButton: NSButton?
    private var exitButton: NSButton?
    private var tracking: NSTrackingArea?
    private var hovering = false
    var debugButtonsHidden: Bool { closeButton?.isHidden ?? true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func makeButtons(onClose: @escaping () -> Void, onExitFullscreen: @escaping () -> Void,
                     onHoverChange: @escaping (Bool) -> Void) {
        self.onClose = onClose
        self.onExit = onExitFullscreen
        self.onHoverChange = onHoverChange
        let close = makeDot(color: NSColor(red: 1.0, green: 0.37, blue: 0.34, alpha: 1), title: "×", action: #selector(closeTapped))
        let exit = makeDot(color: NSColor(red: 0.16, green: 0.78, blue: 0.35, alpha: 1), title: "⤢", action: #selector(exitTapped))
        closeButton = close
        exitButton = exit
        addSubview(close)
        addSubview(exit)
        close.frame = NSRect(x: 14, y: 13, width: 18, height: 18)
        exit.frame = NSRect(x: 40, y: 13, width: 18, height: 18)
        close.isHidden = true
        exit.isHidden = true
    }

    private func makeDot(color: NSColor, title: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.isBordered = false
        b.wantsLayer = true
        b.layer?.backgroundColor = color.cgColor
        b.layer?.cornerRadius = 9
        b.attributedTitle = NSAttributedString(string: title, attributes: [
            .foregroundColor: NSColor.white,
            .font: NSFont.systemFont(ofSize: 12, weight: .bold),
        ])
        b.toolTip = title == "×" ? L10n.t("关闭观众窗", "Close audience window") : L10n.t("退出全屏", "Exit fullscreen")
        return b
    }

    @objc private func closeTapped() { onClose?() }
    @objc private func exitTapped() { onExit?() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) {
        setHovering(true)
    }

    override func mouseExited(with event: NSEvent) {
        setHovering(false)
    }

    func setHovering(_ on: Bool) {
        guard on != hovering else { return }
        hovering = on
        onHoverChange?(on)
        closeButton?.isHidden = !on
        exitButton?.isHidden = !on
        layer?.backgroundColor = on
            ? NSColor(white: 0.08, alpha: 0.55).cgColor
            : NSColor.clear.cgColor
    }
}
