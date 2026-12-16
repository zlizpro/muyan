import AppKit
import Foundation
import MuyanCore
import WebKit

/// Presentation console that lives INSIDE the editor window as a real
/// sidebar (not an overlay): the live preview keeps its own space, so what
/// the presenter sees is exactly the slide. Contains a large status line,
/// flexible notes editor, clean next-slide thumbnail and slide controls.
@MainActor
struct HUDRouteState {
    var flatIndex = 0
    var horizontalIndex = 0
    var horizontalTotal = 1
    var verticalIndex = 0
    var verticalTotal = 1
    var hasVertical = false
    var left = false
    var right = false
    var up = false
    var down = false
    var prevFragment = false
    var nextFragment = false
    var fragmentVisible = 0
    var fragmentTotal = 0
    var isPDF = false
}

final class PresentationHUD: NSView, NSTextViewDelegate {
    var onPrev: (() -> Void)?
    var onNext: (() -> Void)?
    var onDirection: ((String) -> Void)?
    var onShowShortcuts: (() -> Void)?
    var onEnd: (() -> Void)?
    var onNoteChanged: ((_ note: String) -> Void)?
    var onNotesEditingFinished: (() -> Void)?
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
    var onInkColor: ((String) -> Void)?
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

    private let notes = NotesTextView()
    private let notesScroll = NSScrollView()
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
    private var timerMoreButton: NSButton?
    private var modeChipLabel: NSTextField?
    private var stageStepperBox: NSView?
    private var timerCardBox: NSView?
    private var modeChipBox: NSView?
    private var toolsBox: NSView?
    private var inkBarContainer: NSView?
    private var hairlineView: NSView?
    private var notesHeightConstraint: NSLayoutConstraint?
    private var expandNotesButton: NSButton?
    private var inkColorPopup: NSPopUpButton?
    private var notesExpanded = false
    private var hudLayoutPreset = 0
    private var layoutCycleButton: NSButton?
    private weak var nextBoxRef: NSView?
    private weak var notesCardView: NSView?
    private var timeButton: FlatBigButton?
    private var toolsCaptionLabel: NSTextField?
    private var audienceCaptionLabel: NSTextField?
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
    private var currentDeck: MarkdownDeck?
    private var isPDFDeck = false
    private(set) var lastNavigation: HUDRouteState?
    private var lastPreviewSignature = ""
    private var lastPreviewPushAt = Date.distantPast
    private var previewResyncWork: DispatchWorkItem?
    private var previewApplyWork: DispatchWorkItem?
    private var routeLeftButton: NSButton?
    private var routeUpButton: NSButton?
    private var routeDownButton: NSButton?
    private var routeRightButton: NSButton?
    private var navDetailLabel: NSTextField?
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

    private func styleGhost(_ b: NSButton, title: String, symbol: String, action: Selector, tip: String) -> NSButton {
        let btn = NSButton(title: title, target: self, action: action)
        btn.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        btn.imagePosition = .imageLeading
        btn.imageScaling = .scaleProportionallyDown
        btn.isBordered = false
        btn.font = .systemFont(ofSize: 11, weight: .medium)
        btn.contentTintColor = .secondaryLabelColor
        btn.toolTip = tip
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.heightAnchor.constraint(equalToConstant: 28).isActive = true
        return btn
    }

