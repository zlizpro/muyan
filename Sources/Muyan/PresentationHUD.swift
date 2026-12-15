import AppKit
import Foundation
import WebKit

/// Presentation console that lives INSIDE the editor window as a real
/// sidebar (not an overlay): the live preview keeps its own space, so what
/// the presenter sees is exactly the slide. Contains a large status line,
/// flexible notes editor, clean next-slide thumbnail and slide controls.
@MainActor
final class PresentationHUD: NSView, NSTextFieldDelegate {
    var onPrev: (() -> Void)?
    var onNext: (() -> Void)?
    var onEnd: (() -> Void)?
    var onNoteChanged: ((_ note: String) -> Void)?
    var spaceLister: (() -> [DesktopSpaces.Space])?
    var displayLister: (() -> [DesktopSpaces.Display])?
    var onMoveAudienceToSpace: ((UInt64) -> Void)?
    var onMoveAudienceToDisplay: ((UInt32) -> Void)?
    var onBlackout: (() -> Void)?
    var onToggleOverview: (() -> Void)?
    var onToggleInk: (() -> Void)?
    var onToggleLaser: (() -> Void)?

    private let notes = NSTextField()
    private let nextView: PreviewWebView = {
        let v = PreviewWebView()
        v.probeTag = "hud-thumb"
        return v
    }()
    private var editSlideButton: NSButton?
    private var moveSpaceButton: NSButton?
    private var titleLabel: NSTextField?
    private var nextTitleLabel: NSTextField?
    private var prevButton: NSButton?
    private var nextButton: NSButton?
    private var endButton: NSButton?
    private var blackoutButton: NSButton?
    private var overviewButton: NSButton?
    private var inkButton: NSButton?
    private var laserButton: NSButton?
    private var pauseButton: NSButton?
    private var resetButton: NSButton?
    private var targetButton: NSButton?
    private weak var nextBoxView: NSView?
    private let pageLabel = NSTextField(labelWithString: "1/1")
    private let timerLabel = NSTextField(labelWithString: "00:00")
    private var timerStart = Date()
    private var timerAccumulated: TimeInterval = 0
    private var timerRunning = false
    private var timerTarget = 0
    private var timer: Timer?
    private var noteTask: Task<Void, Never>?
    private var deckLoaded = false
    private(set) var index = 0
    private var total = 1

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 320, height: 700))
        wantsLayer = true
        refreshColors()
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func makeToolButton(title: String, symbol: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        b.imagePosition = .imageAbove
        b.imageScaling = .scaleProportionallyDown
        b.bezelStyle = .rounded
        b.controlSize = .regular
        b.font = .systemFont(ofSize: 11, weight: .medium)
        b.lineBreakMode = .byTruncatingTail
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 48).isActive = true
        return b
    }

    private func build() {
        let title = NSTextField(labelWithString: L10n.t("演讲控制", "Presenter"))
        titleLabel = title
        title.font = .systemFont(ofSize: 11, weight: .semibold)
        title.textColor = .secondaryLabelColor
        let titleSpacer = NSView()
        titleSpacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let moveBtn = NSButton(title: L10n.t("⇥ 移动…", "⇥ Move…"), target: self, action: #selector(showMoveMenu(_:)))
        moveBtn.bezelStyle = .rounded
        moveBtn.controlSize = .small
        moveBtn.font = .systemFont(ofSize: 11, weight: .medium)
        moveBtn.toolTip = L10n.t("把观众窗移到某块显示器或某个桌面", "Move the audience window to a display or desktop")
        moveSpaceButton = moveBtn
        let overviewBtn = makeToolButton(title: L10n.t("总览", "Overview"),
                                         symbol: "rectangle.grid.2x2",
                                         action: #selector(overviewTapped))
        overviewButton = overviewBtn
        let inkBtn = makeToolButton(title: L10n.t("画笔", "Ink"),
                                    symbol: "pencil.tip",
                                    action: #selector(inkTapped))
        inkBtn.setButtonType(.pushOnPushOff)
        inkButton = inkBtn
        let laserBtn = makeToolButton(title: L10n.t("激光", "Laser"),
                                      symbol: "smallcircle.filled.circle",
                                      action: #selector(laserTapped))
        laserBtn.setButtonType(.pushOnPushOff)
        laserButton = laserBtn
        let black = makeToolButton(title: L10n.t("黑屏", "Black"),
                                   symbol: "rectangle.fill",
                                   action: #selector(blackoutTapped))
        black.setButtonType(.pushOnPushOff)
        blackoutButton = black
        let toolRow = NSStackView(views: [overviewBtn, inkBtn, laserBtn, black])
        toolRow.orientation = .horizontal
        toolRow.distribution = .fillEqually
        toolRow.spacing = 6
        let headerRow = NSStackView(views: [title, titleSpacer, moveBtn])
        headerRow.orientation = .horizontal

        pageLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        pageLabel.textColor = .labelColor
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .medium)
        timerLabel.textColor = NSColor(red: 0.16, green: 0.68, blue: 0.45, alpha: 1)
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let pause = NSButton(title: "⏸", target: self, action: #selector(toggleTimerPause))
        pause.isBordered = false
        pause.font = .systemFont(ofSize: 12)
        pause.toolTip = L10n.t("暂停 / 继续计时", "Pause / resume timer")
        pauseButton = pause
        let reset = NSButton(title: "↺", target: self, action: #selector(resetTimerTapped))
        reset.isBordered = false
        reset.font = .systemFont(ofSize: 12)
        reset.toolTip = L10n.t("重置计时", "Reset timer")
        resetButton = reset
        let target = NSButton(title: "◎", target: self, action: #selector(showTimerTargetMenu(_:)))
        target.isBordered = false
        target.font = .systemFont(ofSize: 12)
        target.toolTip = L10n.t("设置目标时长", "Timer target")
        targetButton = target
        for btn in [pause, reset, target] {
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.font = .systemFont(ofSize: 14)
            btn.widthAnchor.constraint(equalToConstant: 26).isActive = true
            btn.heightAnchor.constraint(equalToConstant: 26).isActive = true
        }
        let statusRow = NSStackView(views: [pageLabel, spacer, pause, timerLabel, reset, target])
        statusRow.orientation = .horizontal
        statusRow.alignment = .centerY

        // Notes: the flexible region — it absorbs all leftover height.
        // NSTextField (multiline, wrapping) is used instead of NSTextView:
        // the text view never painted inside this panel on macOS 27.
        notes.isEditable = true
        notes.isSelectable = true
        notes.isBezeled = true
        notes.bezelStyle = .squareBezel
        notes.drawsBackground = true
        notes.backgroundColor = .textBackgroundColor
        notes.font = .systemFont(ofSize: 13)
        notes.textColor = .labelColor
        notes.usesSingleLineMode = false
        notes.lineBreakMode = .byWordWrapping
        notes.cell?.wraps = true
        notes.cell?.isScrollable = false
        notes.maximumNumberOfLines = 0
        notes.placeholderString = L10n.t("本页无备注", "No notes on this slide")
        notes.delegate = self
        notes.translatesAutoresizingMaskIntoConstraints = false

        let nextTitle = NSTextField(labelWithString: L10n.t("下一页", "Next slide"))
        nextTitleLabel = nextTitle
        nextTitle.font = .systemFont(ofSize: 11, weight: .semibold)
        nextTitle.textColor = .secondaryLabelColor

        nextView.configure()
        nextView.setEditingPreview(true)
        nextView.translatesAutoresizingMaskIntoConstraints = false
        let nextBox = NSView()
        nextBoxView = nextBox
        nextBox.wantsLayer = true
        nextBox.layer?.borderWidth = 1

        nextBox.layer?.cornerRadius = 6
        nextBox.layer?.masksToBounds = true
        nextBox.translatesAutoresizingMaskIntoConstraints = false
        nextBox.addSubview(nextView)

        let prev = NSButton(title: L10n.t("← 上一页", "← Prev"), target: self, action: #selector(prevTapped))
        prevButton = prev
        prev.bezelStyle = .rounded
        prev.controlSize = .large
        let next = NSButton(title: L10n.t("下一页 →", "Next →"), target: self, action: #selector(nextTapped))
        nextButton = next
        next.bezelStyle = .rounded
        next.controlSize = .large
        let end = NSButton(title: L10n.t("结束演讲", "End Talk"), target: self, action: #selector(endTapped))
        endButton = end
        end.bezelStyle = .rounded
        end.controlSize = .large
        end.contentTintColor = .systemRed
        let buttonSpacer = NSView()
        buttonSpacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let buttons = NSStackView(views: [prev, next, buttonSpacer, end])
        buttons.orientation = .horizontal

        let stack = NSStackView(views: [headerRow, statusRow, toolRow, notes, nextTitle, nextBox, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            headerRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            statusRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            toolRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notes.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notes.heightAnchor.constraint(equalToConstant: 150),
            nextBox.widthAnchor.constraint(equalTo: stack.widthAnchor),
            nextBox.heightAnchor.constraint(equalTo: nextBox.widthAnchor, multiplier: 9.0 / 16.0),
            nextView.leadingAnchor.constraint(equalTo: nextBox.leadingAnchor),
            nextView.trailingAnchor.constraint(equalTo: nextBox.trailingAnchor),
            nextView.topAnchor.constraint(equalTo: nextBox.topAnchor),
            nextView.bottomAnchor.constraint(equalTo: nextBox.bottomAnchor),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor),

        ])
        // Panel hugs its content; no dead space at the bottom.
        heightAnchor.constraint(equalTo: stack.heightAnchor, constant: 24).isActive = true
    }

    // MARK: - state

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    /// Layer colors snapshot the current appearance when assigned — recompute
    /// them so the console follows day / night like the rest of the chrome.
    var debugMoveHidden: Bool { moveSpaceButton?.isHidden ?? true }
    var debugMoveFrame: NSRect { moveSpaceButton?.frame ?? .zero }

    /// Re-apply localized text after the user switches language in Settings.
    func refreshLocalization() {
        titleLabel?.stringValue = L10n.t("演讲控制", "Presenter")
        moveSpaceButton?.title = L10n.t("⇥ 移动…", "⇥ Move…")
        moveSpaceButton?.toolTip = L10n.t("把观众窗移到某块显示器或某个桌面", "Move the audience window to a display or desktop")
        notes.placeholderString = L10n.t("本页无备注", "No notes on this slide")
        nextTitleLabel?.stringValue = L10n.t("下一页", "Next slide")
        prevButton?.title = L10n.t("← 上一页", "← Prev")
        nextButton?.title = L10n.t("下一页 →", "Next →")
        endButton?.title = L10n.t("结束演讲", "End Talk")
        overviewButton?.title = L10n.t("总览", "Overview")
        overviewButton?.image = NSImage(systemSymbolName: "rectangle.grid.2x2", accessibilityDescription: nil)
        overviewButton?.toolTip = L10n.t("总览（O）", "Overview (O)")
        inkButton?.title = L10n.t("画笔", "Ink")
        inkButton?.image = NSImage(systemSymbolName: "pencil.tip", accessibilityDescription: nil)
        inkButton?.toolTip = L10n.t("画笔批注（P）", "Ink annotation (P)")
        laserButton?.title = L10n.t("激光", "Laser")
        laserButton?.image = NSImage(systemSymbolName: "smallcircle.filled.circle", accessibilityDescription: nil)
        laserButton?.toolTip = L10n.t("激光笔（L）", "Laser pointer (L)")
        let blackOn = blackoutButton?.state == .on
        setBlackoutActive(blackOn)
        pauseButton?.toolTip = L10n.t("暂停 / 继续计时", "Pause / resume timer")
        resetButton?.toolTip = L10n.t("重置计时", "Reset timer")
        targetButton?.toolTip = L10n.t("设置目标时长", "Timer target")
    }

    @objc private func overviewTapped() { onToggleOverview?() }
    @objc private func inkTapped() { onToggleInk?() }
    @objc private func laserTapped() { onToggleLaser?() }

    func setInkActive(_ on: Bool) {
        inkButton?.state = on ? .on : .off
        inkButton?.toolTip = on ? L10n.t("画笔：正在批注（P 关闭）", "Ink on (P to stop)")
                                : L10n.t("画笔批注（P）", "Ink annotation (P)")
    }
    func setLaserActive(_ on: Bool) {
        laserButton?.state = on ? .on : .off
        laserButton?.toolTip = on ? L10n.t("激光笔：已开启（L 关闭）", "Laser on (L to stop)")
                                : L10n.t("激光笔（L）", "Laser pointer (L)")
    }

    @objc private func blackoutTapped() { onBlackout?() }

    func setBlackoutActive(_ on: Bool) {
        blackoutButton?.state = on ? .on : .off
        blackoutButton?.title = on ? L10n.t("恢复", "Resume") : L10n.t("黑屏", "Black")
        blackoutButton?.image = NSImage(systemSymbolName: on ? "play.rectangle.fill" : "rectangle.fill",
                                        accessibilityDescription: nil)
        blackoutButton?.toolTip = on ? L10n.t("恢复观众画面（B）", "Restore audience (B)") : L10n.t("观众窗黑屏（B）", "Black out audience (B)")
    }

    func debugToolSummary() -> String {
        [overviewButton, inkButton, laserButton, blackoutButton].compactMap { b in
            guard let b else { return nil }
            return "\(b.title):\(Int(b.frame.width))x\(Int(b.frame.height)):state\(b.state.rawValue)"
        }.joined(separator: " | ")
    }

    func setMoveAvailable(_ available: Bool) {
        moveSpaceButton?.isHidden = !available
    }

    @objc private func showMoveMenu(_ sender: NSButton) {
        let menu = NSMenu(title: L10n.t("移动观众窗到", "Move Audience Window to"))
        let displays = displayLister?() ?? []
        if displays.count > 0 {
            let header = NSMenuItem(title: L10n.t("显示器", "Displays"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for d in displays {
                var title = d.label
                if d.isCurrent { title += L10n.t("（观众窗在此）", " (audience)") }
                else if d.isEditorScreen { title += L10n.t("（主窗口）", " (presenter)") }
                let item = NSMenuItem(title: title, action: #selector(displayChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: d.id)
                menu.addItem(item)
            }
            menu.addItem(.separator())
        }
        let spaces = spaceLister?() ?? []
        var addedSpace = false
        for d in displays {
            let mine = spaces.filter { $0.displayID == d.id }
            if mine.isEmpty { continue }
            let header = NSMenuItem(title: L10n.t("桌面 · \(d.label)", "Desktops · \(d.label)"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for space in mine {
                let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                let item = NSMenuItem(title: space.label + suffix,
                                      action: #selector(spaceChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: space.id)
                menu.addItem(item)
            }
            addedSpace = true
        }
        if !addedSpace {
            let spaceHeader = NSMenuItem(title: L10n.t("桌面", "Desktops"), action: nil, keyEquivalent: "")
            spaceHeader.isEnabled = false
            if !spaces.isEmpty { menu.addItem(spaceHeader) }
            for space in spaces {
                let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                let item = NSMenuItem(title: space.label + suffix,
                                      action: #selector(spaceChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: space.id)
                menu.addItem(item)
            }
        }
        if menu.items.isEmpty {
            let empty = NSMenuItem(title: L10n.t("（没有可用桌面）", "(No desktops)"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func spaceChosen(_ item: NSMenuItem) {
        guard let n = item.representedObject as? NSNumber else { return }
        onMoveAudienceToSpace?(n.uint64Value)
    }

    @objc private func displayChosen(_ item: NSMenuItem) {
        guard let n = item.representedObject as? NSNumber else { return }
        onMoveAudienceToDisplay?(n.uint32Value)
    }

    private func refreshColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            nextBoxView?.layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }

    func update(deck: MarkdownDeck, index: Int, forceNotes: Bool) {
        self.index = index
        total = max(1, deck.slides.count)
        pageLabel.stringValue = "\(min(index + 1, total))/\(total)"
        if forceNotes || window?.firstResponder !== notes {
            let text = deck.slides.indices.contains(index)
                ? deck.slides[index].notes.joined(separator: "\n") : ""
            let attributes: [NSAttributedString.Key: Any] = [:]
            _ = attributes
            notes.stringValue = text
        }
        let target = min(index + 1, total - 1)
        if deckLoaded {
            nextView.goToSlide(target)
        } else {
            nextView.push(deck: deck, jumpTo: target, clean: true)
            deckLoaded = true
        }
    }

    func startTimer() {
        timerAccumulated = 0
        timerStart = Date()
        timerRunning = true
        timerTarget = UserDefaults.standard.integer(forKey: "muyan.timerTarget")
        pauseButton?.title = "⏸"
        refreshTimerLabel()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshTimerLabel() }
        }
    }

    private var elapsedSeconds: Int {
        Int(timerAccumulated + (timerRunning ? Date().timeIntervalSince(timerStart) : 0))
    }

    private func refreshTimerLabel() {
        let secs = elapsedSeconds
        timerLabel.stringValue = String(format: "%02d:%02d", secs / 60, secs % 60)
        timerLabel.textColor = (timerTarget > 0 && secs >= timerTarget)
            ? .systemRed
            : NSColor(red: 0.16, green: 0.68, blue: 0.45, alpha: 1)
    }

    @objc private func toggleTimerPause() {
        if timerRunning {
            timerAccumulated += Date().timeIntervalSince(timerStart)
            timerRunning = false
            pauseButton?.title = "▶"
        } else {
            timerStart = Date()
            timerRunning = true
            pauseButton?.title = "⏸"
        }
        refreshTimerLabel()
    }

    @objc private func resetTimerTapped() {
        timerAccumulated = 0
        timerStart = Date()
        refreshTimerLabel()
    }

    @objc private func showTimerTargetMenu(_ sender: NSButton) {
        let menu = NSMenu(title: L10n.t("目标时长", "Timer Target"))
        for minutes in [0, 5, 10, 15, 20, 30, 45, 60] {
            let title = minutes == 0 ? L10n.t("不设目标", "No target") : L10n.t("\(minutes) 分钟", "\(minutes) min")
            let item = NSMenuItem(title: title, action: #selector(timerTargetChosen(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            item.state = minutes == timerTarget ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func timerTargetChosen(_ item: NSMenuItem) {
        timerTarget = item.tag
        UserDefaults.standard.set(timerTarget, forKey: "muyan.timerTarget")
        refreshTimerLabel()
    }

    func debugTogglePause() { toggleTimerPause() }
    func debugResetTimer() { resetTimerTapped() }
    func debugSetTimerTarget(_ sec: Int) { timerTarget = sec; refreshTimerLabel() }

    func debugTimerState() -> String {
        "elapsed=\(elapsedSeconds) running=\(timerRunning) target=\(timerTarget) label=\(timerLabel.stringValue) red=\((timerLabel.textColor == .systemRed))"
    }

    func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    func focusNotes() { window?.makeFirstResponder(notes) }

    func debugEditButtonScreenPoint() -> NSPoint? {
        guard let button = editSlideButton, let window, button.window != nil else { return nil }
        let rectInWindow = button.convert(button.bounds, to: nil)
        let rectOnScreen = window.convertToScreen(rectInWindow)
        return NSPoint(x: rectOnScreen.midX, y: rectOnScreen.midY)
    }

    func debugNotesInfo() -> String {
        return "notesLen=\(notes.stringValue.count) notesFrame=\(notes.frame) inWindow=\(notes.convert(notes.bounds, to: nil)) hiddenAncestor=\(notes.isHiddenOrHasHiddenAncestor)"
    }

    func debugSetNote(_ text: String) {
        notes.stringValue = text
        controlTextDidChange(Notification(name: NSControl.textDidChangeNotification, object: notes))
    }

    // MARK: - actions

    @objc private func prevTapped() { onPrev?() }
    @objc private func nextTapped() { onNext?() }
    @objc private func endTapped() { onEnd?() }

    func controlTextDidChange(_ notification: Notification) {
        guard (notification.object as? NSTextField) === notes else { return }
        noteTask?.cancel()
        let text = notes.stringValue
        noteTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled, self != nil else { return }
            self?.onNoteChanged?(text)
        }
    }
}
