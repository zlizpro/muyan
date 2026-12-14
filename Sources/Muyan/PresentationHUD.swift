import AppKit
import Foundation
import WebKit

/// Presentation console that lives INSIDE the editor window: a floating
/// right-hand panel with editable notes, next-slide thumbnail, timer, page
/// number and slide controls. The deck itself is the editor's own preview,
/// so presenting needs no second window on the laptop.
@MainActor
final class PresentationHUD: NSVisualEffectView, NSTextViewDelegate {
    var onPrev: (() -> Void)?
    var onNext: (() -> Void)?
    var onEnd: (() -> Void)?
    var onNoteChanged: ((_ note: String) -> Void)?

    private let notes = NSTextView()
    private let nextView = PreviewWebView()
    private let pageLabel = NSTextField(labelWithString: "1/1")
    private let timerLabel = NSTextField(labelWithString: "00:00")
    private var timerStart = Date()
    private var timer: Timer?
    private var noteTask: Task<Void, Never>?
    private var deckLoaded = false
    private(set) var index = 0
    private var total = 1

    init(width: CGFloat = 360) {
        super.init(frame: NSRect(x: 0, y: 0, width: width, height: 600))
        material = .hudWindow
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func build() {
        let title = NSTextField(labelWithString: L10n.t("演讲控制 · 本机预览", "Presenter · on this screen"))
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        title.textColor = .secondaryLabelColor

        notes.isRichText = false
        notes.drawsBackground = false
        notes.font = .systemFont(ofSize: 13)
        notes.textContainerInset = NSSize(width: 4, height: 6)
        notes.isVerticallyResizable = true
        notes.isHorizontallyResizable = false
        notes.textContainer?.widthTracksTextView = true
        notes.delegate = self
        notes.textColor = .labelColor
        // Fixed-width writing column: the panel is 368 wide, 24 pt of
        // padding, so the notes column is 344. Without pinning the width the
        // text view's container grows past the scroll view and the text
        // appears to be missing.
        let notesWidth: CGFloat = 344
        notes.minSize = NSSize(width: notesWidth, height: 190)
        notes.maxSize = NSSize(width: notesWidth, height: CGFloat.greatestFiniteMagnitude)
        notes.frame = NSRect(x: 0, y: 0, width: notesWidth, height: 190)
        notes.isHorizontallyResizable = false
        notes.textContainer?.containerSize = NSSize(width: notesWidth, height: CGFloat.greatestFiniteMagnitude)
        notes.textContainer?.widthTracksTextView = true
        let notesScroll = NSScrollView()
        notesScroll.documentView = notes
        notesScroll.hasVerticalScroller = true
        notesScroll.drawsBackground = true
        notesScroll.backgroundColor = .textBackgroundColor
        notesScroll.borderType = .noBorder
        notesScroll.wantsLayer = true
        notesScroll.layer?.borderWidth = 1
        notesScroll.layer?.borderColor = NSColor.separatorColor.cgColor
        notesScroll.layer?.cornerRadius = 6
        notesScroll.layer?.masksToBounds = true

        let nextTitle = NSTextField(labelWithString: L10n.t("下一页", "Next slide"))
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

        timerLabel.font = .monospacedDigitSystemFont(ofSize: 20, weight: .medium)
        timerLabel.textColor = NSColor(red: 0.25, green: 0.8, blue: 0.55, alpha: 1)
        pageLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        pageLabel.textColor = .secondaryLabelColor
        let status = NSStackView(views: [timerLabel, pageLabel])
        status.orientation = .horizontal
        status.spacing = 12

        let prev = NSButton(title: L10n.t("上一页 ←", "← Prev"), target: self, action: #selector(prevTapped))
        let next = NSButton(title: L10n.t("下一页 →", "Next →"), target: self, action: #selector(nextTapped))
        let end = NSButton(title: L10n.t("结束演讲", "End Talk"), target: self, action: #selector(endTapped))
        let buttons = NSStackView(views: [prev, next, end])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let stack = NSStackView(views: [title, notesScroll, nextTitle, nextBox, status, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -12),
            notesScroll.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notesScroll.heightAnchor.constraint(equalToConstant: 190),
            nextBox.widthAnchor.constraint(equalToConstant: 320),
            nextBox.heightAnchor.constraint(equalToConstant: 180),
            nextView.leadingAnchor.constraint(equalTo: nextBox.leadingAnchor),
            nextView.trailingAnchor.constraint(equalTo: nextBox.trailingAnchor),
            nextView.topAnchor.constraint(equalTo: nextBox.topAnchor),
            nextView.bottomAnchor.constraint(equalTo: nextBox.bottomAnchor),
        ])
    }

    // MARK: - state

    func update(deck: MarkdownDeck, index: Int, forceNotes: Bool) {
        self.index = index
        total = max(1, deck.slides.count)
        pageLabel.stringValue = "\(min(index + 1, total))/\(total)"
        if forceNotes || window?.firstResponder !== notes {
            notes.string = deck.slides.indices.contains(index)
                ? deck.slides[index].notes.joined(separator: "\n") : ""
        }
        let target = min(index + 1, total - 1)
        if deckLoaded {
            nextView.goToSlide(target)
        } else {
            nextView.push(deck: deck, jumpTo: target)
            deckLoaded = true
        }
    }

    func startTimer() {
        timerStart = Date()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let secs = Int(Date().timeIntervalSince(self.timerStart))
                self.timerLabel.stringValue = String(format: "%02d:%02d", secs / 60, secs % 60)
            }
        }
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    func focusNotes() { window?.makeFirstResponder(notes) }

    func debugNotesInfo() -> String {
        let scroll = notes.enclosingScrollView
        return "notesLen=\(notes.string.count) notesW=\(Int(notes.frame.width)) scrollW=\(Int(scroll?.frame.width ?? -1)) hudW=\(Int(frame.width)) hudH=\(Int(frame.height))"
    }

    func debugSetNote(_ text: String) {
        notes.string = text
        textDidChange(Notification(name: NSText.didChangeNotification, object: notes))
    }

    // MARK: - actions

    @objc private func prevTapped() { onPrev?() }
    @objc private func nextTapped() { onNext?() }
    @objc private func endTapped() { onEnd?() }

    func textDidChange(_ notification: Notification) {
        guard (notification.object as? NSTextView) === notes else { return }
        noteTask?.cancel()
        let text = notes.string
        noteTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled, self != nil else { return }
            self?.onNoteChanged?(text)
        }
    }
}