    private func makeSegmentButton(title: String, symbol: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        b.imagePosition = .imageAbove
        b.imageScaling = .scaleProportionallyDown
        b.isBordered = false
        b.wantsLayer = true
        b.layer?.cornerRadius = 9
        b.font = .systemFont(ofSize: 10, weight: .semibold)
        b.contentTintColor = .secondaryLabelColor
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 38).isActive = true
        return b
    }

    private func makeTileButton(title: String, symbol: String, action: Selector) -> NSButton {
        let b = NSButton(title: title, target: self, action: action)
        b.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        b.imagePosition = .imageAbove
        b.imageScaling = .scaleProportionallyDown
        b.isBordered = false
        b.wantsLayer = true
        b.layer?.cornerRadius = 12
        b.layer?.borderWidth = 1
        b.font = .systemFont(ofSize: 11, weight: .semibold)
        b.contentTintColor = .labelColor
        b.translatesAutoresizingMaskIntoConstraints = false
        b.heightAnchor.constraint(equalToConstant: 56).isActive = true
        return b
    }

    private func makeCaption(_ text: String) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = .systemFont(ofSize: 9.5, weight: .semibold)
        l.textColor = .tertiaryLabelColor
        return l
    }

    private func build() {
        // ── Timer row: big clickable time dropdown + pause + reset ───────────
        let timeBtn = FlatBigButton()
        timeBtn.configure(title: "", symbol: nil, action: #selector(showTimerMoreMenu(_:)), target: self, fontSize: 13.5, hPad: 10, height: 44)
        timeBtn.toolTip = L10n.t("点击打开计时设置：秒表 / 倒计时、目标时长、重置", "Timer settings: stopwatch / countdown, target, reset")
        timeBtn.translatesAutoresizingMaskIntoConstraints = false
        timeBtn.widthAnchor.constraint(equalToConstant: 152).isActive = true
        timeButton = timeBtn
        timerLabel.font = .monospacedDigitSystemFont(ofSize: 27, weight: .semibold)
        timerLabel.textColor = NSColor(red: 0.16, green: 0.68, blue: 0.45, alpha: 1)
        timerLabel.translatesAutoresizingMaskIntoConstraints = false
        let chipLabel = NSTextField(labelWithString: timerMode == "countdown" ? L10n.t("倒计时", "Countdown") : L10n.t("秒表", "Stopwatch"))
        chipLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        chipLabel.textColor = .secondaryLabelColor
        chipLabel.translatesAutoresizingMaskIntoConstraints = false
        modeChipLabel = chipLabel
        let chevron = NSTextField(labelWithString: "▾")
        chevron.font = .systemFont(ofSize: 11, weight: .semibold)
        chevron.textColor = .secondaryLabelColor
        chevron.translatesAutoresizingMaskIntoConstraints = false
        timeBtn.addSubview(timerLabel)
        timeBtn.addSubview(chipLabel)
        timeBtn.addSubview(chevron)
        NSLayoutConstraint.activate([
            timerLabel.leadingAnchor.constraint(equalTo: timeBtn.leadingAnchor, constant: 8),
            timerLabel.centerYAnchor.constraint(equalTo: timeBtn.centerYAnchor),
            chipLabel.leadingAnchor.constraint(equalTo: timerLabel.trailingAnchor, constant: 5),
            chipLabel.centerYAnchor.constraint(equalTo: timeBtn.centerYAnchor),
            chevron.leadingAnchor.constraint(equalTo: chipLabel.trailingAnchor, constant: 3),
            chevron.centerYAnchor.constraint(equalTo: timeBtn.centerYAnchor),
            chevron.trailingAnchor.constraint(lessThanOrEqualTo: timeBtn.trailingAnchor, constant: -8),
        ])
        let spacer = NSView()
        spacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let pause = FlatBigButton()
        pause.configure(title: L10n.t("暂停", "Pause"), symbol: "pause.fill", action: #selector(toggleTimerPause), target: self, fontSize: 13, hPad: 11, height: 44)
        pause.toolTip = L10n.t("暂停 / 继续计时", "Pause / resume timer")
        pauseButton = pause
        let reset = FlatBigButton()
        reset.configure(title: L10n.t("重置", "Reset"), symbol: "gobackward", action: #selector(resetTimerTapped), target: self, fontSize: 13, hPad: 11, height: 44)
        reset.toolTip = L10n.t("重置计时", "Reset timer")
        resetButton = reset
        timerMoreButton = nil
        let timerRow = NSStackView(views: [timeBtn, spacer, pause, reset])
        timerRow.orientation = .horizontal
        timerRow.alignment = .centerY
        timerRow.spacing = 10
        timerRowView = NSStackView()

        // ── Tool buttons: 画笔 / 激光, big and visible ───────────────────────
        let inkBtn = FlatBigButton()
        inkBtn.configure(title: L10n.t("画笔", "Ink"), symbol: "pencil.tip", action: #selector(inkTapped), target: self, fontSize: 13.5, hPad: 12, height: 40)
        inkBtn.setButtonType(.pushOnPushOff)
        inkBtn.toolTip = L10n.t("画笔批注（P）", "Ink annotation (P)")
        inkButton = inkBtn
        let laserBtn = FlatBigButton()
        laserBtn.configure(title: L10n.t("激光", "Laser"), symbol: "smallcircle.filled.circle", action: #selector(laserTapped), target: self, fontSize: 13.5, hPad: 12, height: 40)
        laserBtn.setButtonType(.pushOnPushOff)
        laserBtn.toolTip = L10n.t("激光笔（L）", "Laser pointer (L)")
        laserButton = laserBtn
        let toolsRow = NSStackView(views: [inkBtn, laserBtn])
        toolsRow.orientation = .horizontal
        toolsRow.distribution = .fillEqually
        toolsRow.spacing = 8

        // ── Contextual ink bar: 2 rows, big dropdowns + big action buttons ───
        let brushPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        brushPopup.controlSize = .large
        brushPopup.font = .systemFont(ofSize: 12.5, weight: .semibold)
        for (t, id) in [(L10n.t("圆珠笔", "Pen"), "pen"), (L10n.t("荧光笔", "Highlighter"), "highlighter")] {
            brushPopup.addItem(withTitle: t)
            brushPopup.lastItem?.representedObject = id
        }
        brushPopup.target = self
        brushPopup.action = #selector(inkBrushChanged(_:))
        brushPopup.toolTip = L10n.t("笔刷类型（圆珠笔 / 荧光笔）", "Brush type (pen / highlighter)")
        brushPopup.translatesAutoresizingMaskIntoConstraints = false
        brushPopup.heightAnchor.constraint(equalToConstant: 32).isActive = true
        inkBrushPopup = brushPopup
        let colorPopup = NSPopUpButton(frame: .zero, pullsDown: false)
        colorPopup.controlSize = .large
        colorPopup.font = .systemFont(ofSize: 12.5, weight: .semibold)
        for (t, hex) in [(L10n.t("红色", "Red"), "#ff3b30"), (L10n.t("黄色", "Yellow"), "#ffd60a"), (L10n.t("绿色", "Green"), "#32d74b"), (L10n.t("蓝色", "Blue"), "#0a84ff")] {
            colorPopup.addItem(withTitle: t)
            colorPopup.lastItem?.representedObject = hex
        }
        colorPopup.target = self
        colorPopup.action = #selector(inkColorChanged(_:))
        colorPopup.toolTip = L10n.t("墨迹颜色", "Ink color")
        colorPopup.translatesAutoresizingMaskIntoConstraints = false
        colorPopup.heightAnchor.constraint(equalToConstant: 32).isActive = true
        inkColorPopup = colorPopup
        let ctxRow1 = NSStackView(views: [brushPopup, colorPopup])
        ctxRow1.orientation = .horizontal
        ctxRow1.alignment = .centerY
        ctxRow1.spacing = 6
        ctxRow1.distribution = .fillEqually
        func ctxButton(_ title: String, action: Selector, tip: String) -> FlatBigButton {
            let b = FlatBigButton()
            b.configure(title: title, symbol: nil, action: action, target: self, fontSize: 12, hPad: 8, height: 38)
            b.toolTip = tip
            return b
        }
        let inkUndo = ctxButton(L10n.t("撤销", "Undo"), action: #selector(inkUndoPressed), tip: L10n.t("撤销上一笔（Z）", "Undo last stroke (Z)"))
        inkUndoButton = inkUndo
        let inkRedo = ctxButton(L10n.t("重做", "Redo"), action: #selector(inkRedoPressed), tip: L10n.t("重做上一笔（⇧Z）", "Redo last stroke (⇧Z)"))
        inkRedoButton = inkRedo
        let whiteCanvas = ctxButton(L10n.t("白画布", "White Canvas"), action: #selector(whiteCanvasPressed), tip: L10n.t("白画布（⌃⇧K）", "White canvas (⌃⇧K)"))
        whiteCanvas.setButtonType(.pushOnPushOff)
        whiteCanvasButton = whiteCanvas
        let inkClear = ctxButton(L10n.t("清除本页", "Clear"), action: #selector(inkClearPagePressed), tip: L10n.t("清除当前页全部批注", "Clear annotations on this slide"))
        inkClearPageButton = inkClear
        let ctxRow2 = NSStackView(views: [inkUndo, inkRedo, whiteCanvas, inkClear])
        ctxRow2.orientation = .horizontal
        ctxRow2.distribution = .fillEqually
        ctxRow2.spacing = 8
        let inkStack = NSStackView(views: [ctxRow1, ctxRow2])
        inkStack.orientation = .vertical
        inkStack.alignment = .leading
        inkStack.spacing = 8
        inkStack.isHidden = true
        inkBar = inkStack

        // ── Notes header + fixed 150px editable notes (expand to 230) ─────────
        let notesCap = NSTextField(labelWithString: L10n.t("备注", "Notes"))
        notesCap.font = .systemFont(ofSize: 11, weight: .semibold)
        notesCap.textColor = .secondaryLabelColor
        let capSpacer = NSView()
        capSpacer.setContentHuggingPriority(.init(1), for: .horizontal)
        let expand = FlatBigButton()
        expand.configure(title: L10n.t("展开 ↑", "Expand ↑"), symbol: nil, action: #selector(toggleNotesExpand), target: self, fontSize: 11, hPad: 8, height: 30)
        expandNotesButton = expand
        let layoutBtn = FlatBigButton()
        layoutBtn.configure(title: L10n.t("布局 ▾", "Layout ▾"), symbol: nil, action: #selector(showHUDLayoutMenu), target: self, fontSize: 11, hPad: 8, height: 30)
        layoutBtn.toolTip = L10n.t("切换演讲者布局（标准 / 备注优先 / 下一页优先）", "Presenter layout (Standard / Notes / Next)")
        layoutCycleButton = layoutBtn
        let notesCapRow = NSStackView(views: [notesCap, capSpacer, layoutBtn, expand])
        notesCapRow.orientation = .horizontal
        notesCapRow.alignment = .centerY
        notesCapRow.spacing = 6
        layoutBtn.widthAnchor.constraint(equalToConstant: 70).isActive = true
        expand.widthAnchor.constraint(equalToConstant: 64).isActive = true
        notes.isEditable = true
        notes.isSelectable = true
        notes.isRichText = false
        notes.drawsBackground = false
        notes.backgroundColor = .clear
        notes.font = .systemFont(ofSize: 13)
        notes.textColor = .labelColor
        notes.allowsUndo = true
        notes.isAutomaticQuoteSubstitutionEnabled = false
        notes.isAutomaticDashSubstitutionEnabled = false
        notes.isAutomaticTextReplacementEnabled = false
        notes.isVerticallyResizable = true
        notes.isHorizontallyResizable = false
        notes.autoresizingMask = [.width]
        notes.textContainerInset = NSSize(width: 5, height: 5)
        notes.textContainer?.widthTracksTextView = true
        notes.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        notes.placeholderString = L10n.t("本页无备注", "No notes on this slide")
        notes.delegate = self
        notesScroll.documentView = notes
        notesScroll.hasVerticalScroller = true
        notesScroll.autohidesScrollers = true
        notesScroll.borderType = .noBorder
        notesScroll.drawsBackground = false
        notesScroll.backgroundColor = .clear
        notesScroll.translatesAutoresizingMaskIntoConstraints = false
        notes.translatesAutoresizingMaskIntoConstraints = true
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
        nextTitle.lineBreakMode = .byTruncatingTail

        func makeRouteButton(_ title: String, _ action: Selector, _ tip: String) -> NSButton {
            let b = NSButton(title: title, target: self, action: action)
            b.bezelStyle = .rounded
            b.controlSize = .regular
            b.font = .systemFont(ofSize: 13, weight: .semibold)
            b.toolTip = tip
            b.translatesAutoresizingMaskIntoConstraints = false
            b.widthAnchor.constraint(equalToConstant: 30).isActive = true
            b.heightAnchor.constraint(equalToConstant: 26).isActive = true
            return b
        }
        let routeLeft = makeRouteButton("←", #selector(routeLeftTapped), L10n.t("上一张 / 上一条片段（←）", "Previous slide / fragment (←)"))
        let routeUp = makeRouteButton("↑", #selector(routeUpTapped), L10n.t("上一垂直子页（↑）", "Previous vertical sub-slide (↑)"))
        let routeDown = makeRouteButton("↓", #selector(routeDownTapped), L10n.t("下一垂直子页（↓）", "Next vertical sub-slide (↓)"))
        let routeRight = makeRouteButton("→", #selector(routeRightTapped), L10n.t("下一张 / 下一条片段（→）", "Next slide / fragment (→)"))
        let helpBtn = makeRouteButton("?", #selector(shortcutsTapped), L10n.t("演讲快捷键…", "Presentation shortcuts…"))
        routeLeftButton = routeLeft
        routeUpButton = routeUp
        routeDownButton = routeDown
        routeRightButton = routeRight
        let navHeader = NSStackView(views: [nextTitle, NSView(), routeLeft, routeUp, routeDown, routeRight, helpBtn])
        navHeader.orientation = .horizontal
        navHeader.alignment = .centerY
        navHeader.spacing = 4
        navHeader.setCustomSpacing(8, after: nextTitle)
        let navDetail = NSTextField(labelWithString: "")
        navDetailLabel = navDetail
        navDetail.font = .systemFont(ofSize: 10.5)
        navDetail.textColor = .secondaryLabelColor
        navDetail.lineBreakMode = .byTruncatingTail
        navDetail.maximumNumberOfLines = 1

        nextView.configure()
        nextView.setEditingPreview(false)
        nextView.translatesAutoresizingMaskIntoConstraints = false
        let nextBox = NSView()
        nextBoxView = nextBox
        nextBoxRef = nextBox
        nextBox.wantsLayer = true
        nextBox.layer?.borderWidth = 1
        nextBox.layer?.cornerRadius = 8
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

        let prev = FlatBigButton()
        prev.configure(title: L10n.t("← 上一页", "← Prev"), symbol: nil, action: #selector(prevTapped), target: self, fontSize: 13, hPad: 8, height: 44)
        prevButton = prev
        let next = FlatBigButton()
        next.configure(title: L10n.t("下一页 →", "Next →"), symbol: nil, action: #selector(nextTapped), target: self, kind: .primary, fontSize: 13, hPad: 8, height: 44)
        nextButton = next
        let end = FlatBigButton()
        end.configure(title: L10n.t("结束演讲", "End Talk"), symbol: nil, action: #selector(endTapped), target: self, kind: .destructive, fontSize: 13, hPad: 8, height: 44)
        endButton = end
        let buttons = NSStackView(views: [prev, next, end])
        buttons.orientation = .horizontal
        buttons.distribution = .fillEqually
        buttons.spacing = 10

        let flexSpacer = NSView()
        flexSpacer.setContentHuggingPriority(.init(1), for: .vertical)
        let notesCard = NSView()
        notesCard.translatesAutoresizingMaskIntoConstraints = false
        notesCard.wantsLayer = true
        notesCard.layer?.cornerRadius = 12
        notesCard.layer?.borderWidth = 1
        notesCardView = notesCard
        notesCapRow.translatesAutoresizingMaskIntoConstraints = false
        notesScroll.translatesAutoresizingMaskIntoConstraints = false
        notesCard.addSubview(notesCapRow)
        notesCard.addSubview(notesScroll)
        NSLayoutConstraint.activate([
            notesCapRow.topAnchor.constraint(equalTo: notesCard.topAnchor),
            notesCapRow.leadingAnchor.constraint(equalTo: notesCard.leadingAnchor, constant: 10),
            notesCapRow.trailingAnchor.constraint(equalTo: notesCard.trailingAnchor, constant: -10),
            notesCapRow.heightAnchor.constraint(equalToConstant: 32),
            notesScroll.topAnchor.constraint(equalTo: notesCapRow.bottomAnchor),
            notesScroll.leadingAnchor.constraint(equalTo: notesCard.leadingAnchor, constant: 8),
            notesScroll.trailingAnchor.constraint(equalTo: notesCard.trailingAnchor, constant: -8),
            notesScroll.bottomAnchor.constraint(equalTo: notesCard.bottomAnchor, constant: -8)
        ])
        let stack = NSStackView(views: [timerRow, toolsRow, inkStack, notesCard, embeddedNotesLabel, navHeader, navDetail, nextBox, flexSpacer, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        let nh = notesScroll.heightAnchor.constraint(equalToConstant: 150)
        nh.priority = .defaultHigh
        notesHeightConstraint = nh
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            timerRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            toolsRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            inkStack.widthAnchor.constraint(equalTo: stack.widthAnchor),
            ctxRow1.widthAnchor.constraint(equalTo: stack.widthAnchor),
            ctxRow2.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notesCard.widthAnchor.constraint(equalTo: stack.widthAnchor),
            notesScroll.widthAnchor.constraint(equalTo: notesCard.widthAnchor, constant: -16),
            notesScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 110),
            nh,
            embeddedNotesLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            navHeader.widthAnchor.constraint(equalTo: stack.widthAnchor),
            navDetail.widthAnchor.constraint(equalTo: stack.widthAnchor),
            nextBox.widthAnchor.constraint(equalTo: stack.widthAnchor),
            nextBox.heightAnchor.constraint(equalTo: nextBox.widthAnchor, multiplier: 9.0 / 16.0),
            nextView.leadingAnchor.constraint(equalTo: nextBox.leadingAnchor),
            nextView.trailingAnchor.constraint(equalTo: nextBox.trailingAnchor),
            nextView.topAnchor.constraint(equalTo: nextBox.topAnchor),
            nextView.bottomAnchor.constraint(equalTo: nextBox.bottomAnchor),
            buttons.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
        let cardH = notesCard.heightAnchor.constraint(equalTo: notesScroll.heightAnchor, constant: 40)
        cardH.priority = .defaultHigh
        cardH.isActive = true
        let embHeight = embeddedNotesLabel.heightAnchor.constraint(equalToConstant: 0)
        embHeight.isActive = true
        embeddedNotesHeight = embHeight
        refreshToolStyles()
    }

    private func finishNotesEditingIfNeeded(returnFocus: Bool = true) {
        guard window?.firstResponder === notes else { return }
        noteTask?.cancel()
        onNoteChanged?(currentNotesText)
        if returnFocus { onNotesEditingFinished?() }
    }

    var currentNotesText: String { notes.stringValue }

    func debugSimulateNotesMouseExit() { finishNotesEditingIfNeeded() }
    func debugInsertNoteText(_ text: String) {
        notes.insertText(text, replacementRange: notes.selectedRange())
    }
    var debugNotesEditingText: String { notes.stringValue }
    var debugNotesIsFirstResponder: Bool { window?.firstResponder === notes }
    var currentFragmentVisibleForRemote: Int { lastNavigation?.fragmentVisible ?? 0 }
    var debugLayoutPresetInfo: String { "preset=\(hudLayoutPreset) notesH=\(Int(notesHeightConstraint?.constant ?? -1)) nextHidden=\(nextBoxRef?.isHidden ?? false)" }
    func debugCycleHUDLayout() { cycleHUDLayout() }

    @objc private func showHUDLayoutMenu() {
        let menu = NSMenu(title: L10n.t("演讲者布局", "Presenter Layout"))
        let titles = [L10n.t("标准视图", "Standard"), L10n.t("备注优先（大备注）", "Notes priority"), L10n.t("下一页优先（大预览）", "Next-slide priority")]
        for (i, title) in titles.enumerated() {
            let item = NSMenuItem(title: title, action: #selector(layoutMenuChosen(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            item.state = (hudLayoutPreset == i) ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let exp = NSMenuItem(title: notesExpanded ? L10n.t("收起备注", "Collapse notes") : L10n.t("展开备注", "Expand notes"), action: #selector(toggleNotesExpand), keyEquivalent: "")
        exp.target = self
        menu.addItem(exp)
        if let btn = layoutCycleButton {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: btn.bounds.height + 4), in: btn)
        } else {
            menu.popUp(positioning: nil, at: NSPoint(x: 0, y: 0), in: self)
        }
    }

    @objc private func layoutMenuChosen(_ sender: NSMenuItem) {
        let preset = max(0, min(2, sender.tag))
        hudLayoutPreset = preset
        applyHUDLayoutPreset()
    }

    @objc private func cycleHUDLayout() {
        hudLayoutPreset = (hudLayoutPreset + 1) % 3
        applyHUDLayoutPreset()
    }

    private func applyHUDLayoutPreset() {
        notesExpanded = false
        switch hudLayoutPreset {
        case 1: // notes first
            notesHeightConstraint?.constant = 280
            nextBoxRef?.isHidden = true
        case 2: // next slide first
            notesHeightConstraint?.constant = 110
            nextBoxRef?.isHidden = false
        default:
            notesHeightConstraint?.constant = 150
            nextBoxRef?.isHidden = false
        }
        if let b = expandNotesButton as? FlatBigButton {
            b.setFlatTitle(hudLayoutPreset == 1 ? L10n.t("收起 ↓", "Collapse ↓") : L10n.t("展开 ↑", "Expand ↑"))
        }
        let names = [L10n.t("标准", "Standard"), L10n.t("备注优先", "Notes"), L10n.t("下一页优先", "Next")][hudLayoutPreset]
        (layoutCycleButton as? FlatBigButton)?.setFlatTitle(L10n.t("布局 ▾", "Layout ▾"))
        layoutCycleButton?.toolTip = L10n.t("当前：\(names) · 点击切换布局", "Current: \(names) · Click to switch layout")
    }

    @objc private func toggleNotesExpand() {
        notesExpanded.toggle()
        notesHeightConstraint?.constant = notesExpanded ? 230 : 150
        if let b = expandNotesButton as? FlatBigButton {
            b.setFlatTitle(notesExpanded ? L10n.t("收起 ↓", "Collapse ↓") : L10n.t("展开 ↑", "Expand ↑"))
        }
    }

    @objc private func inkColorChanged(_ sender: NSPopUpButton) {
        if let hex = sender.selectedItem?.representedObject as? String { onInkColor?(hex) }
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
        moveSpaceButton?.title = L10n.t("移动", "Move")
        moveSpaceButton?.toolTip = L10n.t("把观众窗移到某块显示器或某个桌面", "Move the audience window to a display or desktop")
        toolsCaptionLabel?.stringValue = L10n.t("演示工具", "TOOLS")
        audienceCaptionLabel?.stringValue = L10n.t("观众画面", "AUDIENCE SCREEN")
        notes.placeholderString = L10n.t("本页无备注", "No notes on this slide")
        nextTitleLabel?.stringValue = L10n.t("下一页", "Next slide")
        (prevButton as? FlatBigButton)?.setFlatTitle(L10n.t("← 上一页", "← Prev"))
        (nextButton as? FlatBigButton)?.setFlatTitle(L10n.t("下一页 →", "Next →"))
        (endButton as? FlatBigButton)?.setFlatTitle(L10n.t("结束演讲", "End Talk"))
        if let nav = lastNavigation {
            applyNavigation(nav, deck: currentDeck)
        }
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
        let currentHex = AppModel.shared.inkColor
        if let idx = inkColorPopup?.itemArray.firstIndex(where: { ($0.representedObject as? String) == currentHex }) {
            inkColorPopup?.selectItem(at: idx)
        }
        inkColorPopup?.toolTip = L10n.t("墨迹颜色", "Ink color")
        expandNotesButton?.toolTip = L10n.t("展开 / 收起备注框", "Expand / collapse notes")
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
        resetButton?.title = "↺"
        resetButton?.toolTip = L10n.t("重置计时", "Reset timer")
        timerMoreButton?.toolTip = L10n.t("计时选项（模式 / 目标时长 / 重置）", "Timer options (mode / target / reset)")
        updateTargetButtonTooltip()
        refreshToolStyles()
        refreshTileStyles()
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
        (whiteCanvasButton as? FlatBigButton)?.setSelected(on)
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
    var debugNotesString: String { currentNotesText }
    var debugPageJumpVisible: Bool { !(pageJumpButton?.isHidden ?? true) }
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
        inkBarContainer?.isHidden = !on
    }
    @objc private func laserTapped() { onToggleLaser?() }

    func setInkActive(_ on: Bool) {
        inkButton?.state = on ? .on : .off
        inkBar?.isHidden = !on
        inkBarContainer?.isHidden = !on
        inkButton?.toolTip = on ? L10n.t("画笔：正在批注（P 关闭）", "Ink on (P to stop)")
                                : L10n.t("画笔批注（P）", "Ink annotation (P)")
        refreshToolStyles()
    }
    func setLaserActive(_ on: Bool) {
        laserButton?.state = on ? .on : .off
        laserButton?.toolTip = on ? L10n.t("激光笔：已开启（L 关闭）", "Laser on (L to stop)")
                                : L10n.t("激光笔（L）", "Laser pointer (L)")
        refreshToolStyles()
    }

    @objc private func blackoutTapped() { onBlackout?() }

    @objc private func whiteoutTapped() { onWhiteout?() }

    func setWhiteoutActive(_ on: Bool) {
        whiteoutButton?.state = on ? .on : .off
        whiteoutButton?.title = on ? L10n.t("恢复", "Resume") : L10n.t("白屏", "White")
        whiteoutButton?.image = NSImage(systemSymbolName: on ? "play.rectangle.fill" : "sun.max",
                                        accessibilityDescription: nil)
        whiteoutButton?.toolTip = on ? L10n.t("恢复观众画面（W）", "Restore audience (W)") : L10n.t("观众窗白屏（W）", "White out audience (W)")
        refreshTileStyles()
    }

    func setBlackoutActive(_ on: Bool) {
        blackoutButton?.state = on ? .on : .off
        blackoutButton?.title = on ? L10n.t("恢复", "Resume") : L10n.t("黑屏", "Black")
        blackoutButton?.image = NSImage(systemSymbolName: on ? "play.rectangle.fill" : "rectangle.fill",
                                        accessibilityDescription: nil)
        blackoutButton?.toolTip = on ? L10n.t("恢复观众画面（B）", "Restore audience (B)") : L10n.t("观众窗黑屏（B）", "Black out audience (B)")
        refreshTileStyles()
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
        freezeButton?.title = on ? L10n.t("已冻结", "Frozen") : L10n.t("冻结", "Freeze")
        freezeButton?.image = NSImage(systemSymbolName: on ? "snowflake.circle.fill" : "snowflake", accessibilityDescription: nil)
        refreshTileStyles()
    }

    func setBreakState(active: Bool, remaining: Int?) {
        breakRemaining = active ? (remaining ?? 0) : nil
        if active {
            let secs = max(0, remaining ?? 0)
            breakButton?.title = L10n.t("结束 \(String(format: "%02d:%02d", secs / 60, secs % 60))",
                                        "End \(String(format: "%02d:%02d", secs / 60, secs % 60))")
            breakButton?.image = NSImage(systemSymbolName: "stop.circle.fill", accessibilityDescription: nil)
        } else {
            breakButton?.title = L10n.t("休息", "Break")
            breakButton?.image = NSImage(systemSymbolName: "cup.and.saucer", accessibilityDescription: nil)
        }
        refreshTileStyles()
    }

    func debugFocusNotes() {
        window?.makeFirstResponder(notes)
        notes.setSelectedRange(NSRange(location: (notes.string as NSString).length, length: 0))
    }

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
            notesCardView?.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.75).cgColor
            notesCardView?.layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.35).cgColor
            let sep = NSColor.separatorColor.withAlphaComponent(0.75).cgColor
            let fill = NSColor.controlBackgroundColor.withAlphaComponent(0.45).cgColor
            for box in [stageStepperBox, timerCardBox, toolsBox, modeChipBox] {
                box?.layer?.borderColor = sep
                box?.layer?.backgroundColor = fill
            }
            hairlineView?.layer?.backgroundColor = sep
            inkBarContainer?.layer?.borderColor = NSColor.controlAccentColor.withAlphaComponent(0.4).cgColor
            inkBarContainer?.layer?.backgroundColor = NSColor.controlAccentColor.withAlphaComponent(0.06).cgColor
            refreshToolStyles()
            refreshTileStyles()
        }
    }

    private func refreshToolStyles() {
        if let b = inkButton as? FlatBigButton { b.setSelected(b.state == .on) }
        if let b = laserButton as? FlatBigButton { b.setSelected(b.state == .on) }
    }

    private func refreshTileStyles() {
        let tiles: [(NSButton?, Bool)] = [
            (freezeButton, freezeActive),
            (blackoutButton, blackoutButton?.state == .on),
            (whiteoutButton, whiteoutButton?.state == .on),
            (breakButton, breakRemaining != nil),
        ]
        for (btn, on) in tiles {
            guard let b = btn else { continue }
            let border = on ? NSColor.controlAccentColor.withAlphaComponent(0.75).cgColor : NSColor.separatorColor.withAlphaComponent(0.75).cgColor
            b.layer?.borderColor = border
            b.layer?.backgroundColor = (on ? NSColor.controlAccentColor.withAlphaComponent(0.13) : NSColor.controlBackgroundColor.withAlphaComponent(0.45)).cgColor
            b.contentTintColor = on ? .controlAccentColor : .labelColor
        }
    }

    /// Force the next-slide thumbnail to reload the deck (new document / re-render).
    func invalidateDeck() {
        deckLoaded = false
        lastPreviewSignature = ""
        lastPreviewPushAt = Date.distantPast
        previewResyncWork?.cancel()
        previewApplyWork?.cancel()
    }

    var debugNavDetailText: String { navDetailLabel?.stringValue ?? "" }
    var debugNextTitleText: String { nextTitleLabel?.stringValue ?? "" }
    var debugNextButtonTitle: String { (nextButton as? FlatBigButton)?.title ?? "" }

    func debugNextView(_ completion: @escaping (String) -> Void) {
        nextView.evaluateJavaScript("(function(){var ind=Reveal.getIndices();var img=document.querySelector('.slide.present img, section.present img');var col='';if(img){var c=document.createElement('canvas');c.width=1;c.height=1;var x=c.getContext('2d');x.drawImage(img,0,0,1,1);var d=x.getImageData(0,0,1,1).data;col=d[0]+','+d[1]+','+d[2];}var cs=Reveal.getCurrentSlide();var fv=cs?cs.querySelectorAll('.fragment.visible').length:-1;var ft=cs?cs.querySelectorAll('.fragment').length:-1;return JSON.stringify({h:ind.h,total:Reveal.getTotalSlides(),img:img?img.src.length:0,col:col,fv:fv,ft:ft});})()") { result, _ in
            completion((result as? String) ?? "err")
        }
    }

    func update(deck: MarkdownDeck, index: Int, forceNotes: Bool, embeddedNote: String = "") {
        if index != self.index {
            let editing = window?.firstResponder === notes
            if editing {
                noteTask?.cancel()
                let text = currentNotesText
                window?.makeFirstResponder(nil)
                onNoteChanged?(text)
            }
        }
        self.index = index
        total = max(1, deck.slides.count)
        let pageInfo = deck.countedPageInfo(for: index)
        pageLabel.stringValue = "\(pageInfo.current)/\(pageInfo.total)"
        pageJumpButton?.isHidden = (pageJumpProvider?().isEmpty ?? true)
        let notesEditing = window?.firstResponder === notes
        if !notesEditing {
            let text = deck.slides.indices.contains(index)
                ? deck.slides[index].notes.joined(separator: "\n") : ""
            if notes.stringValue != text { notes.stringValue = text }
        }
        let trimmedEmbedded = embeddedNote.trimmingCharacters(in: .whitespacesAndNewlines)
        embeddedNotesLabel.stringValue = trimmedEmbedded.isEmpty ? "" : L10n.t("PDF 注释：", "PDF note: ") + trimmedEmbedded
        embeddedNotesLabel.isHidden = trimmedEmbedded.isEmpty
        embeddedNotesHeight?.constant = trimmedEmbedded.isEmpty ? 0 : 64
        currentDeck = deck
        var state: HUDRouteState
        if let nav = lastNavigation, nav.flatIndex == index {
            state = nav
        } else {
            state = HUDRouteState()
            state.flatIndex = index
            state.horizontalIndex = index
            state.horizontalTotal = total
            state.left = index > 0
            state.right = index < total - 1
            state.isPDF = isPDFDeck
        }
        applyNavigation(state, deck: deck)
    }

    func setPDFMode(_ on: Bool) {
        isPDFDeck = on
        if let nav = lastNavigation {
            var st = nav
            st.isPDF = on
            lastNavigation = st
            applyNavigation(st, deck: currentDeck)
        }
    }

    func updateNavigation(_ state: HUDRouteState) {
        lastNavigation = state
        applyNavigation(state, deck: currentDeck)
    }

    private func updateNotesClickHighlight(fragmentVisible: Int) {
        guard window?.firstResponder !== notes else { return }
        let text = notes.string
        let full = NSRange(location: 0, length: (text as NSString).length)
        notes.layoutManager?.removeTemporaryAttribute(.backgroundColor, forCharacterRange: full)
        notes.layoutManager?.removeTemporaryAttribute(.foregroundColor, forCharacterRange: full)
        guard let seg = ClickNoteMarkers.activeSegment(in: text, fragmentVisible: fragmentVisible), seg.range.length > 0 else { return }
        notes.layoutManager?.addTemporaryAttribute(.backgroundColor, value: NSColor.selectedTextBackgroundColor.withAlphaComponent(0.45), forCharacterRange: seg.range)
        notes.scrollRangeToVisible(seg.range)
    }

    private func routeTitle(_ next: Bool, state: HUDRouteState, isLast: Bool) -> String {
        if next {
            if state.nextFragment {
                return L10n.t("下一条片段 \(min(state.fragmentTotal, state.fragmentVisible + 1))/\(state.fragmentTotal)",
                              "Next fragment \(min(state.fragmentTotal, state.fragmentVisible + 1))/\(state.fragmentTotal)")
            }
            if state.hasVertical && state.down && !isLast {
                return L10n.t("↓ 下一垂直子页", "↓ Next vertical")
            }
            return isLast ? L10n.t("演示结束", "End of presentation") : L10n.t("下一页 →", "Next →")
        } else {
            if state.prevFragment {
                return L10n.t("撤回上一条片段", "Undo fragment")
            }
            if state.hasVertical && state.up {
                return L10n.t("↑ 上一垂直子页", "↑ Previous vertical")
            }
            return L10n.t("← 上一页", "← Prev")
        }
    }

    private func applyNavigation(_ state: HUDRouteState, deck: MarkdownDeck?) {
        let totalSlides = max(1, total)
        let isLast = state.flatIndex >= totalSlides - 1
        let endShown = isLast && !state.nextFragment
        nextEndOverlay.isHidden = !endShown
        nextEndLabel.stringValue = L10n.t("演示结束", "End of presentation")

        routeLeftButton?.isEnabled = state.left
        routeRightButton?.isEnabled = state.right
        routeUpButton?.isEnabled = state.up
        routeDownButton?.isEnabled = state.down
        routeLeftButton?.toolTip = state.left ? L10n.t("上一张 / 上一条片段（←）", "Previous slide / fragment (←)") : L10n.t("没有上一张", "No previous slide")
        routeRightButton?.toolTip = state.right ? L10n.t("下一张 / 下一条片段（→）", "Next slide / fragment (→)") : L10n.t("没有下一张", "No next slide")
        routeUpButton?.toolTip = state.up ? L10n.t("上一垂直子页（↑）", "Previous vertical sub-slide (↑)") : L10n.t("没有上一垂直子页", "No previous vertical sub-slide")
        routeDownButton?.toolTip = state.down ? L10n.t("下一垂直子页（↓）", "Next vertical sub-slide (↓)") : L10n.t("没有下一垂直子页", "No next vertical sub-slide")

        if state.nextFragment {
            let n = min(state.fragmentTotal, state.fragmentVisible + 1)
            nextTitleLabel?.stringValue = L10n.t("下一步：片段 \(n)/\(state.fragmentTotal)", "Next: fragment \(n)/\(state.fragmentTotal)")
        } else if endShown {
            nextTitleLabel?.stringValue = L10n.t("演示结束", "End of presentation")
        } else if state.hasVertical && state.down {
            nextTitleLabel?.stringValue = L10n.t("下一步：下一垂直子页 ↓", "Next: vertical sub-slide ↓")
        } else {
            nextTitleLabel?.stringValue = L10n.t("下一页", "Next slide")
        }

        if let b = prevButton as? FlatBigButton {
            b.setFlatTitle(routeTitle(false, state: state, isLast: isLast))
        }
        if let b = nextButton as? FlatBigButton {
            b.setFlatTitle(routeTitle(true, state: state, isLast: isLast))
        }

        var parts: [String] = []
        if state.isPDF {
            parts.append(L10n.t("横向 \(state.flatIndex + 1)/\(totalSlides)", "Horizontal \(state.flatIndex + 1)/\(totalSlides)"))
        } else if state.hasVertical && state.verticalTotal > 1 {
            parts.append(L10n.t("横向 \(state.horizontalIndex + 1)/\(max(1, state.horizontalTotal)) · 垂直 \(state.verticalIndex + 1)/\(max(1, state.verticalTotal))",
                                "H \(state.horizontalIndex + 1)/\(max(1, state.horizontalTotal)) · V \(state.verticalIndex + 1)/\(max(1, state.verticalTotal))"))
        } else {
            let hTotal = max(1, state.horizontalTotal)
            let hPos = min(state.horizontalIndex + 1, hTotal)
            parts.append(L10n.t("横向 \(hPos)/\(hTotal)", "Horizontal \(hPos)/\(hTotal)"))
        }
        if !state.isPDF && state.fragmentTotal > 0 {
            let shown = min(state.fragmentVisible, state.fragmentTotal)
            let dots = String(repeating: "●", count: shown) + String(repeating: "○", count: state.fragmentTotal - shown)
            parts.append(L10n.t("片段 \(dots) \(shown)/\(state.fragmentTotal)", "Fragments \(dots) \(shown)/\(state.fragmentTotal)"))
        } else if !state.isPDF && state.left || !state.isPDF && state.right {
            parts.append(L10n.t("本页无片段", "No fragments"))
        }
        if !state.isPDF {
            parts.append(L10n.t("Alt+方向键跳过片段", "Alt+arrows skip fragments"))
            if !state.hasVertical {
                parts.append(L10n.t("无垂直子页", "No vertical slides"))
            }
        }
        let detail = parts.joined(separator: " · ")
        navDetailLabel?.stringValue = detail
        navDetailLabel?.toolTip = detail
        if !state.isPDF { updateNotesClickHighlight(fragmentVisible: state.fragmentVisible) }

        guard let deck else { return }
        let target: Int
        var visibleOverride: Int?
        if state.nextFragment && !state.isPDF {
            target = state.flatIndex
            visibleOverride = min(state.fragmentTotal, state.fragmentVisible + 1)
        } else if !isLast {
            target = min(state.flatIndex + 1, totalSlides - 1)
        } else {
            target = state.flatIndex
        }
        let signature = "\(target)|\(visibleOverride ?? -1)|\(deck.slides.count)|\(state.isPDF)"
        if !deckLoaded {
            nextView.push(deck: deck, jumpTo: target, clean: true)
            deckLoaded = true
            lastPreviewSignature = signature
            lastPreviewPushAt = Date()
            scheduleFragmentApply(visibleOverride, delay: 0.55)
        } else if signature != lastPreviewSignature {
            // The first route state can arrive right after the initial HUD
            // push. Let the push settle before issuing goToSlide, otherwise the
            // delayed load jump overwrites the correct target.
            let elapsed = Date().timeIntervalSince(lastPreviewPushAt)
            if elapsed < 0.65 {
                previewResyncWork?.cancel()
                let remaining = 0.65 - elapsed + 0.02
                let work = DispatchWorkItem { [weak self] in
                    guard let self else { return }
                    if let nav = self.lastNavigation {
                        self.applyNavigation(nav, deck: self.currentDeck)
                    }
                }
                previewResyncWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + remaining, execute: work)
                return
            }
            lastPreviewSignature = signature
            nextView.goToSlide(target)
            scheduleFragmentApply(visibleOverride, delay: 0.22)
        }
    }

    private func scheduleFragmentApply(_ visible: Int?, delay: TimeInterval) {
        previewApplyWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let js = """
            (function(){
              var s=Reveal.getCurrentSlide();
              if(!s) return 0;
              var fs=Array.prototype.slice.call(s.querySelectorAll('.fragment:not(.disabled)'));
              var n=\(visible ?? -1);
              var groups=fs.map(function(el,i){var raw=el.getAttribute('data-fragment-index');return {key:raw!==null?('x'+parseFloat(raw)):('a'+i),num:raw!==null?parseFloat(raw):null,i:i};});
              groups.sort(function(a,b){ if(a.num!==null&&b.num!==null&&a.num!==b.num)return a.num-b.num; if(a.num!==null&&b.num===null)return -1; if(a.num===null&&b.num!==null)return 1; return a.i-b.i; });
              var stepMap={},step=0; groups.forEach(function(g){ if(stepMap[g.key]===undefined){step+=1;stepMap[g.key]=step;} });
              fs.forEach(function(el,i){ var raw=el.getAttribute('data-fragment-index'); var key=raw!==null?('x'+parseFloat(raw)):('a'+i); var st=stepMap[key]||0; el.classList.toggle('visible', n<0 ? true : st<=n); el.classList.remove('current-fragment'); });
              return fs.length;
            })()
            """
            self.nextView.evaluateJavaScript(js, completionHandler: nil)
        }
        previewApplyWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func updatePauseButtonTitle() {
        if let b = pauseButton as? FlatBigButton {
            b.setFlatTitle(timerRunning ? L10n.t("暂停", "Pause") : L10n.t("继续", "Resume"))
            b.setSymbol(timerRunning ? "pause.fill" : "play.fill")
        }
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
        let m = timerMoreButton?.frame.size ?? .zero
        return "pause=[\(pauseButton?.title ?? "")] \(Int(p.width))x\(Int(p.height)) reset=[\(resetButton?.title ?? "")] \(Int(r.width))x\(Int(r.height)) more=[\(timerMoreButton?.title ?? "")] \(Int(m.width))x\(Int(m.height)) chip=[\(modeChipLabel?.stringValue ?? "")]"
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
        modeChipLabel?.stringValue = timerMode == "countdown" ? L10n.t("倒计时", "Countdown") : L10n.t("秒表", "Stopwatch")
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
        let mode: PresentationTimerModel.Mode = timerMode == "countdown" ? .countdown : .stopwatch
        let result = PresentationTimerModel.evaluate(elapsedSeconds: secs, targetSeconds: timerTarget, mode: mode)
        timerLabel.stringValue = result.text
        switch result.stage {
        case .red: timerLabel.textColor = .systemRed
        case .orange: timerLabel.textColor = .systemOrange
        case .purple: timerLabel.textColor = purple
        case .normal: timerLabel.textColor = green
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

    @objc private func showTimerMoreMenu(_ sender: NSButton) {
        let menu = NSMenu(title: L10n.t("计时选项", "Timer Options"))
        let modeTitle = timerMode == "countdown" ? L10n.t("切换到秒表", "Switch to Stopwatch") : L10n.t("切换到倒计时", "Switch to Countdown")
        let modeItem = NSMenuItem(title: modeTitle, action: #selector(toggleTimerModeFromMenu), keyEquivalent: "")
        modeItem.target = self
        menu.addItem(modeItem)
        menu.addItem(.separator())
        let header = NSMenuItem(title: L10n.t("计时时长 / 目标", "Duration / Target"), action: nil, keyEquivalent: "")
        header.isEnabled = false
        menu.addItem(header)
        let options = timerMode == "countdown" ? [5, 10, 15, 20, 30, 45, 60] : [0, 5, 10, 15, 20, 30, 45, 60]
        for minutes in options {
            let title = minutes == 0 ? L10n.t("不设目标", "No target") : L10n.t("\(minutes) 分钟", "\(minutes) min")
            let item = NSMenuItem(title: title, action: #selector(timerTargetChosen(_:)), keyEquivalent: "")
            item.target = self
            item.tag = minutes
            item.state = (minutes * 60) == timerTarget ? .on : .off
            menu.addItem(item)
        }
        menu.addItem(.separator())
        let resetItem = NSMenuItem(title: L10n.t("重置计时", "Reset Timer"), action: #selector(resetTimerFromMenu), keyEquivalent: "")
        resetItem.target = self
        menu.addItem(resetItem)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func toggleTimerModeFromMenu() { toggleTimerModeTapped() }
    @objc private func resetTimerFromMenu() { resetTimerTapped() }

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

    override func layout() {
        super.layout()
        let compact = bounds.width < 330
        if modeChipLabel?.isHidden != compact { modeChipLabel?.isHidden = compact }
    }

    func debugLayoutInfo() -> String {
        let ts = timerRowView?.frame.width ?? 0
        let lf = timerLabel.frame, cf = modeChipBox?.frame ?? .zero, pf = pauseButton?.frame ?? .zero, rf = resetButton?.frame ?? .zero, mf = timerMoreButton?.frame ?? .zero
        let fr = "L\(Int(lf.minX))-\(Int(lf.maxX)) C\(Int(cf.minX))-\(Int(cf.maxX)) P\(Int(pf.minX))-\(Int(pf.maxX)) R\(Int(rf.minX))-\(Int(rf.maxX)) M\(Int(mf.minX))-\(Int(mf.maxX))"
        let nb = nextBoxView?.frame ?? .zero, nf = notesScroll.frame, bf = prevButton?.superview?.frame ?? .zero, pf2 = prevButton?.frame ?? .zero, nxf = nextButton?.frame ?? .zero
        return "bottom notesY=\(Int(nf.minY)) notesH=\(Int(nf.height)) nextY=\(Int(nb.minY)) nextH=\(Int(nb.height)) btnsY=\(Int(bf.minY)) btnsH=\(Int(bf.height)) prevH=\(Int(pf2.height)) nextH2=\(Int(nxf.height)) endH=\(Int(endButton?.frame.height ?? 0)) hidden=\(prevButton?.isHidden ?? true) panel=\(Int(bounds.width))x\(Int(bounds.height)) stepper=\(Int(stageStepperBox?.frame.width ?? 0)) timerCard=\(Int(timerCardBox?.frame.width ?? 0)) timerStack=\(Int(ts)) \(fr) label=\(Int(timerLabel.frame.width)) chip=\(Int(modeChipBox?.frame.width ?? 0)) pause=\(Int(pauseButton?.frame.width ?? 0))x\(Int(pauseButton?.frame.height ?? 0)) reset=\(Int(resetButton?.frame.width ?? 0)) more=\(Int(timerMoreButton?.frame.width ?? 0)) tools=\(Int(toolsBox?.frame.width ?? 0)) ink=\(Int(inkBarContainer?.frame.width ?? 0)) inkHidden=\(inkBarContainer?.isHidden ?? true) notes=\(Int(notesScroll.frame.width))"
    }

    func debugBottomRects() -> String {
        func w(_ v: NSView?) -> String {
            guard let v else { return "nil" }
            let r = v.convert(v.bounds, to: nil)
            return "(\(Int(r.minX)),\(Int(r.minY)) \(Int(r.width))x\(Int(r.height)))"
        }
        let btnStack = prevButton?.superview
        return "hud=\(w(self)) notes=\(w(notesScroll)) nextBox=\(w(nextBoxView)) nextView=\(w(nextView)) btns=\(w(btnStack)) prev=\(w(prevButton)) end=\(w(endButton))"
    }

    var notesHeightForProbe: CGFloat { notesScroll.frame.height }

    func debugInkBarInfo() -> String {
        let frames = (inkBar?.arrangedSubviews ?? []).map { v in
            "\(type(of: v)):\(Int(v.frame.minX))-\(Int(v.frame.maxX))x\(Int(v.frame.width))"
        }.joined(separator: " ")
        return "hidden=\(inkBarContainer?.isHidden ?? true) stackHidden=\(inkBar?.isHidden ?? true) w=\(Int(inkBarContainer?.frame.width ?? 0)) \(frames)"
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
        return "notesLen=\(notes.stringValue.count) notesFrame=\(notesScroll.frame) inWindow=\(notesScroll.convert(notesScroll.bounds, to: nil)) hiddenAncestor=\(notesScroll.isHiddenOrHasHiddenAncestor)"
    }

    func debugSetNote(_ text: String) {
        notes.stringValue = text
        textDidChange(Notification(name: NSText.didChangeNotification, object: notes))
    }

    // MARK: - actions

    @objc private func shortcutsTapped() { onShowShortcuts?() }
    @objc private func routeLeftTapped() { onDirection?("left") }
    @objc private func routeUpTapped() { onDirection?("up") }
    @objc private func routeDownTapped() { onDirection?("down") }
    @objc private func routeRightTapped() { onDirection?("right") }
    @objc private func prevTapped() { onPrev?() }
    @objc private func nextTapped() { onNext?() }
    @objc private func endTapped() { onEnd?() }

    func textDidChange(_ notification: Notification) {
        guard (notification.object as AnyObject) === notes else { return }
        noteTask?.cancel()
        notes.placeholderString = notes.placeholderString
    }

    func textDidEndEditing(_ notification: Notification) {
        guard (notification.object as AnyObject) === notes else { return }
        noteTask?.cancel()
        onNoteChanged?(currentNotesText)
        if let nav = lastNavigation { updateNotesClickHighlight(fragmentVisible: nav.fragmentVisible) }
    }

    func commitNotesIfEditing(returnFocus: Bool = true) {
        finishNotesEditingIfNeeded(returnFocus: returnFocus)
    }
}


/// Dedicated multiline notes editor. Using a real NSTextView (not an
/// NSTextField field editor) keeps its own NSTextStorage, IME composition and
/// undo stack stable while the HUD updates around it.
final class NotesTextView: NSTextView {
    var placeholderString: String = "" { didSet { needsDisplay = true } }

    var stringValue: String {
        get { string }
        set { string = newValue; needsDisplay = true }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        if string.isEmpty && !placeholderString.isEmpty {
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font ?? NSFont.systemFont(ofSize: 13),
                .foregroundColor: NSColor.placeholderTextColor
            ]
            (placeholderString as NSString).draw(
                at: NSPoint(x: textContainerInset.width + 4, y: textContainerInset.height),
                withAttributes: attrs)
        }
    }
}
