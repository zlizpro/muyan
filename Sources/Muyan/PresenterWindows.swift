import AppKit
import Foundation
import WebKit

/// Fullscreen audience window: passive follower, no notes/controls.
@MainActor
final class AudienceWindowController: NSWindowController {
    private let web = PreviewWebView()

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
        if let doc = AppModel.shared.document {
            web.push(deck: doc.deck)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.toggleFullScreen(nil)
    }

    func reload(document: Document) {
        web.push(deck: document.deck)
        window?.title = L10n.t("幕演 — 观众窗 — \(document.fileURL.lastPathComponent)", "Muyan — Audience — \(document.fileURL.lastPathComponent)")
    }
}

/// Presenter window: master control. Left = the running deck (keyboard
/// focus), right = next-slide preview + notes + timer + controls.
@MainActor
final class PresenterWindowController: NSWindowController, WKScriptMessageHandler {
    private let deckView = PreviewWebView()
    private let notesLabel = NSTextView()
    private let timerLabel = NSTextField(labelWithString: "00:00")
    private var timerStart = Date()
    private var timer: Timer?
    private var currentSlideIndex = 0

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 760),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered, defer: false)
        window.title = L10n.t("幕演 — 演讲者窗", "Muyan — Presenter")
        window.center()
        super.init(window: window)

        let split = NSSplitView()
        split.isVertical = true
        split.dividerStyle = .thin

        let left = NSView()
        deckView.configure()
        deckView.autoresizingMask = [.width, .height]
        left.addSubview(deckView)
        deckView.frame = left.bounds

        let right = NSView()
        right.wantsLayer = true
        let panel = NSStackView()
        panel.orientation = .vertical
        panel.alignment = .leading
        panel.spacing = 12
        panel.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: L10n.t("NOTES · 当前页", "NOTES · Current slide"))
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        title.textColor = .secondaryLabelColor

        notesLabel.font = .systemFont(ofSize: 14)
        notesLabel.isEditable = false
        notesLabel.drawsBackground = false
        notesLabel.setFrameSize(NSSize(width: 340, height: 200))
        let notesScroll = NSScrollView()
        notesScroll.documentView = notesLabel
        notesScroll.hasVerticalScroller = true
        notesScroll.borderType = .bezelBorder

        timerLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .medium)
        timerLabel.textColor = NSColor(red: 0.25, green: 0.8, blue: 0.55, alpha: 1)

        let buttons = NSStackView(views: [
            NSButton(title: L10n.t("上一页 ←", "← Prev"), target: self, action: #selector(prevSlide)),
            NSButton(title: L10n.t("下一页 →", "Next →"), target: self, action: #selector(nextSlide)),
            NSButton(title: L10n.t("重置计时", "Reset Timer"), target: self, action: #selector(resetTimer)),
        ])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        panel.addArrangedSubview(title)
        panel.addArrangedSubview(notesScroll)
        panel.addArrangedSubview(timerLabel)
        panel.addArrangedSubview(buttons)

        right.addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: right.topAnchor, constant: 14),
            panel.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 14),
            panel.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -14),
            notesScroll.widthAnchor.constraint(equalToConstant: 340),
            notesScroll.heightAnchor.constraint(equalToConstant: 220),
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

    // MARK: - actions

    @objc private func nextSlide() {
        deckView.evaluateJavaScript("Reveal.next()", completionHandler: nil)
    }

    @objc private func prevSlide() {
        deckView.evaluateJavaScript("Reveal.prev()", completionHandler: nil)
    }

    @objc private func resetTimer() {
        timerStart = Date()
        timerLabel.stringValue = "00:00"
    }

    func reload(document: Document) {
        deckView.push(deck: document.deck)
        window?.title = L10n.t("幕演 — 演讲者窗 — \(document.fileURL.lastPathComponent)", "Muyan — Presenter — \(document.fileURL.lastPathComponent)")
        updateNotes(for: document)
    }

    private func updateNotes(for document: Document) {
        let slides = document.deck.slides
        guard currentSlideIndex < slides.count else {
            notesLabel.string = ""
            return
        }
        notesLabel.string = slides[currentSlideIndex].notes.joined(separator: "\n")
        if let next = slides.indices.contains(currentSlideIndex + 1) ? slides[currentSlideIndex + 1].notes : nil,
           !next.isEmpty {
            notesLabel.string += L10n.t("\n\n— 下一页备注 —\n", "\n\n— Next slide notes —\n") + next.joined(separator: "\n")
        }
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

    // MARK: - sync (slidechanged bridge)

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        // reserved (M2 three-window bridge)
    }
}
