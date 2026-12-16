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
    /// True when the window can be moved between Mission Control desktops:
    /// either a normal titled window or a local borderless fill (not the
    /// external-display fullscreen mode).
    var canMoveBetweenDesktops: Bool { isWindowedDisplay || (isFilled && !externalPresentation) }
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
        web.setRemoteNav(true)
        web.onNav = { action in
            AppModel.shared.audienceNav(action)
        }
        web.onClickAdvance = { AppModel.shared.advancePresentation() }
        web.onPDFLink = { kind, target in AppModel.shared.handlePDFLink(kind: kind, target: target) }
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
    func setWhiteout(_ on: Bool) { web.setWhiteout(on) }
    func setWhiteCanvas(_ on: Bool) { web.setWhiteCanvas(on) }
    func setLaser(_ on: Bool) { web.setLaser(on) }
    func setLaserStyle(_ style: String, customJSON: String = "{}") { web.setLaserStyle(style, customJSON: customJSON) }
    func setInk(_ on: Bool) { web.setInk(on) }
    func clearInk() { web.clearInk(broadcast: false) }
    func laserAt(_ x: Double, _ y: Double, _ on: Bool) { web.laserAt(x, y, on) }
    func drawInk(x0: Double, y0: Double, x1: Double, y1: Double, color: String, width: Double, brush: String) { web.drawInk(x0: x0, y0: y0, x1: x1, y1: y1, color: color, width: width, brush: brush) }
    func setInkStrokes(_ json: String, slide: Int, white: Bool = false) { web.setInkStrokes(json, slide: slide, white: white) }
    func applyInkMap(_ json: String) { web.setInkMap(json) }
    func setSearchHighlights(_ rects: [CGRect]) { web.setSearchHighlights(rects) }
    func clearSearchHighlights() { web.clearSearchHighlights() }
    func setPDFZoom(_ scale: CGFloat, panX: CGFloat, panY: CGFloat) { web.setPDFZoom(scale, panX: panX, panY: panY) }
    func setBreakOverlay(seconds: Int?) { web.setBreakOverlay(seconds: seconds) }

    func debugEval(_ js: String, completion: @escaping (String) -> Void) {
        web.evaluateJavaScript(js) { result, _ in completion((result as? String) ?? "\(result ?? "nil")") }
    }

    func debugBlackout(_ completion: @escaping (String) -> Void) {
        web.evaluateJavaScript("JSON.stringify({blackout: document.documentElement.classList.contains('muyan-blackout'), whiteout: document.documentElement.classList.contains('muyan-whiteout'), f: Reveal.getIndices().f})") { result, _ in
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
        fillScreen(on: nil, orderFront: true)
    }

    func fillScreen(on targetScreen: NSScreen?, orderFront: Bool) {
        guard let w = window, !isFilled else { return }
        let screen = targetScreen ?? w.screen ?? NSScreen.main
        guard let screen else { return }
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
        if orderFront { w.orderFrontRegardless() }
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

    /// Used when a window is sent to a non-current Mission Control desktop on
    /// the editor's display: make it a borderless fill of that desktop without
    /// ordering it onto the current desktop.
    func enterDedicatedDesktopFullscreen(on screen: NSScreen) {
        guard let w = window else { return }
        if isFilled {
            w.collectionBehavior = [.managed]
            w.setFrame(screen.frame, display: true)
            return
        }
        fillScreen(on: screen, orderFront: false)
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

    /// Fill a whole display, borderless. Operable directly (click / keys /
    /// touch): the webview forwards navigation to the master presenter, so
    /// the audience window stays in sync even when it is the key window.
    func present(on screen: NSScreen) {
        guard let window else { return }
        externalPresentation = true
        teardownFillState()
        window.styleMask = [.borderless]
        window.collectionBehavior = [.fullScreenAuxiliary]
        window.level = .mainMenu + 1
        window.ignoresMouseEvents = false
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
