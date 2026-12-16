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
    var onToggleAudience: (() -> Void)?
    var onMoveAudienceToSpace: ((UInt64) -> Void)?
    var onMoveAudienceToDisplay: ((UInt32) -> Void)?
    var onBlackout: (() -> Void)?
    var onWhiteout: (() -> Void)?
    var onToggleOverview: (() -> Void)?
    var onToggleInk: (() -> Void)?
    var onToggleLaser: (() -> Void)?
    var onInkBrush: ((String) -> Void)?
    var onUndoInk: (() -> Void)?
    var onRedoInk: (() -> Void)?
    var onToggleWhiteCanvas: (() -> Void)?
    var onToggleFreeze: (() -> Void)?
    var onStartBreak: ((Int) -> Void)?
    var onEndBreak: (() -> Void)?
    var onClearPageInk: (() -> Void)?
    var pageJumpProvider: (() -> [(title: String, index: Int)])?
    var onJumpToPage: ((Int) -> Void)?
    var onOpenThumbnails: (() -> Void)?
    var onOpenPDFSearch: (() -> Void)?

    private let notes = NSTextField()
    private let embeddedNotesLabel = NSTextField(labelWithString: "")
    private var embeddedNotesHeight: NSLayoutConstraint?
    private let nextView: PreviewWebView = {
        let v = PreviewWebView()
        v.probeTag = "hud-thumb"
        return v
    }()
    private var editSlideButton: NSButton?
    private var moveSpaceButton: NSButton?
    private var audienceButton: NSButton?
    private var modeButton: NSButton?
    private let clockLabel = NSTextField(labelWithString: "")
    private let nextEndOverlay = NSView()
    private let nextEndLabel = NSTextField(labelWithString: "")
    private var timerMode = "stopwatch"
    private var freezeButton: NSButton?
    private var breakButton: NSButton?
    private var freezeActive = false
    private var breakRemaining: Int?
    private var titleLabel: NSTextField?
    private var nextTitleLabel: NSTextField?
    private var prevButton: NSButton?
    private var nextButton: NSButton?
    private var endButton: NSButton?
    private var blackoutButton: NSButton?
    private var whiteoutButton: NSButton?
    private var overviewButton: NSButton?
    private var inkButton: NSButton?
    private var laserButton: NSButton?
    private var pauseButton: NSButton?
    private var timerRowView: NSStackView?
    private var resetButton: NSButton?
    private var targetButton: NSButton?
    private var inkBar: NSStackView?
    private var inkBrushLabel: NSTextField?
    private var inkBrushPopup: NSPopUpButton?
    private var inkUndoButton: NSButton?
    private var inkRedoButton: NSButton?
    private var whiteCanvasButton: NSButton?
    private var inkClearPageButton: NSButton?
    private var pageJumpButton: NSButton?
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
        let white = makeToolButton(title: L10n.t("白屏", "White"),
                                   symbol: "sun.max",
                                   action: #selector(whiteoutTapped))
        white.setButtonType(.pushOnPushOff)
        whiteoutButton = white
        let toolRow = NSStackView(views: [overviewBtn, inkBtn, laserBtn, black, white])
        toolRow.orientation = .horizontal
        toolRow.distribution = .fillEqually
        toolRow.spacing = 6
        let freezeBtn = makeToolButton(title: L10n.t("❄ 冻结画面", "❄ Freeze"),
                                       symbol: "snowflake",
                                       action: #selector(freezeTapped))
        freezeBtn.setButtonType(.pushOnPushOff)
        freezeBtn.toolTip = L10n.t("冻结观众画面（F）：演讲者继续操作，观众屏停在当前页", "Freeze the audience screen (F) while you keep navigating")
        freezeButton = freezeBtn
        let breakBtn = makeToolButton(title: L10n.t("☕ 休息 Break", "☕ Break"),
                                      symbol: "cup.and.saucer",
                                      action: #selector(breakTapped))
        breakBtn.toolTip = L10n.t("休息倒计时（5/10/15/30 分钟或自定义）", "Break countdown (5/10/15/30 min or custom)")
        breakButton = breakBtn
        let controlRow = NSStackView(views: [freezeBtn, breakBtn])
        controlRow.orientation = .horizontal
        controlRow.distribution = .fillEqually
        controlRow.spacing = 8
        let audBtn = NSButton(title: L10n.t("观众窗", "Audience"), target: self, action: #selector(audienceTapped))
        audBtn.bezelStyle = .rounded
        audBtn.controlSize = .small
        audBtn.font = .systemFont(ofSize: 11, weight: .medium)
        audBtn.toolTip = L10n.t("开启 / 关闭观众窗（误关闭后可从这里恢复）", "Show / hide the audience window (restore if closed by accident)")
        audienceButton = audBtn
        let headerRow = NSStackView(views: [title, titleSpacer, audBtn, moveBtn])
        headerRow.orientation = .horizontal

        // Contextual brush bar: visible only while the ink tool is active.
        let brushLabel = NSTextField(labelWithString: L10n.t("笔刷", "Brush"))
        brushLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        brushLabel.textColor = .secondaryLabelColor
        inkBrushLabel = brushLabel
        let brushPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        brushPopup.controlSize = .small
        brushPopup.font = .systemFont(ofSize: 11)
        for (title, id) in [(L10n.t("圆珠笔", "Pen"), "pen"), (L10n.t("荧光笔", "Highlighter"), "highlighter")] {
            brushPopup.addItem(withTitle: title)
            brushPopup.lastItem?.representedObject = id
        }
        brushPopup.target = self
        brushPopup.action = #selector(inkBrushChanged(_:))
        brushPopup.toolTip = L10n.t("笔刷类型（圆珠笔 / 荧光笔）", "Brush type (pen / highlighter)")
        inkBrushPopup = brushPopup
        let brushSpacer = NSView()
        brushSpacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let inkUndo = NSButton(title: L10n.t("撤销", "Undo"), target: self, action: #selector(inkUndoPressed))
        inkUndo.bezelStyle = .rounded
        inkUndo.controlSize = .small
        inkUndo.font = .systemFont(ofSize: 11)
        inkUndo.toolTip = L10n.t("撤销上一笔（Z）", "Undo last stroke (Z)")
        inkUndoButton = inkUndo
        let inkRedo = NSButton(title: L10n.t("重做", "Redo"), target: self, action: #selector(inkRedoPressed))
        inkRedo.bezelStyle = .rounded
        inkRedo.controlSize = .small
        inkRedo.font = .systemFont(ofSize: 11)
        inkRedo.toolTip = L10n.t("重做上一笔（⇧Z）", "Redo stroke (⇧Z)")
        inkRedoButton = inkRedo
        let whiteCanvas = NSButton(title: L10n.t("白画布", "White Canvas"), target: self, action: #selector(whiteCanvasPressed))
        whiteCanvas.bezelStyle = .rounded
        whiteCanvas.controlSize = .small
        whiteCanvas.font = .systemFont(ofSize: 11)
        whiteCanvas.setButtonType(.pushOnPushOff)
        whiteCanvas.toolTip = L10n.t("白画布（⌃⇧K）：当前页的空白画布", "White canvas (⌃⇧K) for this slide")
        whiteCanvasButton = whiteCanvas
        let inkClear = NSButton(title: L10n.t("清除本页", "Clear Page"), target: self, action: #selector(inkClearPagePressed))
        inkClear.bezelStyle = .rounded
        inkClear.controlSize = .small
        inkClear.font = .systemFont(ofSize: 11)
        inkClear.toolTip = L10n.t("清除当前页全部批注", "Clear annotations on this slide")
        inkClearPageButton = inkClear
        let bar = NSStackView(views: [brushLabel, brushPopup, brushSpacer, inkUndo, inkRedo, whiteCanvas, inkClear])
        bar.orientation = .horizontal
        bar.spacing = 6
        bar.isHidden = true
        inkBar = bar

        pageLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .semibold)
        pageLabel.textColor = .labelColor
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 24, weight: .semibold)
        timerLabel.textColor = NSColor(red: 0.16, green: 0.68, blue: 0.45, alpha: 1)
        clockLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .medium)
        clockLabel.textColor = .secondaryLabelColor
        clockLabel.alignment = .right
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let pause = NSButton(title: L10n.t("⏸ 暂停", "⏸ Pause"), target: self, action: #selector(toggleTimerPause))
        pause.bezelStyle = .rounded
        pause.controlSize = .regular
        pause.toolTip = L10n.t("暂停 / 继续计时", "Pause / resume timer")
        pauseButton = pause
        let reset = NSButton(title: L10n.t("↺ 重置", "↺ Reset"), target: self, action: #selector(resetTimerTapped))
        reset.bezelStyle = .rounded
        reset.controlSize = .regular
        reset.toolTip = L10n.t("重置计时", "Reset timer")
        resetButton = reset
        let mode = NSButton(title: L10n.t("⏱ 秒表", "⏱ Stopwatch"), target: self, action: #selector(toggleTimerModeTapped))
        mode.bezelStyle = .rounded
        mode.controlSize = .regular
        mode.toolTip = L10n.t("切换秒表 / 倒计时模式", "Switch stopwatch / countdown mode")
        modeButton = mode
        let target = NSButton(title: L10n.t("◎ 目标", "◎ Target"), target: self, action: #selector(showTimerTargetMenu(_:)))
        target.bezelStyle = .rounded
        target.controlSize = .regular
        target.toolTip = L10n.t("设置目标时长", "Timer target")
        targetButton = target
        for btn in [pause, reset, mode, target] {
            btn.translatesAutoresizingMaskIntoConstraints = false
            btn.font = .systemFont(ofSize: 13, weight: .semibold)
            btn.heightAnchor.constraint(equalToConstant: 38).isActive = true
        }
        let timerRow = NSStackView(views: [pause, reset, mode, target])
        timerRow.orientation = .horizontal
        timerRow.distribution = .fillEqually
        timerRow.spacing = 6
        let jump = NSButton(title: "▾", target: self, action: #selector(showPageJumpMenu(_:)))
        jump.isBordered = false
        jump.font = .systemFont(ofSize: 15, weight: .semibold)
        jump.contentTintColor = .secondaryLabelColor
        jump.toolTip = L10n.t("跳转页面 / 书签", "Jump to page / bookmark")
        jump.translatesAutoresizingMaskIntoConstraints = false
        jump.widthAnchor.constraint(equalToConstant: 24).isActive = true
        jump.heightAnchor.constraint(equalToConstant: 28).isActive = true
        jump.isHidden = true
        pageJumpButton = jump
        let statusRow = NSStackView(views: [pageLabel, jump, spacer, clockLabel, timerLabel])
        statusRow.orientation = .horizontal
        statusRow.alignment = .centerY
        timerRowView = timerRow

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
        embeddedNotesLabel.font = .systemFont(ofSize: 11.5)
        embeddedNotesLabel.textColor = .secondaryLabelColor
        embeddedNotesLabel.isSelectable = true
        embeddedNotesLabel.usesSingleLineMode = false
        embeddedNotesLabel.lineBreakMode = .byWordWrapping
        embeddedNotesLabel.maximumNumberOfLines = 4
        embeddedNotesLabel.cell?.wraps = true
        embeddedNotesLabel.cell?.isScrollable = false
        embeddedNotesLabel.translatesAutoresizingMaskIntoConstraints = false
        embeddedNotesLabel.isHidden = true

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
        nextEndOverlay.wantsLayer = true
        nextEndOverlay.layer?.backgroundColor = NSColor.black.cgColor
        nextEndOverlay.translatesAutoresizingMaskIntoConstraints = false
        nextEndOverlay.isHidden = true
        nextEndLabel.stringValue = L10n.t("演示结束", "End of presentation")
        nextEndLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        nextEndLabel.textColor = .white
        nextEndLabel.alignment = .center
        nextEndLabel.translatesAutoresizingMaskIntoConstraints = false
        nextEndOverlay.addSubview(nextEndLabel)
        nextBox.addSubview(nextEndOverlay)
        NSLayoutConstraint.activate([
            nextEndOverlay.leadingAnchor.constraint(equalTo: nextBox.leadingAnchor),
            nextEndOverlay.trailingAnchor.constraint(equalTo: nextBox.trailingAnchor),
            nextEndOverlay.topAnchor.constraint(equalTo: nextBox.topAnchor),
            nextEndOverlay.bottomAnchor.constraint(equalTo: nextBox.bottomAnchor),
            nextEndLabel.centerXAnchor.constraint(equalTo: nextEndOverlay.centerXAnchor),
            nextEndLabel.centerYAnchor.constraint(equalTo: nextEndOverlay.centerYAnchor),
        ])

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

        let stack = NSStackView(views: [headerRow, statusRow, timerRow, toolRow, controlRow, inkBar!, notes, embeddedNotesLabel, nextTitle, nextBox, buttons])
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
            timerRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            toolRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            controlRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            inkBar!.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notes.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notes.heightAnchor.constraint(equalToConstant: 150),
            embeddedNotesLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            nextBox.widthAnchor.constraint(equalTo: stack.widthAnchor),
            nextBox.heightAnchor.constraint(equalTo: nextBox.widthAnchor, multiplier: 9.0 / 16.0),
            nextView.leadingAnchor.constraint(equalTo: nextBox.leadingAnchor),
            nextView.trailingAnchor.constraint(equalTo: nextBox.trailingAnchor),
            nextView.topAnchor.constraint(equalTo: nextBox.topAnchor),
            nextView.bottomAnchor.constraint(equalTo: nextBox.bottomAnchor),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor),

        ])
        let embHeight = embeddedNotesLabel.heightAnchor.constraint(equalToConstant: 0)
        embHeight.isActive = true
        embeddedNotesHeight = embHeight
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
        inkBrushLabel?.stringValue = L10n.t("笔刷", "Brush")
        let currentBrush = AppModel.shared.inkBrush
        inkBrushPopup?.removeAllItems()
        for (title, id) in [(L10n.t("圆珠笔", "Pen"), "pen"), (L10n.t("荧光笔", "Highlighter"), "highlighter")] {
            inkBrushPopup?.addItem(withTitle: title)
            inkBrushPopup?.lastItem?.representedObject = id
        }
        inkBrushPopup?.selectItem(withTitle: currentBrush == "highlighter" ? L10n.t("荧光笔", "Highlighter") : L10n.t("圆珠笔", "Pen"))
        inkBrushPopup?.toolTip = L10n.t("笔刷类型（圆珠笔 / 荧光笔）", "Brush type (pen / highlighter)")
        inkUndoButton?.title = L10n.t("撤销", "Undo")
        inkUndoButton?.toolTip = L10n.t("撤销上一笔（Z）", "Undo last stroke (Z)")
        inkRedoButton?.title = L10n.t("重做", "Redo")
        inkRedoButton?.toolTip = L10n.t("重做上一笔（⇧Z）", "Redo stroke (⇧Z)")
        whiteCanvasButton?.title = L10n.t("白画布", "White Canvas")
        whiteCanvasButton?.toolTip = L10n.t("白画布（⌃⇧K）：当前页的空白画布", "White canvas (⌃⇧K) for this slide")
        inkClearPageButton?.title = L10n.t("清除本页", "Clear Page")
        inkClearPageButton?.toolTip = L10n.t("清除当前页全部批注", "Clear annotations on this slide")
        inkButton?.image = NSImage(systemSymbolName: "pencil.tip", accessibilityDescription: nil)
        inkButton?.toolTip = L10n.t("画笔批注（P）", "Ink annotation (P)")
        laserButton?.title = L10n.t("激光", "Laser")
        laserButton?.image = NSImage(systemSymbolName: "smallcircle.filled.circle", accessibilityDescription: nil)
        laserButton?.toolTip = L10n.t("激光笔（L）", "Laser pointer (L)")
        let blackOn = blackoutButton?.state == .on
        setBlackoutActive(blackOn)
        updateTimerModeTitle()
        nextEndLabel.stringValue = L10n.t("演示结束", "End of presentation")
        setFreezeState(freezeActive)
        setBreakState(active: breakRemaining != nil, remaining: breakRemaining)
        updatePauseButtonTitle()
        resetButton?.title = L10n.t("↺ 重置", "↺ Reset")
        resetButton?.toolTip = L10n.t("重置计时", "Reset timer")
        targetButton?.title = L10n.t("◎ 目标", "◎ Target")
        updateTargetButtonTooltip()
    }

    @objc private func overviewTapped() { onToggleOverview?() }
    @objc private func inkTapped() { onToggleInk?() }

    @objc private func inkBrushChanged(_ sender: NSPopUpButton) {
        if let id = sender.selectedItem?.representedObject as? String { onInkBrush?(id) }
    }

    @objc private func inkUndoPressed() { onUndoInk?() }

    @objc private func inkRedoPressed() { onRedoInk?() }

    @objc private func whiteCanvasPressed() { onToggleWhiteCanvas?() }

    func setWhiteCanvasActive(_ on: Bool) {
        whiteCanvasButton?.state = on ? .on : .off
    }

    @objc private func inkClearPagePressed() { onClearPageInk?() }

    func setNotesEnabled(_ enabled: Bool) {
        notes.isEditable = enabled
        notes.placeholderString = enabled
            ? L10n.t("本页无备注", "No notes on this slide")
            : L10n.t("PDF 备注将在后续版本支持", "PDF notes coming in a later update")
    }

    var debugNotesEditable: Bool { notes.isEditable }
    var debugEmbeddedNotes: String { embeddedNotesLabel.stringValue }
    var debugNotesString: String { notes.stringValue }
    var debugPageJumpVisible: Bool { !(pageJumpButton?.isHidden ?? true) }
    var currentNotesText: String { notes.stringValue }
    var currentEmbeddedNotesText: String {
        let prefix = L10n.t("PDF 注释：", "PDF note: ")
        let raw = embeddedNotesLabel.stringValue
        return raw.hasPrefix(prefix) ? String(raw.dropFirst(prefix.count)) : raw
    }
    var timerElapsedSeconds: Int { elapsedSeconds }
    var timerIsRunning: Bool { timerRunning }
    func toggleTimerPauseFromRemote() { toggleTimerPause() }

    func setInkBrush(_ id: String) {
        if let items = inkBrushPopup?.itemArray {
            for (i, item) in items.enumerated() where (item.representedObject as? String) == id {
                inkBrushPopup?.selectItem(at: i)
                return
            }
        }
    }

    func setInkBrushEnabled(_ on: Bool) {
        inkBar?.isHidden = !on
    }
    @objc private func laserTapped() { onToggleLaser?() }

    func setInkActive(_ on: Bool) {
        inkButton?.state = on ? .on : .off
        inkBar?.isHidden = !on
        inkButton?.toolTip = on ? L10n.t("画笔：正在批注（P 关闭）", "Ink on (P to stop)")
                                : L10n.t("画笔批注（P）", "Ink annotation (P)")
    }
    func setLaserActive(_ on: Bool) {
        laserButton?.state = on ? .on : .off
        laserButton?.toolTip = on ? L10n.t("激光笔：已开启（L 关闭）", "Laser on (L to stop)")
                                : L10n.t("激光笔（L）", "Laser pointer (L)")
    }

    @objc private func blackoutTapped() { onBlackout?() }

    @objc private func whiteoutTapped() { onWhiteout?() }

    func setWhiteoutActive(_ on: Bool) {
        whiteoutButton?.state = on ? .on : .off
        whiteoutButton?.title = on ? L10n.t("恢复", "Resume") : L10n.t("白屏", "White")
        whiteoutButton?.image = NSImage(systemSymbolName: on ? "play.rectangle.fill" : "sun.max",
                                        accessibilityDescription: nil)
        whiteoutButton?.toolTip = on ? L10n.t("恢复观众画面（W）", "Restore audience (W)") : L10n.t("观众窗白屏（W）", "White out audience (W)")
    }

    func setBlackoutActive(_ on: Bool) {
        blackoutButton?.state = on ? .on : .off
        blackoutButton?.title = on ? L10n.t("恢复", "Resume") : L10n.t("黑屏", "Black")
        blackoutButton?.image = NSImage(systemSymbolName: on ? "play.rectangle.fill" : "rectangle.fill",
                                        accessibilityDescription: nil)
        blackoutButton?.toolTip = on ? L10n.t("恢复观众画面（B）", "Restore audience (B)") : L10n.t("观众窗黑屏（B）", "Black out audience (B)")
    }

    func debugToolSummary() -> String {
        [overviewButton, inkButton, laserButton, blackoutButton, whiteoutButton].compactMap { b in
            guard let b else { return nil }
            return "\(b.title):\(Int(b.frame.width))x\(Int(b.frame.height)):state\(b.state.rawValue)"
        }.joined(separator: " | ") + " | inkBarHidden=\(inkBar?.isHidden ?? true) brush=\(inkBrushPopup?.selectedItem?.representedObject ?? "") whiteCanvas=\(whiteCanvasButton?.state.rawValue ?? -1)"
    }

    func setMoveAvailable(_ available: Bool) {
        moveSpaceButton?.isHidden = !available
    }

    @objc private func audienceTapped() { onToggleAudience?() }

    @objc private func freezeTapped() { onToggleFreeze?() }

    @objc private func breakTapped() {
        if breakRemaining != nil {
            onEndBreak?()
            return
        }
        let menu = NSMenu(title: L10n.t("休息倒计时", "Break Countdown"))
        for m in [5, 10, 15, 30] {
            let it = menu.addItem(withTitle: L10n.t("\(m) 分钟", "\(m) minutes"), action: #selector(breakMinutesChosen(_:)), keyEquivalent: "")
            it.target = self
            it.tag = m
        }
        menu.addItem(.separator())
        let custom = menu.addItem(withTitle: L10n.t("自定义分钟数…", "Custom minutes…"), action: #selector(customBreakChosen), keyEquivalent: "")
        custom.target = self
        if let btn = breakButton {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: btn.bounds.height + 4), in: btn)
        }
    }

    @objc private func breakMinutesChosen(_ item: NSMenuItem) { onStartBreak?(item.tag) }

    @objc private func customBreakChosen() {
        let a = NSAlert()
        a.messageText = L10n.t("休息倒计时（分钟）", "Break countdown (minutes)")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 160, height: 24))
        field.stringValue = "10"
        a.accessoryView = field
        a.addButton(withTitle: L10n.t("开始", "Start"))
        a.addButton(withTitle: L10n.t("取消", "Cancel"))
        if a.runModal() == .alertFirstButtonReturn {
            let m = min(180, max(1, Int(field.stringValue.trimmingCharacters(in: .whitespaces)) ?? 10))
            onStartBreak?(m)
        }
    }

    func setFreezeState(_ on: Bool) {
        freezeActive = on
        freezeButton?.state = on ? .on : .off
        freezeButton?.title = on ? L10n.t("❄ 已冻结", "❄ Frozen") : L10n.t("❄ 冻结画面", "❄ Freeze")
    }

    func setBreakState(active: Bool, remaining: Int?) {
        breakRemaining = active ? (remaining ?? 0) : nil
        if active {
            let secs = max(0, remaining ?? 0)
            breakButton?.title = L10n.t("结束休息 \(String(format: "%02d:%02d", secs / 60, secs % 60))",
                                        "End Break \(String(format: "%02d:%02d", secs / 60, secs % 60))")
        } else {
            breakButton?.title = L10n.t("☕ 休息 Break", "☕ Break")
        }
    }

    func debugFocusNotes() { window?.makeFirstResponder(notes) }

    func debugControlInfo() -> String {
        "freeze=[\(freezeButton?.title ?? "")] state=\(freezeButton?.state == .on) break=[\(breakButton?.title ?? "")]"
    }

    var debugAudienceTitle: String { audienceButton?.title ?? "" }
    func debugClickAudience() { audienceTapped() }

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

    /// Force the next-slide thumbnail to reload the deck (new document / re-render).
    func invalidateDeck() { deckLoaded = false }

    func debugNextView(_ completion: @escaping (String) -> Void) {
        nextView.evaluateJavaScript("(function(){var ind=Reveal.getIndices();var img=document.querySelector('.slide.present img, section.present img');var col='';if(img){var c=document.createElement('canvas');c.width=1;c.height=1;var x=c.getContext('2d');x.drawImage(img,0,0,1,1);var d=x.getImageData(0,0,1,1).data;col=d[0]+','+d[1]+','+d[2];}return JSON.stringify({h:ind.h,total:Reveal.getTotalSlides(),img:img?img.src.length:0,col:col});})()") { result, _ in
            completion((result as? String) ?? "err")
        }
    }

    func update(deck: MarkdownDeck, index: Int, forceNotes: Bool, embeddedNote: String = "") {
        self.index = index
        total = max(1, deck.slides.count)
        pageLabel.stringValue = "\(min(index + 1, total))/\(total)"
        pageJumpButton?.isHidden = (pageJumpProvider?().isEmpty ?? true)
        if forceNotes || window?.firstResponder !== notes {
            let text = deck.slides.indices.contains(index)
                ? deck.slides[index].notes.joined(separator: "\n") : ""
            let attributes: [NSAttributedString.Key: Any] = [:]
            _ = attributes
            notes.stringValue = text
            let trimmedEmbedded = embeddedNote.trimmingCharacters(in: .whitespacesAndNewlines)
            embeddedNotesLabel.stringValue = trimmedEmbedded.isEmpty ? "" : L10n.t("PDF 注释：", "PDF note: ") + trimmedEmbedded
            embeddedNotesLabel.isHidden = trimmedEmbedded.isEmpty
            embeddedNotesHeight?.constant = trimmedEmbedded.isEmpty ? 0 : 64
        }
        let isLast = index >= total - 1
        nextEndOverlay.isHidden = !isLast
        nextEndLabel.stringValue = L10n.t("演示结束", "End of presentation")
        nextTitleLabel?.stringValue = isLast ? L10n.t("演示结束", "End of presentation") : L10n.t("下一页", "Next slide")
        let target = min(index + 1, total - 1)
        if !isLast {
            if deckLoaded {
                nextView.goToSlide(target)
            } else {
                nextView.push(deck: deck, jumpTo: target, clean: true)
                deckLoaded = true
            }
        }
    }

    private func updatePauseButtonTitle() {
        pauseButton?.title = timerRunning ? L10n.t("⏸ 暂停", "⏸ Pause") : L10n.t("▶ 继续", "▶ Resume")
    }

    private func updateTargetButtonTooltip() {
        if timerMode == "countdown" {
            let mins = max(1, timerTarget / 60)
            targetButton?.toolTip = L10n.t("设置倒计时时长（当前 \(mins) 分钟）", "Countdown duration (currently \(mins) min)")
        } else if timerTarget > 0 {
            let mins = timerTarget / 60
            targetButton?.toolTip = L10n.t("设置目标时长（当前 \(mins) 分钟）", "Timer target (currently \(mins) min)")
        } else {
            targetButton?.toolTip = L10n.t("设置目标时长", "Timer target")
        }
    }

    func debugTimerButtonsInfo() -> String {
        layoutSubtreeIfNeeded()
        let p = pauseButton?.frame.size ?? .zero
        let r = resetButton?.frame.size ?? .zero
        let t = targetButton?.frame.size ?? .zero
        let m = modeButton?.frame.size ?? .zero
        return "pause=[\(pauseButton?.title ?? "")] \(Int(p.width))x\(Int(p.height)) reset=[\(resetButton?.title ?? "")] \(Int(r.width))x\(Int(r.height)) mode=[\(modeButton?.title ?? "")] \(Int(m.width))x\(Int(m.height)) target=[\(targetButton?.title ?? "")] \(Int(t.width))x\(Int(t.height))"
    }

    func startTimer() {
        timerAccumulated = 0
        timerStart = Date()
        timerRunning = true
        timerTarget = UserDefaults.standard.integer(forKey: "muyan.timerTarget")
        let savedMode = UserDefaults.standard.string(forKey: "muyan.timerMode") ?? "stopwatch"
        timerMode = (savedMode == "countdown") ? "countdown" : "stopwatch"
        if timerMode == "countdown" && timerTarget <= 0 {
            timerTarget = 600
            UserDefaults.standard.set(timerTarget, forKey: "muyan.timerTarget")
        }
        updatePauseButtonTitle()
        updateTimerModeTitle()
        updateTargetButtonTooltip()
        refreshTimerLabel()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refreshTimerLabel() }
        }
    }

    private func updateTimerModeTitle() {
        modeButton?.title = timerMode == "countdown"
            ? L10n.t("⏳ 倒计时", "⏳ Countdown")
            : L10n.t("⏱ 秒表", "⏱ Stopwatch")
    }

    @objc private func toggleTimerModeTapped() {
        timerMode = timerMode == "stopwatch" ? "countdown" : "stopwatch"
        if timerMode == "countdown" && timerTarget <= 0 {
            timerTarget = 600
            UserDefaults.standard.set(timerTarget, forKey: "muyan.timerTarget")
        }
        UserDefaults.standard.set(timerMode, forKey: "muyan.timerMode")
        updateTimerModeTitle()
        updateTargetButtonTooltip()
        refreshTimerLabel()
    }

    private func refreshClockLabel() {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        clockLabel.stringValue = f.string(from: Date())
    }

    private var elapsedSeconds: Int {
        Int(timerAccumulated + (timerRunning ? Date().timeIntervalSince(timerStart) : 0))
    }

    private func refreshTimerLabel() {
        refreshClockLabel()
        let secs = elapsedSeconds
        let green = NSColor(red: 0.16, green: 0.68, blue: 0.45, alpha: 1)
        let purple = NSColor(red: 0.68, green: 0.32, blue: 0.87, alpha: 1)
        if timerMode == "countdown" {
            let total = timerTarget > 0 ? timerTarget : 600
            let remaining = total - secs
            let absR = abs(remaining)
            let sign = remaining < 0 ? "-" : ""
            timerLabel.stringValue = sign + String(format: "%02d:%02d", absR / 60, absR % 60)
            if remaining <= 0 {
                timerLabel.textColor = .systemRed
            } else if remaining <= 60 {
                timerLabel.textColor = purple
            } else if remaining <= 300 {
                timerLabel.textColor = .systemOrange
            } else {
                timerLabel.textColor = green
            }
        } else {
            timerLabel.stringValue = String(format: "%02d:%02d", secs / 60, secs % 60)
            timerLabel.textColor = (timerTarget > 0 && secs >= timerTarget) ? .systemRed : green
        }
    }

    @objc private func toggleTimerPause() {
        if timerRunning {
            timerAccumulated += Date().timeIntervalSince(timerStart)
            timerRunning = false
        } else {
            timerStart = Date()
            timerRunning = true
        }
        updatePauseButtonTitle()
        refreshTimerLabel()
    }

    @objc private func resetTimerTapped() {
        timerAccumulated = 0
        timerStart = Date()
        refreshTimerLabel()
    }

    @objc private func showPageJumpMenu(_ sender: NSButton) {
        let items = pageJumpProvider?() ?? []
        guard !items.isEmpty else { return }
        let menu = NSMenu(title: L10n.t("跳转", "Jump"))
        if onOpenPDFSearch != nil {
            let searchItem = NSMenuItem(title: L10n.t("搜索 PDF…", "Search PDF…"), action: #selector(openPDFSearchChosen), keyEquivalent: "")
            searchItem.target = self
            menu.addItem(searchItem)
        }
        if onOpenThumbnails != nil {
            let thumbItem = NSMenuItem(title: L10n.t("页面缩略图…", "Page Thumbnails…"), action: #selector(openThumbnailsChosen), keyEquivalent: "")
            thumbItem.target = self
            menu.addItem(thumbItem)
        }
        if onOpenPDFSearch != nil || onOpenThumbnails != nil { menu.addItem(.separator()) }
        for item in items {
            if item.index < 0 {
                menu.addItem(.separator())
                continue
            }
            let mi = NSMenuItem(title: item.title, action: #selector(pageJumpChosen(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = NSNumber(value: item.index)
            menu.addItem(mi)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func openThumbnailsChosen() { onOpenThumbnails?() }
    @objc private func openPDFSearchChosen() { onOpenPDFSearch?() }

    @objc private func pageJumpChosen(_ item: NSMenuItem) {
        if let n = item.representedObject as? NSNumber { onJumpToPage?(n.intValue) }
    }

    @objc private func showTimerTargetMenu(_ sender: NSButton) {
        let menu = NSMenu(title: L10n.t("目标时长", "Timer Target"))
        let options = timerMode == "countdown" ? [5, 10, 15, 20, 30, 45, 60] : [0, 5, 10, 15, 20, 30, 45, 60]
        for minutes in options {
            let title = minutes == 0 ? L10n.t("不设目标", "No target") : L10n.t("\(minutes) 分钟", "\(minutes) min")
            let item = NSMenuItem(title: title, action: #selector(timerTargetChosen(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            item.state = (minutes * 60) == timerTarget ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func timerTargetChosen(_ item: NSMenuItem) {
        var sec = item.tag * 60
        if timerMode == "countdown" && sec <= 0 { sec = 600 }
        timerTarget = sec
        UserDefaults.standard.set(timerTarget, forKey: "muyan.timerTarget")
        updateTargetButtonTooltip()
        refreshTimerLabel()
    }

    func debugTogglePause() { toggleTimerPause() }
    func debugResetTimer() { resetTimerTapped() }
    func debugSetTimerTarget(_ sec: Int) { timerTarget = sec; updateTargetButtonTooltip(); refreshTimerLabel() }
    func debugSetTimerMode(_ mode: String) {
        timerMode = mode == "countdown" ? "countdown" : "stopwatch"
        if timerMode == "countdown" && timerTarget <= 0 { timerTarget = 600 }
        updateTimerModeTitle(); updateTargetButtonTooltip(); refreshTimerLabel()
    }

    var timerModeName: String { timerMode }
    var timerTargetSeconds: Int { timerTarget }

    func configureTimer(minutes: Int) {
        let m = min(180, max(1, minutes))
        timerMode = "countdown"
        timerTarget = m * 60
        UserDefaults.standard.set(timerMode, forKey: "muyan.timerMode")
        UserDefaults.standard.set(timerTarget, forKey: "muyan.timerTarget")
        timerAccumulated = 0
        timerStart = Date()
        timerRunning = true
        updatePauseButtonTitle()
        updateTimerModeTitle()
        updateTargetButtonTooltip()
        refreshTimerLabel()
    }

    var debugColorName: String {
        if timerLabel.textColor == .systemRed { return "red" }
        if timerLabel.textColor == .systemOrange { return "orange" }
        if timerLabel.textColor == NSColor(red: 0.68, green: 0.32, blue: 0.87, alpha: 1) { return "purple" }
        return "green"
    }

    func debugTimerState() -> String {
        "elapsed=\(elapsedSeconds) running=\(timerRunning) target=\(timerTarget) label=\(timerLabel.stringValue) red=\((timerLabel.textColor == .systemRed)) mode=\(timerMode) color=\(debugColorName) clock=\(clockLabel.stringValue)"
    }

    func debugNextEndInfo() -> String {
        "overlayHidden=\(nextEndOverlay.isHidden) title=[\(nextTitleLabel?.stringValue ?? "")] label=[\(nextEndLabel.stringValue)]"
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
