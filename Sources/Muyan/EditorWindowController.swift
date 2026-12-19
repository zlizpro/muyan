import AppKit
import Foundation
import WebKit
import PDFKit
import UniformTypeIdentifiers
import CoreImage

/// Split editor window: left = markdown source (NSTextView), right = live
/// Reveal.js preview (WKWebView). `⌘\` toggles the split.
@MainActor
final class EditorWindowController: NSWindowController, NSWindowDelegate, NSOutlineViewDataSource, NSOutlineViewDelegate, NSSplitViewDelegate {
    let textView = MarkdownTextView()
    private let scrollView = NSScrollView()
    private let preview = PreviewWebView()
    private var splitView: NSSplitView!
    private var watcher: FileWatcher!
    private var renderTask: Task<Void, Never>?
    private var highlightTask: Task<Void, Never>?
    private var selectionTask: Task<Void, Never>?
    private var previewSlideIndex = 0
    private var jumpOverride: Int?
    /// Set when a transition change should self-demonstrate on next render.
    private var demoNextRender = false
    private let statusLabel = NSTextField(labelWithString: "")
    private var lastSlideCount = 1
    private var cachedWordCount = 0
    private var isDirty = false
    private var outlineScroll: NSScrollView?
    private var outlineTable: NSTableView?
    private var outlineWidth: NSLayoutConstraint?
    private var sideView: NSView?
    private var sidebarSegment: NSSegmentedControl?
    private var deckOutline: NSOutlineView?
    private var deckScroll: NSScrollView?
    private var deckRoot: DeckNode?
    private var outlineItems: [(title: String, offset: Int)] = []
    private var syncingOutline = false
    private var outlineVisible = SettingsStore.sidebarVisible
    private var focusMode = false
    private var savedSplitPosition: CGFloat = 576
    var presentToolbarItem: NSToolbarItem?
    private var hud: PresentationHUD?
    private var pdfNavigator: PDFNavigatorController?
    private var presentationMode = false
    private var suppressPreviewSync = false
    private var ignoreSlideEventsUntil = Date.distantPast
    /// While the page-edit panel is open the deck must not move at all.
    private var renderCount = 0
    private var savedSplitX: CGFloat = 576
    private var savedOutlineVisible = true
    private var outlineTopRegular: NSLayoutConstraint?
    private var outlineTopCompact: NSLayoutConstraint?
    private var sidebarPlus: NSButton?
    private var sidebarCollapse: NSButton?
    private var sidebarToggleButton: NSButton?
    private var previewPane: NSView?
    private var leftPane: NSView?
    private var headerBar: NSView?
    private var presentZoomStrip: NSView?
    private var presentTopBackground: NSView?
    private var presentTopBar: PresentationTopBar?
    private var previewStage: NSView?
    var presentButton: NSButton?
    var quickButton: NSButton?
    private var pdfThumbButton: NSButton?
    private var pdfOutlinePages: [Int] = []
    private var savedPillMinWidth: NSLayoutConstraint?
    private var zoomControls: NSStackView?
    private var zoomLabel: NSTextField?
    var appearanceButton: NSButton?
    private var quickPopover: NSPopover?
    private var modeControl: NSSegmentedControl?
    var headerThemePopup = NSPopUpButton()
    var headerTransitionPopup = NSPopUpButton()
    private var docTitleLabel: NSTextField?
    private var docPathLabel: NSTextField?
    private var frontBar: NSView?
    private var frontChips: NSTextField?
    private var savedPillLabel: NSTextField?
    private var lastSaveAt: Date?
    private var lastSlideNotes: [Bool] = []
    private var thumbIsLight = true
    private var previewInfo: NSTextField?
    private var lastThemeLabel = ""
    private var lastTransitionLabel = ""
    private var suppressedMode: EditorMode?
    enum EditorMode: Int { case edit = 0, split = 1, preview = 2 }
    private var editorMode: EditorMode = .split
    private var previewTrailing: NSLayoutConstraint?
    private var autoFreezeReleaseTask: Task<Void, Never>?
    private let completionPopup = CompletionPopup()
    private var completionSession: CompletionSessionKind?
    private var slashEntriesCache: [SlashEntry] = []
    private var slashMenuCache: NSMenu?
    private var completionRefreshScheduled = false
    private var splitRootTrailing: NSLayoutConstraint?
    private var splitRootLeading: NSLayoutConstraint?
    private var splitHUDTrailing: NSLayoutConstraint?
    private var splitSideLeading: NSLayoutConstraint?
    private var verticalSideConstraints: [NSLayoutConstraint] = []
    private var verticalEditorLeadingConstraints: [NSLayoutConstraint] = []
    private var savedLeftConstraintsForVertical: [NSLayoutConstraint] = []
    private var verticalSideMovedToRoot = false
    private var presentationVerticalActive = false
    private var hudPaneConstraints: [NSLayoutConstraint] = []
    private var hudWidthConstraint: NSLayoutConstraint?
    private var diagButton: NSButton?
    private var diagnostics: [MarkdownDiagnostic] = []
    private var overflowSlides: Set<Int> = []
    private var overflowCheckTask: Task<Void, Never>?
    private var lanShareServer: LANShareServer?
    private let lanShareState = LANShareState()
    private var formatBar: SelectionFormatBar?
    private var bgPopupTarget: NSObject?
    private var previewToHUDRight: NSLayoutConstraint?
    private var fillConstraints: [NSLayoutConstraint] = []
    private var canvasConstraints: [NSLayoutConstraint] = []
    private var canvasAspectConstraint: NSLayoutConstraint?
    private var currentPreviewAspect: CGFloat = 16.0 / 9.0
    private var quickEscMonitor: Any?
    /// Guards the toolbar popups while we programmatically sync them.
    var isSyncingToolbar = false
    private var autosaveTask: Task<Void, Never>?
    private var suppressEditorSideEffects = false
    private var renderGeneration = 0
    private var outlineRefreshTask: Task<Void, Never>?
    private var completionRefreshTask: Task<Void, Never>?
    private var banner: ConflictBanner?
    private var slideSettingsBar: SlideSettingsBar?
    private var composerPopover: NSPopover?
    private var composerController: SlideComposerViewController?
    private var arrangePopover: NSPopover?
    private var deckSettingsPopover: NSPopover?
    private var deckSettingsCard: DeckSettingsCard?
    private var commandPalette: CommandPaletteController?
    private var slideThumbnails: [Int: NSImage] = [:]
    private var thumbWorkItem: DispatchWorkItem?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1280, height: 800),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = L10n.t("幕演 — 未打开文档", "Muyan — No document")
        window.center()
        window.toolbarStyle = .unified
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
        window.isMovableByWindowBackground = true
        super.init(window: window)
        window.toolbar = makeToolbar()
        window.toolbar?.isVisible = false
        watcher = FileWatcher(onEvent: {
            AppModel.shared.externalFileChanged()
        })
        AppModel.shared.editorWindow = self
        layoutSplit()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// PDF documents use the same window in a read-only, preview-only layout.
    private var isPDFMode: Bool { AppModel.shared.document?.isPDF == true }

    // MARK: - layout

    private func layoutSplit() {
        let scroll = scrollView
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.autoresizingMask = [.width]
        textView.textContainerInset = NSSize(width: 12, height: 14)
        NotificationCenter.default.addObserver(
            forName: .muyanEditorStyleChanged, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                EditorStyle.applySurface(to: self.textView)
                MarkdownHighlighter.apply(to: self.textView)
                self.scrollView.verticalRulerView?.needsDisplay = true
                self.textView.needsDisplay = true
            }
        }
        // Editor is its own surface (paper / dark), driven by EditorStyle —
        // independent of the deck theme (themes only style the preview).
        EditorStyle.applySurface(to: textView)
        textView.allowsUndo = true
        // Markdown syntax must survive typing: macOS text substitutions turn
        // "---" into an em dash and quotes into curly quotes, which breaks
        // slide breaks (---), YAML and code samples.
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isAutomaticLinkDetectionEnabled = false
        textView.delegate = textView
        textView.onChange = { [weak self] in
            self?.onTextChanged()
        }
        textView.onSelectionChange = { [weak self] in
            self?.selectionMoved()
        }
        textView.usesFindBar = true
        textView.registerForDraggedTypes([.fileURL])
        textView.onDropImages = { [weak self] urls in
            self?.importImages(urls)
        }
        textView.onSmartPaste = { [weak self] in self?.handleSmartPaste() ?? false }
        textView.onFormat = { [weak self] kind in self?.applyFormat(kind) }
        textView.onMuyanCommand = { [weak self] cmd in
            if cmd.hasPrefix("bg:") {
                self?.insertOrUpdateMuyanBackground(kind: String(cmd.dropFirst(3)))
            } else if cmd.hasPrefix("slide:"),
                      let eq = cmd.firstIndex(of: "=") {
                let key = String(cmd[cmd.index(cmd.startIndex, offsetBy: "slide:".count)..<eq])
                let value = String(cmd[cmd.index(after: eq)...])
                self?.insertOrUpdateMuyanDirective(key: key, value: value)
            }
        }
        textView.onArrangeSlide = { [weak self] offset in
            self?.arrangeSlideFromContext(at: offset)
        }
        textView.onSlashCommand = { [weak self] in self?.startSlashCompletion() }
        textView.onKeyDown = { [weak self] event in self?.handleCompletionKey(event) ?? false }
        preview.onClickAdvance = { [weak self] in
            self?.advancePresentation()
        }
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(editorDidScroll),
                                               name: NSView.boundsDidChangeNotification,
                                               object: scroll.contentView)

        scroll.documentView = textView
        scroll.hasVerticalScroller = true
        scroll.borderType = .noBorder
        scroll.drawsBackground = false
        let ruler = LineNumberRulerView(textView: textView, scrollView: scroll)
        scroll.verticalRulerView = ruler
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = true

        // Outline sidebar (page list, click to jump)
        let outline = NSTableView()
        let col = NSTableColumn(identifier: .init("page"))
        col.width = 168
        outline.addTableColumn(col)
        outline.headerView = nil
        outline.rowHeight = 56
        outline.backgroundColor = .clear
        outline.dataSource = self
        outline.delegate = self
        let outlineScrollView = NSScrollView()
        outlineScrollView.documentView = outline
        outlineScrollView.hasVerticalScroller = true
        outlineScrollView.borderType = .noBorder
        outlineScrollView.drawsBackground = false
        outlineScrollView.translatesAutoresizingMaskIntoConstraints = false
        outline.registerForDraggedTypes([.init("muyan.slide.row")])
        outline.setDraggingSourceOperationMask(.move, forLocal: true)
        outlineTable = outline
        outlineScroll = outlineScrollView
        let outlineMenu = NSMenu()
        let slideSettingsItem = NSMenuItem(title: L10n.t("本页设置…", "Slide Settings…"),
                                           action: #selector(outlineContextSlideSettings(_:)), keyEquivalent: "")
        slideSettingsItem.target = self
        outlineMenu.addItem(slideSettingsItem)
        outlineMenu.addItem(.separator())
        let pageActions: [(String, String)] = [
            ("duplicate", L10n.t("复制本页", "Duplicate slide")),
            ("delete", L10n.t("删除本页…", "Delete slide…")),
            ("up", L10n.t("上移本页", "Move slide up")),
            ("down", L10n.t("下移本页", "Move slide down")),
            ("cover", L10n.t("设为封面", "Set as cover")),
            ("section", L10n.t("设为章节", "Set as section")),
            ("end", L10n.t("设为结束页", "Set as end slide")),
        ]
        for (id, title) in pageActions {
            let it = NSMenuItem(title: title, action: #selector(outlineContextPageAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = id
            outlineMenu.addItem(it)
        }
        outline.menu = outlineMenu

        // Sidebar: segmented switch between the slide list and a deck tree.
        let side = NSView()
        let seg = NSSegmentedControl(labels: [L10n.t("幻灯片", "Slides"), L10n.t("演示库", "Library")],
                                     trackingMode: .selectOne, target: self, action: #selector(sidebarSegmentChanged(_:)))
        seg.selectedSegment = 0
        seg.segmentStyle = .texturedRounded
        seg.controlSize = .regular
        seg.font = .systemFont(ofSize: 12, weight: .medium)
        for i in 0..<2 { seg.setWidth(66, forSegment: i) }
        seg.translatesAutoresizingMaskIntoConstraints = false
        side.addSubview(seg)
        let plus = NSButton(title: "＋", target: self, action: #selector(sidebarNewDeck))
        sidebarPlus = plus
        plus.bezelStyle = .inline
        plus.font = .systemFont(ofSize: 16, weight: .medium)
        plus.contentTintColor = .secondaryLabelColor
        plus.translatesAutoresizingMaskIntoConstraints = false
        let collapse = NSButton(title: "‹", target: self, action: #selector(toggleOutline))
        sidebarCollapse = collapse
        collapse.bezelStyle = .inline
        collapse.font = .systemFont(ofSize: 17, weight: .medium)
        collapse.contentTintColor = .secondaryLabelColor
        collapse.translatesAutoresizingMaskIntoConstraints = false
        side.addSubview(plus)
        side.addSubview(collapse)

        let deck = NSOutlineView()
        let deckColumn = NSTableColumn(identifier: .init("deck"))
        deck.addTableColumn(deckColumn)
        deck.outlineTableColumn = deckColumn
        deck.headerView = nil
        deck.rowHeight = 22
        deck.backgroundColor = .clear
        deck.dataSource = self
        deck.delegate = self
        let deckContext = NSMenu()
        deckContext.addItem(withTitle: L10n.t("选择演示库文件夹…", "Choose Library Folder…"),
                            action: #selector(chooseLibraryRootMenu), keyEquivalent: "")
        deckContext.addItem(withTitle: L10n.t("刷新", "Refresh"),
                            action: #selector(refreshDeckTree), keyEquivalent: "")
        deckContext.items.forEach { $0.target = self }
        deck.menu = deckContext
        let deckScrollView = NSScrollView()
        deckScrollView.documentView = deck
        deckScrollView.hasVerticalScroller = true
        deckScrollView.borderType = .noBorder
        deckScrollView.drawsBackground = false
        deckScrollView.isHidden = true
        deckScrollView.translatesAutoresizingMaskIntoConstraints = false
        side.addSubview(deckScrollView)
        side.addSubview(outlineScrollView)
        deckOutline = deck
        deckScroll = deckScrollView
        sidebarSegment = seg
        sideView = side

        let left = NSView()
        leftPane = left
        left.addSubview(side)
        left.addSubview(scroll)

        // Breadcrumb row: file identity + save state (mockup parity).
        let front = ZoomHeaderView()
        front.wantsLayer = true
        front.translatesAutoresizingMaskIntoConstraints = false
        let chips = NSTextField(labelWithString: "📄")
        chips.font = .systemFont(ofSize: 11)
        chips.textColor = .secondaryLabelColor
        chips.lineBreakMode = .byTruncatingMiddle
        chips.translatesAutoresizingMaskIntoConstraints = false
        let savedPill = NSTextField(labelWithString: "")
        savedPill.font = .systemFont(ofSize: 10)
        savedPill.textColor = .secondaryLabelColor
        savedPill.alignment = .center
        savedPill.wantsLayer = true
        savedPill.layer?.cornerRadius = 9
        savedPill.translatesAutoresizingMaskIntoConstraints = false
        let sidebarDivider = NSBox()
        sidebarDivider.boxType = .separator
        sidebarDivider.translatesAutoresizingMaskIntoConstraints = false
        front.addSubview(sidebarDivider)
        front.addSubview(chips)
        front.addSubview(savedPill)
        savedPillLabel = savedPill
        // The editor breadcrumb row was redundant with the window header
        // (filename + path) and the bottom status bar (save state). The
        // floating dock now occupies this row, so the legacy bar is kept
        // detached for PDF/state bookkeeping but never added to the layout.
        frontBar = front
        frontChips = chips
        statusLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        left.addSubview(statusLabel)
        let diag = NSButton(title: "⚠", target: self, action: #selector(showDiagnosticsMenu(_:)))
        diag.isBordered = false
        diag.font = .systemFont(ofSize: 11, weight: .medium)
        diag.contentTintColor = .systemOrange
        diag.toolTip = L10n.t("查看 Markdown 问题", "Show Markdown issues")
        diag.translatesAutoresizingMaskIntoConstraints = false
        diag.isHidden = true
        left.addSubview(diag)
        diagButton = diag
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let ow = side.widthAnchor.constraint(equalToConstant: 236)
        outlineWidth = ow
        let topRegular = outlineScrollView.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 6)
        outlineTopRegular = topRegular
        outlineTopCompact = outlineScrollView.topAnchor.constraint(equalTo: side.topAnchor, constant: 4)
        side.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            side.topAnchor.constraint(equalTo: left.topAnchor),
            side.bottomAnchor.constraint(equalTo: left.bottomAnchor),
            side.leadingAnchor.constraint(equalTo: left.leadingAnchor),
            ow,
            seg.topAnchor.constraint(equalTo: side.topAnchor, constant: 6),
            seg.heightAnchor.constraint(equalToConstant: 28),
            seg.leadingAnchor.constraint(equalTo: side.leadingAnchor, constant: 8),
            seg.trailingAnchor.constraint(equalTo: collapse.leadingAnchor, constant: -6),
            plus.centerYAnchor.constraint(equalTo: seg.centerYAnchor),
            plus.trailingAnchor.constraint(equalTo: collapse.leadingAnchor, constant: -2),
            plus.widthAnchor.constraint(equalToConstant: 22),
            collapse.centerYAnchor.constraint(equalTo: seg.centerYAnchor),
            collapse.trailingAnchor.constraint(equalTo: side.trailingAnchor, constant: -8),
            collapse.widthAnchor.constraint(equalToConstant: 18),
            topRegular,
            outlineScrollView.bottomAnchor.constraint(equalTo: side.bottomAnchor),
            outlineScrollView.leadingAnchor.constraint(equalTo: side.leadingAnchor),
            outlineScrollView.trailingAnchor.constraint(equalTo: side.trailingAnchor),
            deckScrollView.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 6),
            deckScrollView.bottomAnchor.constraint(equalTo: side.bottomAnchor),
            deckScrollView.leadingAnchor.constraint(equalTo: side.leadingAnchor),
            deckScrollView.trailingAnchor.constraint(equalTo: side.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: left.topAnchor, constant: 38),
            scroll.bottomAnchor.constraint(equalTo: statusLabel.topAnchor, constant: -4),
            scroll.leadingAnchor.constraint(equalTo: side.trailingAnchor),
            scroll.trailingAnchor.constraint(equalTo: left.trailingAnchor),
            statusLabel.leadingAnchor.constraint(equalTo: scroll.leadingAnchor, constant: 12),
            statusLabel.bottomAnchor.constraint(equalTo: left.bottomAnchor, constant: -6),
            statusLabel.trailingAnchor.constraint(lessThanOrEqualTo: diag.leadingAnchor, constant: -8),
            diag.trailingAnchor.constraint(equalTo: left.trailingAnchor, constant: -12),
            diag.centerYAnchor.constraint(equalTo: statusLabel.centerYAnchor),
            diag.heightAnchor.constraint(equalToConstant: 18),
        ])

        let right = NSView()
        previewPane = right
        // Dark stage so the deck reads as a projected canvas, not more editor.
        let info = NSTextField(labelWithString: L10n.t("16:9 · 第 1 页 · 实时", "16:9 · Slide 1 · Live"))
        info.font = .systemFont(ofSize: 10.5)
        info.textColor = .secondaryLabelColor
        info.translatesAutoresizingMaskIntoConstraints = false
        right.addSubview(info)
        previewInfo = info

        let zOut = NSButton(title: "−", target: self, action: #selector(zoomOutAction))
        zOut.bezelStyle = .circular
        zOut.font = .systemFont(ofSize: 14, weight: .semibold)
        zOut.toolTip = L10n.t("缩小 PDF（⌘-）", "Zoom out PDF (⌘-)")
        let zLabel = NSTextField(labelWithString: "100%")
        zLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        zLabel.alignment = .center
        zLabel.widthAnchor.constraint(equalToConstant: 46).isActive = true
        zoomLabel = zLabel
        let zIn = NSButton(title: "+", target: self, action: #selector(zoomInAction))
        zIn.bezelStyle = .circular
        zIn.font = .systemFont(ofSize: 14, weight: .semibold)
        zIn.toolTip = L10n.t("放大 PDF（⌘+）", "Zoom in PDF (⌘+)")
        let zReset = NSButton(title: "1:1", target: self, action: #selector(zoomResetAction))
        zReset.bezelStyle = .rounded
        zReset.controlSize = .small
        zReset.font = .systemFont(ofSize: 11)
        zReset.toolTip = L10n.t("重置缩放（⌥⌘0）", "Reset zoom (⌥⌘0)")
        let zStack = NSStackView(views: [zOut, zLabel, zIn, zReset])
        zStack.orientation = .horizontal
        zStack.spacing = 4
        zStack.translatesAutoresizingMaskIntoConstraints = false
        zStack.isHidden = true
        right.addSubview(zStack)
        zoomControls = zStack
        NSLayoutConstraint.activate([
            zStack.topAnchor.constraint(equalTo: right.topAnchor, constant: 2),
            zStack.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 12),
        ])

        let stage = NSView()
        stage.wantsLayer = true
        stage.translatesAutoresizingMaskIntoConstraints = false
        previewStage = stage
        right.addSubview(stage)
        NSLayoutConstraint.activate([
            info.topAnchor.constraint(equalTo: right.topAnchor, constant: 6),
            info.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -14),
            stage.topAnchor.constraint(equalTo: info.bottomAnchor, constant: 6),
            stage.bottomAnchor.constraint(equalTo: right.bottomAnchor, constant: -10),
            stage.leadingAnchor.constraint(equalTo: right.leadingAnchor, constant: 10),
            stage.trailingAnchor.constraint(equalTo: right.trailingAnchor, constant: -10),
        ])
        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.wantsLayer = true
        preview.layer?.cornerRadius = 6
        preview.layer?.masksToBounds = true
        stage.addSubview(preview)
        let trailing = preview.trailingAnchor.constraint(equalTo: stage.trailingAnchor)
        previewTrailing = trailing
        fillConstraints = [
            preview.topAnchor.constraint(equalTo: stage.topAnchor),
            preview.bottomAnchor.constraint(equalTo: stage.bottomAnchor),
            preview.leadingAnchor.constraint(equalTo: stage.leadingAnchor),
            trailing,
        ]
        // Floating 16:9 canvas: centred on the dark stage with breathing room.
        let widthTarget = preview.widthAnchor.constraint(equalTo: stage.widthAnchor, constant: -56)
        widthTarget.priority = .init(rawValue: 250)
        let heightTarget = preview.heightAnchor.constraint(equalTo: stage.heightAnchor, constant: -56)
        heightTarget.priority = .init(rawValue: 250)
        let aspect = preview.widthAnchor.constraint(equalTo: preview.heightAnchor, multiplier: 16.0 / 9.0)
        canvasAspectConstraint = aspect
        canvasConstraints = [
            preview.centerXAnchor.constraint(equalTo: stage.centerXAnchor),
            preview.centerYAnchor.constraint(equalTo: stage.centerYAnchor),
            aspect,
            preview.widthAnchor.constraint(lessThanOrEqualTo: stage.widthAnchor, constant: -40),
            preview.heightAnchor.constraint(lessThanOrEqualTo: stage.heightAnchor, constant: -40),
            widthTarget, heightTarget,
        ]
        NSLayoutConstraint.activate(canvasConstraints)
        preview.probeTag = "editor"
        preview.configure()
        preview.setEditingPreview(true)
        preview.onSourceClick = { [weak self] line, _, slide in
            self?.jumpToSourceLine(line, slide: slide)
        }
        preview.onSlideChanged = { [weak self] h, _ in
            self?.lanShareState.update(h)
            self?.previewSlideChanged(h)
        }
        preview.onPDFLink = { kind, target in
            AppModel.shared.handlePDFLink(kind: kind, target: target)
        }
        preview.onPDFZoom = { scale, panX, panY in
            AppModel.shared.previewPDFZoomChanged(scale: scale, panX: panX, panY: panY)
        }
        preview.onFragmentChanged = { [weak self] h, f in
            guard let self, self.presentationMode else { return }
            AppModel.shared.presenterFragmentMoved(slide: h, fragment: f)
            self.refreshHUDRouteState()
        }
        preview.onLaserMoved = { x, y, on in
            AppModel.shared.presenterLaserMoved(x: x, y: y, on: on)
        }
        preview.onInkSegment = { x0, y0, x1, y1, color, width, brush in
            AppModel.shared.presenterInkSegment(x0: x0, y0: y0, x1: x1, y1: y1, color: color, width: width, brush: brush)
        }
        preview.onInkClear = {
            AppModel.shared.presenterClearInk()
        }
        preview.onInkRedraw = { slide, json, white in
            AppModel.shared.presenterInkRedraw(slide: slide, json: json, white: white)
        }
        preview.onInkChanged = {
            AppModel.shared.persistAnnotations()
        }
        AppModel.shared.onPresentationChange = { [weak self] presenting in
            self?.updatePresentItem(presenting: presenting)
        }

        splitView = NSSplitView()
        splitView.delegate = self
        splitView.isVertical = true
        splitView.dividerStyle = .thin
        splitView.addSubview(left)
        splitView.addSubview(right)

        let root = NSView(frame: window?.contentRect(forFrameRect: window?.frame ?? .zero) ?? .zero)
        root.autoresizingMask = [.width, .height]
        window?.contentView = root
        let rootTrail = splitView.trailingAnchor.constraint(equalTo: root.trailingAnchor)
        splitRootTrailing = rootTrail
        let rootLead = splitView.leadingAnchor.constraint(equalTo: root.leadingAnchor)
        splitRootLeading = rootLead
        let header = makeHeaderBar()
        header.translatesAutoresizingMaskIntoConstraints = false
        headerBar = header
        splitView.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(header)
        root.addSubview(splitView)
        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: root.topAnchor),
            header.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            header.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            header.heightAnchor.constraint(equalToConstant: 60),
            splitView.topAnchor.constraint(equalTo: header.bottomAnchor),
            rootLead,
            rootTrail,
            splitView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
        ])
        // Floating editor-scope dock: only spans the Markdown editor column.
        // Its frame is managed manually in layoutEditorDock() rather than with
        // Auto Layout constraints tied to scrollView — constraints referencing
        // the split view's text pane can fight NSSplitView resizing and even
        // shrink the window / stop the editor from expanding when the sidebar
        // is collapsed or preview is hidden.
        let pageBar = SlideSettingsBar()
        pageBar.translatesAutoresizingMaskIntoConstraints = true
        pageBar.autoresizingMask = []
        slideSettingsBar = pageBar
        pageBar.onLayout = { [weak self] v in self?.applyLayoutChoice(v) }
        pageBar.onBackground = { [weak self] v in self?.setCurrentSlideBackgroundChoice(v) }
        pageBar.onTransition = { [weak self] v in self?.setCurrentSlideScalar(key: "transition", value: v) }
        pageBar.onVisibility = { [weak self] v in self?.setCurrentSlideScalar(key: "visibility", value: v) }
        pageBar.onNewPage = { [weak self] id in self?.performNewPage(recipeID: id) }
        pageBar.onComposer = { [weak self] anchor in self?.presentComposerPanel(anchor: anchor) }
        pageBar.onDeckSettings = { [weak self] anchor in self?.toggleDeckSettingsCard(anchor: anchor) }
        pageBar.onPageAction = { [weak self] id in self?.performPageAction(id) }
        pageBar.onInsertAction = { [weak self] id in self?.performInsertAction(id) }
        pageBar.onCommandPalette = { [weak self] in self?.showCommandPalette() }
        left.addSubview(pageBar, positioned: .above, relativeTo: scroll)
        scroll.postsFrameChangedNotifications = true
        NotificationCenter.default.addObserver(self, selector: #selector(editorScrollFrameChanged),
                                               name: NSView.frameDidChangeNotification, object: scroll)
        DispatchQueue.main.async { [weak self] in self?.layoutEditorDock() }
        // Autolayout content views let AppKit pick a fitting height; pin a real
        // editing size (and a sane minimum) once the hierarchy exists.
        window?.contentMinSize = NSSize(width: 960, height: 620)
        window?.setContentSize(NSSize(width: 1280, height: 780))
        let savedRaw = UserDefaults.standard.object(forKey: "muyan.editorMode") as? Int
        let saved = savedRaw.flatMap(EditorMode.init(rawValue:)) ?? .split
        setEditorMode(saved, persist: false)
        window?.delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(libraryChanged),
                                               name: Notification.Name("MuyanLibraryChanged"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(appearanceChanged),
                                               name: Notification.Name("MuyanAppearanceChanged"), object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(refreshLocalizedChrome),
                                               name: L10n.changedNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(presentationSplitPreferenceChanged),
                                                   name: .muyanPresentationSplitChanged, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(pdfOCRUpdated),
                                               name: PDFOCRService.updatedNotification, object: nil)
        refreshAppearanceIcon()
        applyTypewriterSetting()
    }


    // MARK: - view modes & header

    private func makeHeaderBar() -> NSView {
        let bar = ZoomHeaderView()
        bar.wantsLayer = true

        let sideToggle = NSButton(title: "", target: self, action: #selector(toggleOutlineFromHeader))
        sideToggle.image = NSImage(systemSymbolName: "sidebar.left", accessibilityDescription: L10n.t("侧边栏", "Sidebar"))
            ?? NSImage(systemSymbolName: "rectangle.split.3x1", accessibilityDescription: L10n.t("侧边栏", "Sidebar"))
        sideToggle.imagePosition = .imageOnly
        sideToggle.imageScaling = .scaleProportionallyDown
        sideToggle.bezelStyle = .rounded
        sideToggle.controlSize = .large
        sideToggle.toolTip = L10n.t("显示 / 隐藏侧边栏", "Show / hide sidebar")
        sideToggle.translatesAutoresizingMaskIntoConstraints = false
        sidebarToggleButton = sideToggle
        bar.addSubview(sideToggle)

        let newBtn = NSButton(title: L10n.t("新建", "New"), target: self, action: #selector(toolbarNewDeck))
        newBtn.image = NSImage(systemSymbolName: "doc.badge.plus", accessibilityDescription: L10n.t("新建", "New"))
        newBtn.imagePosition = .imageLeading
        newBtn.imageScaling = .scaleProportionallyDown
        newBtn.bezelStyle = .rounded
        newBtn.controlSize = .large
        newBtn.font = .systemFont(ofSize: 13, weight: .medium)
        newBtn.toolTip = L10n.t("新建幻灯片（⌘N）", "New presentation (⌘N)")
        newBtn.translatesAutoresizingMaskIntoConstraints = false
        let openBtn = NSButton(title: L10n.t("打开", "Open"), target: self, action: #selector(toolbarOpen))
        openBtn.image = NSImage(systemSymbolName: "folder", accessibilityDescription: L10n.t("打开", "Open"))
        openBtn.imagePosition = .imageLeading
        openBtn.imageScaling = .scaleProportionallyDown
        openBtn.bezelStyle = .rounded
        openBtn.controlSize = .large
        openBtn.font = .systemFont(ofSize: 13, weight: .medium)
        openBtn.toolTip = L10n.t("打开目录、.md 或 .pdf（⌘O）", "Open folder, .md or .pdf (⌘O)")
        openBtn.translatesAutoresizingMaskIntoConstraints = false
        let title = NSTextField(labelWithString: "")
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .labelColor
        title.translatesAutoresizingMaskIntoConstraints = false
        docTitleLabel = title

        let path = NSTextField(labelWithString: "")
        path.font = .systemFont(ofSize: 11)
        path.textColor = .secondaryLabelColor
        path.lineBreakMode = .byTruncatingMiddle
        path.translatesAutoresizingMaskIntoConstraints = false
        docPathLabel = path

        let mode = NSSegmentedControl(labels: [L10n.t("编辑", "Edit"),
                                               L10n.t("分屏", "Split"),
                                               L10n.t("预览", "Preview")],
                                      trackingMode: .selectOne,
                                      target: self, action: #selector(modeChanged(_:)))
        mode.segmentStyle = .texturedRounded
        mode.controlSize = .large
        mode.font = .systemFont(ofSize: 13, weight: .medium)
        for i in 0..<3 { mode.setWidth(58, forSegment: i) }
        mode.selectedSegment = editorMode.rawValue
        mode.translatesAutoresizingMaskIntoConstraints = false
        modeControl = mode

        for t in DeckTemplates.themes() { headerThemePopup.addItem(withTitle: DeckTemplates.label(for: t)) }
        headerThemePopup.target = self
        headerThemePopup.action = #selector(headerThemeChanged)
        headerThemePopup.translatesAutoresizingMaskIntoConstraints = false
        for t in DeckTemplates.transitions { headerTransitionPopup.addItem(withTitle: t.title) }
        headerTransitionPopup.target = self
        headerTransitionPopup.action = #selector(headerTransitionChanged)
        headerTransitionPopup.translatesAutoresizingMaskIntoConstraints = false

        let appearanceBtn = NSButton(title: "☾", target: self, action: #selector(toggleAppearanceMode))
        appearanceBtn.bezelStyle = .circular
        appearanceBtn.font = .systemFont(ofSize: 17)
        appearanceBtn.contentTintColor = .secondaryLabelColor
        appearanceBtn.toolTip = L10n.t("切换白天 / 黑夜模式", "Toggle light / dark mode")
        appearanceBtn.translatesAutoresizingMaskIntoConstraints = false
        appearanceButton = appearanceBtn

        let quick = NSButton(title: "✦", target: self, action: #selector(toggleQuickSettings(_:)))
        quick.bezelStyle = .circular
        quick.font = .systemFont(ofSize: 17)
        quick.contentTintColor = .secondaryLabelColor
        quick.toolTip = L10n.t("主题与换页动画", "Theme & transition")
        quick.translatesAutoresizingMaskIntoConstraints = false
        quickButton = quick

        let present = NSButton(title: L10n.t("▶ 开始演讲", "▶ Present"), target: self, action: #selector(toolbarPresent))
        present.bezelStyle = .rounded
        present.bezelColor = .controlAccentColor
        present.contentTintColor = .white
        present.controlSize = .large
        present.font = .systemFont(ofSize: 14, weight: .semibold)
        present.keyEquivalent = "\r"
        present.keyEquivalentModifierMask = [.command]
        present.translatesAutoresizingMaskIntoConstraints = false
        presentButton = present

        let pdfThumb = NSButton(title: L10n.t("缩略图", "Thumbnails"), target: self, action: #selector(headerPDFThumbnails))
        pdfThumb.image = NSImage(systemSymbolName: "rectangle.grid.2x2", accessibilityDescription: L10n.t("缩略图", "Thumbnails"))
        pdfThumb.imagePosition = .imageLeading
        pdfThumb.imageScaling = .scaleProportionallyDown
        pdfThumb.bezelStyle = .rounded
        pdfThumb.controlSize = .large
        pdfThumb.font = .systemFont(ofSize: 13, weight: .medium)
        pdfThumb.toolTip = L10n.t("PDF 页面缩略图", "PDF page thumbnails")
        pdfThumb.translatesAutoresizingMaskIntoConstraints = false
        pdfThumb.isHidden = true
        pdfThumbButton = pdfThumb
        bar.addSubview(newBtn)
        bar.addSubview(openBtn)
        bar.addSubview(pdfThumb)
        bar.addSubview(title)
        bar.addSubview(path)
        bar.addSubview(mode)
        bar.addSubview(appearanceBtn)
        bar.addSubview(quick)
        bar.addSubview(present)

        let line = NSBox()
        line.boxType = .separator
        line.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(line)

        NSLayoutConstraint.activate([
            sideToggle.leadingAnchor.constraint(equalTo: bar.leadingAnchor, constant: 82),
            sideToggle.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            sideToggle.widthAnchor.constraint(equalToConstant: 32),
            sideToggle.heightAnchor.constraint(equalToConstant: 32),
            newBtn.leadingAnchor.constraint(equalTo: sideToggle.trailingAnchor, constant: 8),
            newBtn.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            newBtn.heightAnchor.constraint(equalToConstant: 32),
            newBtn.widthAnchor.constraint(greaterThanOrEqualToConstant: 82),
            openBtn.leadingAnchor.constraint(equalTo: newBtn.trailingAnchor, constant: 6),
            openBtn.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            openBtn.heightAnchor.constraint(equalToConstant: 32),
            openBtn.widthAnchor.constraint(greaterThanOrEqualToConstant: 82),
            title.leadingAnchor.constraint(equalTo: openBtn.trailingAnchor, constant: 12),
            title.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            path.leadingAnchor.constraint(equalTo: title.trailingAnchor, constant: 8),
            path.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            path.trailingAnchor.constraint(lessThanOrEqualTo: mode.leadingAnchor, constant: -12),
            mode.centerXAnchor.constraint(equalTo: bar.centerXAnchor),
            mode.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            mode.heightAnchor.constraint(equalToConstant: 32),
            pdfThumb.trailingAnchor.constraint(equalTo: present.leadingAnchor, constant: -12),
            pdfThumb.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            pdfThumb.heightAnchor.constraint(equalToConstant: 32),
            quick.trailingAnchor.constraint(equalTo: present.leadingAnchor, constant: -12),
            quick.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            quick.widthAnchor.constraint(equalToConstant: 32),
            quick.heightAnchor.constraint(equalToConstant: 32),
            appearanceBtn.trailingAnchor.constraint(equalTo: quick.leadingAnchor, constant: -6),
            appearanceBtn.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            appearanceBtn.widthAnchor.constraint(equalToConstant: 32),
            appearanceBtn.heightAnchor.constraint(equalToConstant: 32),
            present.heightAnchor.constraint(equalToConstant: 32),
            present.widthAnchor.constraint(greaterThanOrEqualToConstant: 120),
            present.trailingAnchor.constraint(equalTo: bar.trailingAnchor, constant: -10),
            present.centerYAnchor.constraint(equalTo: bar.centerYAnchor),
            line.leadingAnchor.constraint(equalTo: bar.leadingAnchor),
            line.trailingAnchor.constraint(equalTo: bar.trailingAnchor),
            line.bottomAnchor.constraint(equalTo: bar.bottomAnchor),
        ])
        return bar
    }

    @objc private func sidebarNewDeck() { AppModel.shared.presentNewDeck() }
    @objc private func toggleOutlineFromHeader() { toggleOutline() }

    var isOutlineVisible: Bool { outlineVisible }

    private func updateSidebarHeaderButton() {
        guard let btn = sidebarToggleButton else { return }
        btn.contentTintColor = outlineVisible ? .labelColor : .secondaryLabelColor
        btn.toolTip = outlineVisible
            ? L10n.t("隐藏侧边栏", "Hide sidebar")
            : L10n.t("显示侧边栏", "Show sidebar")
        btn.setAccessibilityLabel(L10n.t("显示 / 隐藏侧边栏", "Show / hide sidebar"))
    }
    @objc private func headerPDFThumbnails() { AppModel.shared.togglePDFThumbnails() }

    @objc private func toggleAppearanceMode() { AppModel.shared.toggleAppearance() }

    @objc private func appearanceChanged() { refreshAppearanceIcon() }

    /// During presentation the header bar is hidden, leaving a blank 60pt
    /// strip at the top. This transparent strip makes that area (and the
    /// breadcrumb row) double-click/zoom and drag like the regular header.
    private func installPresentZoomStripIfNeeded() {
        guard presentZoomStrip == nil, let host = window?.contentView else { return }
        let strip = ZoomHeaderView()
        strip.translatesAutoresizingMaskIntoConstraints = false
        // Uniform titlebar-height backdrop behind traffic lights + presenter bar.
        let bg = NSView()
        bg.translatesAutoresizingMaskIntoConstraints = false
        bg.wantsLayer = true
        bg.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        host.addSubview(bg, positioned: .above, relativeTo: nil)
        NSLayoutConstraint.activate([
            bg.topAnchor.constraint(equalTo: host.topAnchor),
            bg.leadingAnchor.constraint(equalTo: host.leadingAnchor),
            bg.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            bg.heightAnchor.constraint(equalToConstant: 64),
        ])
        presentTopBackground = bg
        host.addSubview(strip, positioned: .above, relativeTo: bg)
        NSLayoutConstraint.activate([
            strip.topAnchor.constraint(equalTo: host.topAnchor),
            strip.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 86),
            strip.trailingAnchor.constraint(equalTo: host.trailingAnchor),
            strip.heightAnchor.constraint(equalToConstant: 64),
        ])
        presentZoomStrip = strip
        let tb = PresentationTopBar()
        strip.addSubview(tb)
        NSLayoutConstraint.activate([
            tb.leadingAnchor.constraint(equalTo: strip.leadingAnchor),
            tb.trailingAnchor.constraint(equalTo: strip.trailingAnchor),
            tb.centerYAnchor.constraint(equalTo: strip.centerYAnchor),
            tb.heightAnchor.constraint(equalToConstant: 64),
        ])
        presentTopBar = tb
        tb.pageJumpProvider = { AppModel.shared.pdfJumpMenuItems() }
        tb.onJumpToPage = { [weak self] index in self?.jumpPresentationToPage(index) }
        tb.onOpenThumbnails = { [weak self] in self?.showPDFThumbnails() }
        tb.onOpenPDFSearch = { [weak self] in self?.showPDFSearch() }
        tb.onToggleOverview = { [weak self] in self?.toggleOverviewPresentation() }
        tb.onToggleSidebar = { [weak self] in self?.togglePresentationSidebar() }
        tb.onToggleFreeze = { AppModel.shared.toggleFreezeAudience() }
        tb.onBlackout = { AppModel.shared.toggleBlackout() }
        tb.onWhiteout = { AppModel.shared.toggleWhiteout() }
        tb.onStartBreak = { minutes in AppModel.shared.startBreak(minutes: minutes) }
        tb.onEndBreak = { AppModel.shared.endBreak() }
        tb.onToggleAudience = { [weak self] in
            AppModel.shared.toggleAudienceWindow()
            self?.syncTopBarStates()
            DispatchQueue.main.async { self?.syncTopBarStates() }
        }
        tb.spaceLister = { DesktopSpaces.list() }
        tb.displayLister = {
            DesktopSpaces.displays(audienceScreen: AppModel.shared.audienceWindow?.window?.screen,
                                   editorScreen: self.window?.screen)
        }
        tb.onMoveAudienceToSpace = { id in AppModel.shared.moveAudience(toSpaceID: id) }
        tb.onMoveAudienceToDisplay = { id in AppModel.shared.moveAudience(toDisplayID: id) }
    }

    /// Keep the presenter layout usable in narrow windows: shrink the HUD
    /// column and drop the outline when there isn't room for both.
    @objc private func presentationSplitPreferenceChanged() { applyPresentationSplitLayout() }

    func splitViewDidResizeSubviews(_ notification: Notification) {
        layoutEditorDock()
        guard presentationMode, presentationVerticalActive, let sv = splitView,
              sv.bounds.height > 0, let first = sv.subviews.first else { return }
        let ratio = first.frame.height / sv.bounds.height
        if ratio > 0.25 && ratio < 0.8 {
            UserDefaults.standard.set(Double(ratio), forKey: "muyan.presentVerticalRatio")
        }
    }

    /// Apply the user's presenter split preference (side / top-bottom) live.
    func applyPresentationSplitLayout() {
        guard presentationMode else { return }
        let vertical = SettingsStore.presentationSplitVertical && !isPDFMode
        if vertical && !presentationVerticalActive {
            enterVerticalPresentationLayout()
        } else if !vertical && presentationVerticalActive {
            exitVerticalPresentationLayout()
        }
    }

    private func enterVerticalPresentationLayout() {
        guard !presentationVerticalActive, let sv = splitView, let left = leftPane, let right = previewPane,
              let root = window?.contentView else { return }
        presentationVerticalActive = true
        // Keep the HUD full height on the right, outside the vertical split,
        // and reserve its width so preview/editor share the centre column.
        if let panel = hud {
            splitRootTrailing?.isActive = false
            if splitHUDTrailing == nil {
                splitHUDTrailing = sv.trailingAnchor.constraint(equalTo: panel.leadingAnchor, constant: -12)
            }
            splitHUDTrailing?.isActive = true
            previewToHUDRight?.isActive = false
        }
        // Keep the slide outline as a dedicated left column spanning the
        // full height, outside the vertical preview/editor stack.
        if let side = sideView, side.superview === left {
            savedLeftConstraintsForVertical = left.constraints
            side.removeFromSuperview()
            root.addSubview(side)
            side.translatesAutoresizingMaskIntoConstraints = false
            verticalSideConstraints = [
                side.leadingAnchor.constraint(equalTo: root.leadingAnchor),
                side.topAnchor.constraint(equalTo: sv.topAnchor),
                side.bottomAnchor.constraint(equalTo: root.bottomAnchor),
                side.widthAnchor.constraint(equalToConstant: 168),
            ]
            NSLayoutConstraint.activate(verticalSideConstraints)
            side.isHidden = false
            splitRootLeading?.isActive = false
            splitSideLeading = sv.leadingAnchor.constraint(equalTo: side.trailingAnchor)
            splitSideLeading?.isActive = true
            var temp: [NSLayoutConstraint] = []
            if let front = frontBar {
                temp.append(front.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 8))
            }
            temp.append(scrollView.leadingAnchor.constraint(equalTo: left.leadingAnchor, constant: 8))
            NSLayoutConstraint.activate(temp)
            verticalEditorLeadingConstraints = temp
            verticalSideMovedToRoot = true
        }
        // The vertical preview pane uses the centered 16:9 canvas layout.
        useCanvasLayout(true)
        // Stack: preview on top, editor below.
        if sv.isVertical {
            sv.isVertical = false
        }
        if sv.subviews.first === left {
            left.removeFromSuperview()
            sv.addSubview(left)
        }
        window?.contentView?.layoutSubtreeIfNeeded()
        sv.adjustSubviews()
        let ratio = UserDefaults.standard.double(forKey: "muyan.presentVerticalRatio")
        let r = (ratio > 0.25 && ratio < 0.8) ? CGFloat(ratio) : 0.58
        sv.setPosition(max(180, sv.bounds.height * r), ofDividerAt: 0)
    }

    private func exitVerticalPresentationLayout(restoringSidebar: Bool = true) {
        guard presentationVerticalActive, let sv = splitView, let right = previewPane else { return }
        presentationVerticalActive = false
        splitHUDTrailing?.isActive = false
        splitRootTrailing?.isActive = true
        if sv.isVertical == false {
            // Back to editor | preview side by side.
            if sv.subviews.first === right, let left = leftPane {
                right.removeFromSuperview()
                sv.addSubview(right)
                _ = left
            }
            sv.isVertical = true
        }
        // Put the outline back inside the left pane before restoring the
        // editor/preview side-by-side layout.
        if verticalSideMovedToRoot, let left = leftPane, let side = sideView, let root = window?.contentView {
            NSLayoutConstraint.deactivate(verticalEditorLeadingConstraints)
            verticalEditorLeadingConstraints = []
            NSLayoutConstraint.deactivate(verticalSideConstraints)
            verticalSideConstraints = []
            splitSideLeading?.isActive = false
            splitSideLeading = nil
            splitRootLeading?.isActive = true
            side.removeFromSuperview()
            left.addSubview(side, positioned: .below, relativeTo: scrollView)
            NSLayoutConstraint.activate(savedLeftConstraintsForVertical)
            savedLeftConstraintsForVertical = []
            verticalSideMovedToRoot = false
            _ = root
        }
        sv.adjustSubviews()
        if restoringSidebar {
            useCanvasLayout(false)
            previewTrailing?.isActive = false
            if let panel = hud {
                previewToHUDRight?.isActive = false
                previewToHUDRight = preview.trailingAnchor.constraint(equalTo: panel.leadingAnchor, constant: -12)
                previewToHUDRight?.isActive = true
            }
            applyPresentationResponsiveLayout()
            let target = min(max(savedSplitX, 180), max(200, sv.bounds.width - 260))
            sv.setPosition(target, ofDividerAt: 0)
            window?.contentView?.layoutSubtreeIfNeeded()
        }
    }

    private func resetPresentationSplitLayoutForExit() {
        if presentationVerticalActive {
            exitVerticalPresentationLayout(restoringSidebar: false)
        }
        splitHUDTrailing?.isActive = false
        splitHUDTrailing = nil
        splitRootTrailing?.isActive = true
    }

    private func applyPresentationResponsiveLayout() {
        guard presentationMode, let w = window else { return }
        let width = w.frame.width
        let hudW: CGFloat = width >= 1180 ? 360 : (width >= 1060 ? 320 : 296)
        hudWidthConstraint?.constant = hudW
        if savedOutlineVisible || isPDFMode {
            if presentationVerticalActive {
                sideView?.isHidden = false
                outlineScroll?.isHidden = false
                deckScroll?.isHidden = true
            } else {
                let showOutline = isPDFMode ? true : width >= 1150
                sideView?.isHidden = !showOutline
                outlineWidth?.constant = showOutline ? 168 : 0
                outlineScroll?.isHidden = !showOutline
                deckScroll?.isHidden = true
            }
        }
    }

    func windowDidResize(_ notification: Notification) {
        if isPDFMode {
            if presentationMode {
                applyPresentationResponsiveLayout()
                window?.contentView?.layoutSubtreeIfNeeded()
                splitView.adjustSubviews()
                splitView.setPosition(168, ofDividerAt: 0)
                return
            }
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            window?.contentView?.layoutSubtreeIfNeeded()
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
            return
        }
        if presentationMode { applyPresentationResponsiveLayout() }
    }

    private func applyPDFChromeVisibility() {
        let pdf = isPDFMode
        modeControl?.isHidden = pdf
        quickButton?.isHidden = pdf
        appearanceButton?.isHidden = pdf
        sidebarToggleButton?.isHidden = pdf
        pdfThumbButton?.isHidden = !pdf
        pdfThumbButton?.title = L10n.t("缩略图", "Thumbnails")
        zoomControls?.isHidden = !pdf
        updatePDFZoomUI(AppModel.shared.pdfZoomScale)
    }

    @objc private func pdfOCRUpdated() {
        updatePreviewInfo(page: previewSlideIndex + 1)
        pdfNavigator?.refresh()
    }

    func refreshPDFOCRStatus() {
        updatePreviewInfo(page: previewSlideIndex + 1)
    }

    @objc func refreshLocalizedChrome() {
        slashEntriesCache = []
        slashMenuCache = nil
        closeCompletion()
        updateWindowTitle()
        modeControl?.setLabel(L10n.t("编辑", "Edit"), forSegment: 0)
        modeControl?.setLabel(L10n.t("分屏", "Split"), forSegment: 1)
        modeControl?.setLabel(L10n.t("预览", "Preview"), forSegment: 2)
        sidebarSegment?.setLabel(L10n.t("幻灯片", "Slides"), forSegment: 0)
        sidebarSegment?.setLabel(L10n.t("演示库", "Library"), forSegment: 1)
        presentButton?.title = L10n.t("▶ 开始演讲", "▶ Present")
        appearanceButton?.toolTip = L10n.t("切换白天 / 黑夜模式", "Toggle light / dark mode")
        quickButton?.toolTip = L10n.t("主题与换页动画", "Theme & transition")
        updateSidebarHeaderButton()
        applyPDFChromeVisibility()
        updateFrontBar()
        updatePreviewInfo(page: currentCursorSlideIndex() + 1)
        updateStatusBar()
        hud?.refreshLocalization()
    }

    // MARK: - smart paste / formatting / diagnostics / history

    private func handleSmartPaste() -> Bool {
        let pb = NSPasteboard.general
        let sel = textView.selectedRange()
        if let raw = pb.string(forType: .string), !raw.isEmpty {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            // URL pasted over a selection → markdown link
            if sel.length > 0, !trimmed.contains("\n"), !trimmed.contains(" "),
               let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(),
               scheme == "http" || scheme == "https" {
                let selected = (textView.string as NSString).substring(with: sel)
                let link = "[\(selected)](\(trimmed))"
                if textView.shouldChangeText(in: sel, replacementString: link) {
                    textView.textStorage?.replaceCharacters(in: sel, with: link)
                    textView.didChangeText()
                    textView.setSelectedRange(NSRange(location: sel.location + (link as NSString).length, length: 0))
                }
                return true
            }
            // Spreadsheet cells (TSV) → GFM table
            if let table = MarkdownEditing.markdownTable(fromTSV: raw) {
                let atLineStart = sel.location == 0
                    || (textView.string as NSString).character(at: sel.location - 1) == 10
                let block = (atLineStart ? "" : "\n") + table + "\n"
                let start = insertAtCaret(block)
                textView.setSelectedRange(NSRange(location: start + (block as NSString).length, length: 0))
                return true
            }
            return false
        }
        // Clipboard image (screenshot / copied picture) → assets/
        guard let image = NSImage(pasteboard: pb),
              let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]),
              let docURL = AppModel.shared.document?.fileURL else { return false }
        let base = docURL.deletingLastPathComponent()
        let assets = base.appendingPathComponent("assets", isDirectory: true)
        try? FileManager.default.createDirectory(at: assets, withIntermediateDirectories: true)
        let f = DateFormatter(); f.dateFormat = "yyyyMMdd-HHmmss"
        let stem = docURL.deletingPathExtension().lastPathComponent
        var name = "\(stem)-\(f.string(from: Date())).png"
        var n = 2
        while FileManager.default.fileExists(atPath: assets.appendingPathComponent(name).path) {
            name = "\(stem)-\(f.string(from: Date()))-\(n).png"; n += 1
        }
        do {
            try png.write(to: assets.appendingPathComponent(name))
        } catch { return false }
        let md = "![](assets/\(name))"
        insertAtCaret(md)
        return true
    }

    func applyFormat(_ kind: String) {
        switch kind {
        case "bold": boldSelection()
        case "italic": italicSelection()
        case "code": codeSelection()
        case "link": linkSelection()
        case let k where k.hasPrefix("fragmentStep:"):
            let idx = Int(k.dropFirst("fragmentStep:".count)) ?? 1
            fragmentSelection(effect: "fade-up", fragmentIndex: idx)
        case let k where k.hasPrefix("fragment:"):
            fragmentSelection(effect: String(k.dropFirst("fragment:".count)))
        case let k where k.hasPrefix("layout:"):
            applySlideLayout(String(k.dropFirst("layout:".count)))
        case "h1": applyWrap(MarkdownEditing.toggleLinePrefix(textView.string, range: textView.selectedRange(), prefix: "# "))
        case "h2": applyWrap(MarkdownEditing.toggleLinePrefix(textView.string, range: textView.selectedRange(), prefix: "## "))
        case "h3": applyWrap(MarkdownEditing.toggleLinePrefix(textView.string, range: textView.selectedRange(), prefix: "### "))
        case "bullet": applyWrap(MarkdownEditing.toggleLinePrefix(textView.string, range: textView.selectedRange(), prefix: "- "))
        case "ordered": applyWrap(MarkdownEditing.toggleLinePrefix(textView.string, range: textView.selectedRange(), prefix: "1. "))
        case "quote": applyWrap(MarkdownEditing.toggleLinePrefix(textView.string, range: textView.selectedRange(), prefix: "> "))
        default: break
        }
    }

    /// Apply a canonical slide layout to the slide containing the caret or
    /// selection. Reuses the same writer as the page-actions menu so muyan
    /// blocks, block YAML and `.slide` comments all stay in sync.
    private func applySlideLayout(_ raw: String) {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard DirectiveRegistry.layoutValues.contains(value) else { return }
        setSlideLayoutShortcut(value, at: currentCursorSlideIndex())
    }

    private func ensureFormatBar() -> SelectionFormatBar {
        if let b = formatBar { return b }
        let b = SelectionFormatBar()
        b.onFormat = { [weak self] kind in self?.applyFormat(kind) }
        window?.contentView?.addSubview(b)
        b.isHidden = true
        formatBar = b
        return b
    }

    private func hideFormatBar() {
        formatBar?.isHidden = true
    }

    @objc private func editorDidScroll() {
        hideFormatBar()
    }

    func updateSelectionBar() {
        guard !presentationMode, editorMode != .preview, !(leftPane?.isHidden ?? true),
              let root = window?.contentView else { hideFormatBar(); return }
        let sel = textView.selectedRange()
        guard sel.length > 0, window?.firstResponder === textView else { hideFormatBar(); return }
        guard let layout = textView.layoutManager, let tc = textView.textContainer else { hideFormatBar(); return }
        let glyph = layout.glyphRange(forCharacterRange: sel, actualCharacterRange: nil)
        var rect = layout.boundingRect(forGlyphRange: glyph, in: tc)
        rect.origin.x += textView.textContainerOrigin.x
        rect.origin.y += textView.textContainerOrigin.y
        let inWindow = textView.convert(rect, to: nil)
        let inRoot = root.convert(inWindow, from: nil)
        let bar = ensureFormatBar()
        let size = bar.fittingSize
        var x = inRoot.midX - size.width / 2
        x = max(8, min(x, root.bounds.width - size.width - 8))
        var y = inRoot.maxY + 6
        if y + size.height > root.bounds.height - 8 {
            y = inRoot.minY - size.height - 6
        }
        bar.frame = NSRect(x: round(x), y: round(y), width: size.width, height: size.height)
        bar.isHidden = false
    }

    func refreshDiagnostics() {
        let base = AppModel.shared.document?.fileURL.deletingLastPathComponent()
        var merged = MarkdownDiagnostics.check(text: textView.string, baseURL: base)
        if !isPDFMode, !overflowSlides.isEmpty {
            let text = textView.string
            let count = AppModel.shared.document?.deck.slides.count ?? 0
            for idx in overflowSlides.sorted() where idx >= 0 && idx < count {
                guard let offset = MarkdownPipeline.slideStartOffset(idx, in: text) else { continue }
                let line = MarkdownEditing.lineNumber(at: offset, in: text)
                merged.append(MarkdownDiagnostic(line: line,
                                                 message: L10n.t("第 \(idx + 1) 页内容可能溢出安全区", "Slide \(idx + 1) content may overflow the safe area"),
                                                 severity: .warning))
            }
        }
        diagnostics = merged
        diagButton?.isHidden = diagnostics.isEmpty
        if !diagnostics.isEmpty {
            diagButton?.title = L10n.t("⚠ \(diagnostics.count)", "⚠ \(diagnostics.count)")
        }
    }

    func debugSmartPaste() -> Bool { handleSmartPaste() }
    func debugFormatBar() -> String {
        "bar=\(formatBar != nil) hidden=\(formatBar?.isHidden ?? true) frame=\(formatBar?.frame ?? .zero)"
    }

    func debugDiagnostics() -> String {
        "diag=\(diagnostics.count) buttonHidden=\(diagButton?.isHidden ?? true) title=\(diagButton?.title ?? "-") items=\(diagnostics.map { "L\($0.line):\($0.message)" }.joined(separator: ";"))" 
    }

    @objc private func showDiagnosticsMenu(_ sender: NSButton) {
        guard !diagnostics.isEmpty else { return }
        let menu = NSMenu(title: L10n.t("Markdown 问题", "Markdown issues"))
        for (i, d) in diagnostics.enumerated() {
            let item = NSMenuItem(title: L10n.t("第 \(d.line) 行 · \(d.message)", "Line \(d.line) · \(d.message)"),
                                  action: #selector(diagnosticChosen(_:)), keyEquivalent: "")
            item.target = self
            item.tag = i
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 4), in: sender)
    }

    @objc private func diagnosticChosen(_ item: NSMenuItem) {
        guard diagnostics.indices.contains(item.tag) else { return }
        jumpToDiagnostic(line: diagnostics[item.tag].line)
    }

    func jumpToDiagnostic(line: Int) {
        let text = textView.string
        let offset = min(MarkdownEditing.utf16Offset(ofLine: line, in: text), (text as NSString).length)
        window?.makeFirstResponder(textView)
        textView.setSelectedRange(NSRange(location: offset, length: 0))
        textView.scrollRangeToVisible(NSRange(location: offset, length: 1))
        let idx = MarkdownPipeline.slideIndex(forUTF16Offset: offset, in: text)
        previewSlideIndex = idx
        preview.goToSlide(idx)
    }

    /// Restore a snapshot from local history; the current content is itself
    /// snapshotted first by the save path, so nothing is lost.
    func restoreFromHistory(_ snapshot: URL) {
        guard let text = DeckHistory.read(snapshot) else { return }
        applyTextReplacement(text)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        isDirty = true
        save()
        renderToPreview()
    }

    // MARK: - slash commands / typewriter / table format

    func applyTypewriterSetting() {
        textView.typewriterMode = SettingsStore.typewriter
        textView.foldDirectiveBlocks = SettingsStore.foldDirectiveBlocks
    }

    @objc func insertMermaid() {
        let block = "\n```mermaid\ngraph TD\n  A[开始] --> B[结束]\n```\n"
        let start = insertAtCaret(block)
        let inside = start + "\n```mermaid\n".count
        textView.setSelectedRange(NSRange(location: inside, length: 0))
    }

    /// Build a slash submenu from DirectiveRegistry (single source for values).
    private func addMuyanRegistrySubmenu(to menu: NSMenu) {
        let root = NSMenuItem(title: L10n.t("Muyan 指令 ▸", "Muyan Directives ▸"), action: nil, keyEquivalent: "")
        let sub = NSMenu(title: L10n.t("Muyan 指令", "Muyan Directives"))
        func addChoice(_ title: String, key: String, values: [String]) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            for v in values where v != "default" {
                let it = m.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: key), action: #selector(slashMuyanDirective(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(key)=\(v)"
            }
            item.submenu = m
            sub.addItem(item)
        }
        if let layouts = DirectiveRegistry.allowedValues("layout", scope: .slide) { addChoice(L10n.t("本页布局", "Slide layout"), key: "layout", values: layouts) }
        if let transitions = DirectiveRegistry.allowedValues("transition", scope: .slide) { addChoice(L10n.t("本页换页", "Slide transition"), key: "transition", values: transitions) }
        if let vis = DirectiveRegistry.allowedValues("visibility", scope: .slide) { addChoice(L10n.t("本页可见性", "Slide visibility"), key: "visibility", values: vis) }
        if let pg = DirectiveRegistry.allowedValues("paginate", scope: .slide) { addChoice(L10n.t("本页页码", "Slide number"), key: "paginate", values: pg) }
        if let list = DirectiveRegistry.allowedValues("list", scope: .slide) { addChoice(L10n.t("本页列表", "Slide list"), key: "list", values: list) }
        let scalingItem = NSMenuItem(title: L10n.t("本页自动缩放", "Slide auto scaling"), action: nil, keyEquivalent: "")
        let scalingMenu = NSMenu(title: L10n.t("本页自动缩放", "Slide auto scaling"))
        for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
            let it = scalingMenu.addItem(withTitle: title, action: #selector(slashMuyanDirective(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "autoScaling=\(v)"
        }
        scalingItem.submenu = scalingMenu
        sub.addItem(scalingItem)
        let animItem = NSMenuItem(title: L10n.t("本页自动动画", "Slide auto animate"), action: nil, keyEquivalent: "")
        let animMenu = NSMenu(title: L10n.t("本页自动动画", "Slide auto animate"))
        for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
            let it = animMenu.addItem(withTitle: title, action: #selector(slashMuyanDirective(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "autoAnimate=\(v)"
        }
        animMenu.addItem(.separator())
        func addAnimOption(_ title: String, field: String, value: String) {
            let it = animMenu.addItem(withTitle: title, action: #selector(slashMuyanAutoAnimate(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "\(field)=\(value)"
        }
        for d in ["0.4", "0.6", "0.8", "1"] {
            addAnimOption(L10n.t("时长：\(d) 秒", "Duration: \(d)s"), field: "duration", value: d)
        }
        animMenu.addItem(.separator())
        for e in ["ease", "linear", "ease-out", "ease-in-out"] {
            addAnimOption(L10n.t("缓动：\(e)", "Easing: \(e)"), field: "easing", value: e)
        }
        animMenu.addItem(.separator())
        addAnimOption(L10n.t("未匹配元素：淡入淡出关闭", "Unmatched: fade off"), field: "unmatched", value: "false")
        addAnimOption(L10n.t("未匹配元素：淡入淡出开启", "Unmatched: fade on"), field: "unmatched", value: "true")
        addAnimOption(L10n.t("分组 ID：group-a", "Group ID: group-a"), field: "id", value: "group-a")
        addAnimOption(L10n.t("重新开始匹配", "Restart matching"), field: "restart", value: "true")
        animItem.submenu = animMenu
        sub.addItem(animItem)
        // Slide background presets + clear, plus nested templates.
        let bgItem = NSMenuItem(title: L10n.t("本页背景", "Slide background"), action: nil, keyEquivalent: "")
        let bgMenu = NSMenu(title: L10n.t("本页背景", "Slide background"))
        for (kind, title) in [("gradient", L10n.t("渐变背景", "Gradient background")),
                              ("color", L10n.t("纯色背景", "Solid color background")),
                              ("image", L10n.t("图片背景", "Image background"))] {
            let it = bgMenu.addItem(withTitle: title, action: #selector(slashMuyanBackground(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = kind
        }
        bgMenu.addItem(.separator())
        let colors: [(String, String, String, String)] = [
            ("深蓝", "Navy", "navy", "#0f172a"), ("暖白", "Warm White", "warm-white", "#f8fafc"),
            ("浅灰", "Light Gray", "light-gray", "#f3f4f6"), ("纯黑", "Black", "black", "#111111"),
            ("暗红", "Dark Red", "dark-red", "#7f1d1d"), ("墨绿", "Dark Green", "dark-green", "#064e3b"),
            ("紫色", "Purple", "purple", "#4c1d95")
        ]
        for (zh, en, _, hex) in colors {
            let it = bgMenu.addItem(withTitle: L10n.t("背景色：\(zh)", "Color: \(en)"), action: #selector(slashMuyanBackground(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "color:\(hex)"
        }
        let clear = bgMenu.addItem(withTitle: L10n.t("清除本页背景", "Clear slide background"), action: #selector(slashMuyanBackground(_:)), keyEquivalent: "")
        clear.target = self
        clear.representedObject = "clear"
        bgItem.submenu = bgMenu
        sub.addItem(bgItem)
        // Deck-level muyan frontmatter shortcuts.
        let deckItem = NSMenuItem(title: L10n.t("文档配置 ▸", "Deck config ▸"), action: nil, keyEquivalent: "")
        let deckMenu = NSMenu(title: L10n.t("文档配置", "Deck config"))
        func addDeckChoice(_ title: String, key: String, values: [String]) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            for v in values {
                let it = m.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: key), action: #selector(slashMuyanDeckDirective(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(key)=\(v)"
            }
            item.submenu = m
            deckMenu.addItem(item)
        }
        addDeckChoice(L10n.t("文档画幅", "Deck size"), key: "size", values: ["16:9", "4:3", "9:16"])
        if let t = DirectiveRegistry.allowedValues("transition", scope: .deck) { addDeckChoice(L10n.t("文档换页", "Deck transition"), key: "transition", values: t) }
        if let t = DirectiveRegistry.allowedValues("backgroundTransition", scope: .deck) { addDeckChoice(L10n.t("文档背景切换", "Deck background transition"), key: "backgroundTransition", values: t) }
        if let a = DirectiveRegistry.allowedValues("arrowMode", scope: .deck) { addDeckChoice(L10n.t("文档方向键", "Deck arrow mode"), key: "arrowMode", values: a) }
        if let c = DirectiveRegistry.allowedValues("codeTheme", scope: .deck) { addDeckChoice(L10n.t("文档代码主题", "Deck code theme"), key: "codeTheme", values: c) }
        if let m = DirectiveRegistry.allowedValues("marpListFragments", scope: .deck) { addDeckChoice(L10n.t("文档列表策略", "Deck list policy"), key: "marpListFragments", values: m) }
        let scaling = NSMenuItem(title: L10n.t("文档自动缩放", "Deck auto scaling"), action: nil, keyEquivalent: "")
        let sm = NSMenu(title: L10n.t("文档自动缩放", "Deck auto scaling"))
        for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
            let it = sm.addItem(withTitle: title, action: #selector(slashMuyanDeckDirective(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "autoScaling=\(v)"
        }
        scaling.submenu = sm
        deckMenu.addItem(scaling)
        let deckAnim = NSMenuItem(title: L10n.t("文档自动动画", "Deck auto animate"), action: nil, keyEquivalent: "")
        let dam = NSMenu(title: L10n.t("文档自动动画", "Deck auto animate"))
        for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
            let it = dam.addItem(withTitle: title, action: #selector(slashMuyanDeckDirective(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "autoAnimate=\(v)"
        }
        deckAnim.submenu = dam
        deckMenu.addItem(deckAnim)
        addDeckChoice(L10n.t("文档自动动画时长", "Deck auto animate duration"), key: "autoAnimateDuration", values: ["0.4", "0.6", "0.8", "1"])
        addDeckChoice(L10n.t("文档自动动画缓动", "Deck auto animate easing"), key: "autoAnimateEasing", values: ["ease", "linear", "ease-out", "ease-in-out"])
        let deckAnimUnmatched = NSMenuItem(title: L10n.t("文档未匹配元素动画", "Deck auto animate unmatched"), action: nil, keyEquivalent: "")
        let daun = NSMenu(title: L10n.t("文档未匹配元素动画", "Deck auto animate unmatched"))
        for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
            let it = daun.addItem(withTitle: title, action: #selector(slashMuyanDeckDirective(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "autoAnimateUnmatched=\(v)"
        }
        deckAnimUnmatched.submenu = daun
        deckMenu.addItem(deckAnimUnmatched)
        addDeckChoice(L10n.t("文档自动动画样式", "Deck auto animate styles"), key: "autoAnimateStyles", values: ["opacity, transform", "opacity, transform, color, background-color"])
        addDeckChoice(L10n.t("文档画布留白", "Deck margin"), key: "margin", values: ["0.04", "0.06", "0.08"])
        addDeckChoice(L10n.t("文档最小缩放", "Deck min scale"), key: "minScale", values: ["0.2", "0.3", "0.4"])
        addDeckChoice(L10n.t("文档最大缩放", "Deck max scale"), key: "maxScale", values: ["1.5", "2", "2.5"])
        deckItem.submenu = deckMenu
        sub.addItem(deckItem)
        root.submenu = sub
        menu.addItem(root)
    }

    /// Locate where a canonical ```muyan block belongs on the current slide:
    /// returns slide index and UTF-16 offset after leading blank lines/comments.
    private func muyanSlideAnchor() -> (slideIndex: Int, offset: Int)? {
        let text = currentText()
        let ns = text as NSString
        let slideIdx = MarkdownPipeline.slideIndex(forUTF16Offset: textView.selectedRange().location, in: text)
        guard let slideStart = MarkdownPipeline.slideStartOffset(slideIdx, in: text) else { return nil }
        var offset = slideStart
        var inComment = false
        while offset < ns.length {
            let lineRange = ns.lineRange(for: NSRange(location: offset, length: 0))
            let rawLine = ns.substring(with: lineRange)
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if inComment {
                if line.contains("-->") { inComment = false }
                offset = NSMaxRange(lineRange)
                continue
            }
            if line.isEmpty { offset = NSMaxRange(lineRange); continue }
            if line.hasPrefix("<!--") {
                if !line.contains("-->") { inComment = true }
                offset = NSMaxRange(lineRange)
                continue
            }
            break
        }
        return (slideIdx, offset)
    }

    /// Insert a minimal canonical ```muyan block at the top of the current slide
    /// (after leading comments/blank lines). Existing muyan block: jump inside it.
    @objc func insertMuyanBlock() {
        guard let anchor = muyanSlideAnchor() else { return }
        let text = currentText()
        let ns = text as NSString
        let offset = anchor.offset
        let tail = offset < ns.length ? ns.substring(from: offset) : ""
        if tail.hasPrefix("```muyan") {
            let openerLen = ("```muyan" as NSString).length
            let afterOpener = offset + openerLen
            let newline = ns.range(of: "\n", options: [], range: NSRange(location: afterOpener, length: max(0, ns.length - afterOpener)))
            let caret = newline.location == NSNotFound ? ns.length : newline.location + 1
            textView.setSelectedRange(NSRange(location: caret, length: 0))
            textView.scrollRangeToVisible(textView.selectedRange())
            window?.makeFirstResponder(textView)
            return
        }
        let template = "```muyan\nlayout: center\n```\n\n"
        textView.insertText(template, replacementRange: NSRange(location: offset, length: 0))
        let afterInsert = currentText() as NSString
        let centerRange = afterInsert.range(of: "center", options: [], range: NSRange(location: offset, length: min(afterInsert.length - offset, (template as NSString).length)))
        if centerRange.location != NSNotFound {
            textView.setSelectedRange(centerRange)
        } else {
            textView.setSelectedRange(NSRange(location: offset + (template as NSString).length, length: 0))
        }
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    @objc func slashMuyanAutoAnimate(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String,
              let eq = spec.firstIndex(of: "=") else { return }
        insertOrUpdateMuyanAutoAnimate(field: String(spec[..<eq]), value: String(spec[spec.index(after: eq)...]))
    }

    /// Insert/update a nested `autoAnimate` mapping field in the current slide block.
    func insertOrUpdateMuyanAutoAnimate(field: String, value: String) {
        guard let anchor = muyanSlideAnchor() else { return }
        let text = currentText()
        let ns = text as NSString
        let offset = anchor.offset
        let tail = offset < ns.length ? ns.substring(from: offset) : ""
        let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
        let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
        let child = "\(field): \(rendered)"
        if tail.hasPrefix("```muyan") {
            let openerEnd = ns.range(of: "\n", options: [], range: NSRange(location: offset, length: ns.length - offset)).location
            guard openerEnd != NSNotFound else { return }
            let closeRange = ns.range(of: "\n```", options: [], range: NSRange(location: openerEnd + 1, length: ns.length - (openerEnd + 1)))
            let closeLineStart = closeRange.location == NSNotFound ? ns.length : closeRange.location + 1
            let bodyRange = NSRange(location: openerEnd + 1, length: closeLineStart - (openerEnd + 1))
            let body = ns.substring(with: bodyRange)
            var lines = body.components(separatedBy: "\n")
            var changed = false
            if let idx = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("autoAnimate:") }) {
                let indent = String(lines[idx].prefix { $0 == " " || $0 == "\t" })
                let after = lines[idx].split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).dropFirst().joined().trimmingCharacters(in: .whitespaces)
                if after.isEmpty {
                    var end = idx + 1
                    while end < lines.count {
                        let l = lines[end]
                        if l.hasPrefix(indent + " ") || l.hasPrefix(indent + "\t") { end += 1 } else { break }
                    }
                    if let ci = lines[(idx + 1)..<max(idx + 1, end)].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("\(field):") }) {
                        let ciIndent = String(lines[ci].prefix { $0 == " " || $0 == "\t" })
                        lines[ci] = ciIndent + child
                    } else {
                        lines.insert(indent + "  " + child, at: end)
                    }
                } else {
                    lines[idx] = indent + "autoAnimate:"
                    lines.insert(contentsOf: [indent + "  enabled: true", indent + "  " + child], at: idx + 1)
                }
                changed = true
            }
            if !changed {
                lines.insert(contentsOf: ["autoAnimate:", "  " + child], at: 0)
            }
            var newBody = lines.joined(separator: "\n")
            if body.hasSuffix("\n") && !newBody.hasSuffix("\n") { newBody += "\n" }
            textView.insertText(newBody, replacementRange: bodyRange)
        } else {
            let template = "```muyan\nautoAnimate:\n  \(child)\n```\n\n"
            textView.insertText(template, replacementRange: NSRange(location: offset, length: 0))
        }
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    /// Insert or update one scalar directive in the current slide's ```muyan block.
    @objc func slashMuyanDirective(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String,
              let eq = spec.firstIndex(of: "=") else { return }
        let key = String(spec[..<eq])
        let value = String(spec[spec.index(after: eq)...])
        insertOrUpdateMuyanDirective(key: key, value: value)
    }

    func insertOrUpdateMuyanDirective(key: String, value: String) {
        guard let anchor = muyanSlideAnchor() else { return }
        let text = currentText()
        let ns = text as NSString
        let offset = anchor.offset
        let tail = offset < ns.length ? ns.substring(from: offset) : ""
        // Safe scalar form: quote values starting with # or containing YAML-special chars.
        let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
        let renderedValue = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
        let newLine = "\(key): \(renderedValue)"
        if tail.hasPrefix("```muyan") {
            let openerEnd = (ns.range(of: "\n", options: [], range: NSRange(location: offset, length: ns.length - offset)).location)
            guard openerEnd != NSNotFound else { return }
            let closeRange = ns.range(of: "\n```", options: [], range: NSRange(location: openerEnd + 1, length: ns.length - (openerEnd + 1)))
            let closeLineStart = closeRange.location == NSNotFound ? ns.length : closeRange.location + 1
            let bodyRange = NSRange(location: openerEnd + 1, length: closeLineStart - (openerEnd + 1))
            let body = ns.substring(with: bodyRange)
            let lines = body.components(separatedBy: "\n")
            var replaced = false
            var out: [String] = []
            for var line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("\(key):") || trimmed == "\(key):" {
                    let indent = String(line.prefix { $0 == " " || $0 == "\t" })
                    line = indent + newLine
                    replaced = true
                }
                out.append(line)
            }
            if !replaced {
                // Insert before any existing lines, keeping trailing newline shape.
                if out.last == "" { out.insert(newLine, at: out.count - 1) }
                else { out.append(newLine) }
            }
            var newBody = out.joined(separator: "\n")
            if body.hasSuffix("\n") && !newBody.hasSuffix("\n") { newBody += "\n" }
            textView.insertText(newBody, replacementRange: bodyRange)
            let lineStart = (currentText() as NSString).range(of: newLine, options: [], range: NSRange(location: openerEnd + 1, length: (newBody as NSString).length)).location
            if lineStart != NSNotFound {
                let endLoc = lineStart + (newLine as NSString).length
                textView.setSelectedRange(NSRange(location: endLoc, length: 0))
            }
        } else {
            let template = "```muyan\n\(newLine)\n```\n\n"
            textView.insertText(template, replacementRange: NSRange(location: offset, length: 0))
            let endLoc = offset + (newLine as NSString).length + ("```muyan\n" as NSString).length
            textView.setSelectedRange(NSRange(location: endLoc, length: 0))
        }
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    @objc func slashMuyanDeckDirective(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String, let eq = spec.firstIndex(of: "=") else { return }
        insertOrUpdateMuyanDeckDirective(key: String(spec[..<eq]), value: String(spec[spec.index(after: eq)...]))
    }

    /// Insert or update a field in the document's `muyan:` frontmatter block.
    func insertOrUpdateMuyanDeckDirective(key: String, value: String) {
        let text = currentText()
        let ns = text as NSString
        let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
        let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
        let newLine = "\(key): \(rendered)"
        let rawLines = text.components(separatedBy: "\n")
        let firstTrimmed = rawLines.first?.trimmingCharacters(in: .whitespaces) ?? ""
        let closeIdx = rawLines.dropFirst().firstIndex { $0.trimmingCharacters(in: .whitespaces) == "---" }
        if firstTrimmed == "---", let closeIdx {
            var fmLines = Array(rawLines[1..<closeIdx])
            if let mi = fmLines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "muyan:" }) {
                // Find the end of the muyan block (indented / blank lines).
                var end = mi + 1
                while end < fmLines.count {
                    let l = fmLines[end]
                    if l.hasPrefix(" ") || l.hasPrefix("\t") || l.trimmingCharacters(in: .whitespaces).isEmpty { end += 1 }
                    else { break }
                }
                var replaced = false
                for i in (mi + 1)..<max(mi + 1, end) {
                    let trimmed = fmLines[i].trimmingCharacters(in: .whitespaces)
                    if trimmed.hasPrefix("\(key):") || trimmed == "\(key):" {
                        fmLines[i] = "  \(newLine)"
                        replaced = true
                    }
                }
                if !replaced {
                    // Insert before trailing empty lines of the block so the next top-level key stays clean.
                    var insertAt = end
                    while insertAt > mi + 1 && fmLines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty { insertAt -= 1 }
                    fmLines.insert("  \(newLine)", at: insertAt)
                    if !fmLines[(mi + 1)..<max(mi + 1, insertAt)].contains(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("version:") }) {
                        fmLines.insert("  version: 1", at: mi + 1)
                    }
                }
            } else {
                if !fmLines.isEmpty && fmLines.last?.trimmingCharacters(in: .whitespaces).isEmpty == false { }
                fmLines.append("muyan:")
                fmLines.append("  version: 1")
                fmLines.append("  \(newLine)")
            }
            let newFM = "---\n" + fmLines.joined(separator: "\n") + "\n---"
            let prefixLines = Array(rawLines[0...closeIdx])
            let endOffset = (prefixLines.joined(separator: "\n") as NSString).length
            textView.insertText(newFM, replacementRange: NSRange(location: 0, length: endOffset))
        } else {
            let block = "---\nmuyan:\n  version: 1\n  \(newLine)\n---\n\n"
            textView.insertText(block, replacementRange: NSRange(location: 0, length: 0))
        }
        let updated = currentText() as NSString
        if let r = updated.range(of: newLine, options: [], range: NSRange(location: 0, length: min(updated.length, 500))) as NSRange? {
            textView.setSelectedRange(NSRange(location: r.location + r.length, length: 0))
        }
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    @objc func slashMuyanBackgroundField(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String,
              let eq = spec.firstIndex(of: "=") else { return }
        insertOrUpdateMuyanBackgroundField(field: String(spec[..<eq]), value: String(spec[spec.index(after: eq)...]))
    }

    /// Insert/update a nested `background` mapping field in the current slide block.
    func insertOrUpdateMuyanBackgroundField(field: String, value: String) {
        guard let anchor = muyanSlideAnchor() else { return }
        let text = currentText()
        let ns = text as NSString
        let offset = anchor.offset
        let tail = offset < ns.length ? ns.substring(from: offset) : ""
        let needsQuote = value.hasPrefix("#") || value.contains(":") || value.contains(",") || value.contains("[") || value.contains("{")
        let rendered = needsQuote ? "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\"" : value
        let child = "\(field): \(rendered)"
        if tail.hasPrefix("```muyan") {
            let openerEnd = ns.range(of: "\n", options: [], range: NSRange(location: offset, length: ns.length - offset)).location
            guard openerEnd != NSNotFound else { return }
            let closeRange = ns.range(of: "\n```", options: [], range: NSRange(location: openerEnd + 1, length: ns.length - (openerEnd + 1)))
            let closeLineStart = closeRange.location == NSNotFound ? ns.length : closeRange.location + 1
            let bodyRange = NSRange(location: openerEnd + 1, length: closeLineStart - (openerEnd + 1))
            let body = ns.substring(with: bodyRange)
            var lines = body.components(separatedBy: "\n")
            var changed = false
            if let idx = lines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("background:") }) {
                let indent = String(lines[idx].prefix { $0 == " " || $0 == "\t" })
                let after = lines[idx].split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).dropFirst().joined().trimmingCharacters(in: .whitespaces)
                if after.isEmpty {
                    var end = idx + 1
                    while end < lines.count {
                        let l = lines[end]
                        if l.hasPrefix(indent + " ") || l.hasPrefix(indent + "\t") { end += 1 } else { break }
                    }
                    if let ci = lines[(idx + 1)..<max(idx + 1, end)].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("\(field):") }) {
                        let ciIndent = String(lines[ci].prefix { $0 == " " || $0 == "\t" })
                        lines[ci] = ciIndent + child
                    } else {
                        lines.insert(indent + "  " + child, at: end)
                    }
                } else {
                    let scalar = after.trimmingCharacters(in: CharacterSet(charactersIn: "\"\""))
                    lines[idx] = indent + "background:"
                    let key = scalar.hasPrefix("#") ? "color" : "image"
                    lines.insert(contentsOf: [indent + "  \(key): \"\(scalar)\"", indent + "  " + child], at: idx + 1)
                }
                changed = true
            }
            if !changed {
                lines.insert(contentsOf: ["background:", "  " + child], at: 0)
            }
            var newBody = lines.joined(separator: "\n")
            if body.hasSuffix("\n") && !newBody.hasSuffix("\n") { newBody += "\n" }
            textView.insertText(newBody, replacementRange: bodyRange)
        } else {
            let template = "```muyan\nbackground:\n  \(child)\n```\n\n"
            textView.insertText(template, replacementRange: NSRange(location: offset, length: 0))
        }
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    @objc func slashMuyanGlobalLayer(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String,
              let eq = spec.firstIndex(of: "=") else { return }
        insertOrUpdateMuyanGlobalLayer(field: String(spec[..<eq]), value: String(spec[spec.index(after: eq)...]))
    }

    /// Insert/update `muyan.globalLayers.<field>` in the document frontmatter.
    func insertOrUpdateMuyanGlobalLayer(field: String, value: String) {
        let rendered = "\"\(value.replacingOccurrences(of: "\"", with: "\\\""))\""
        let child = "\(field): \(rendered)"
        let text = currentText()
        let rawLines = text.components(separatedBy: "\n")
        let firstTrimmed = rawLines.first?.trimmingCharacters(in: .whitespaces) ?? ""
        let closeIdx = rawLines.dropFirst().firstIndex { $0.trimmingCharacters(in: .whitespaces) == "---" }
        if firstTrimmed == "---", let closeIdx {
            var fmLines = Array(rawLines[1..<closeIdx])
            if let mi = fmLines.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces) == "muyan:" }) {
                var end = mi + 1
                while end < fmLines.count {
                    let l = fmLines[end]
                    if l.hasPrefix(" ") || l.hasPrefix("\t") || l.trimmingCharacters(in: .whitespaces).isEmpty { end += 1 }
                    else { break }
                }
                let blockEnd = end
                var changed = false
                if let gi = fmLines[(mi + 1)..<max(mi + 1, blockEnd)].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("globalLayers:") }) {
                    let after = fmLines[gi].split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).dropFirst().joined().trimmingCharacters(in: .whitespaces)
                    if after.isEmpty {
                        var gEnd = gi + 1
                        while gEnd < fmLines.count {
                            let l = fmLines[gEnd]
                            if l.hasPrefix("    ") || l.hasPrefix("\t") { gEnd += 1 } else { break }
                        }
                        if let ci = fmLines[(gi + 1)..<max(gi + 1, gEnd)].firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("\(field):") }) {
                            fmLines[ci] = "    " + child
                        } else {
                            var insertAt = gEnd
                            while insertAt > gi + 1 && fmLines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty { insertAt -= 1 }
                            fmLines.insert("    " + child, at: insertAt)
                        }
                    } else {
                        fmLines[gi] = "  globalLayers:"
                        fmLines.insert("    " + child, at: gi + 1)
                    }
                    changed = true
                }
                if !changed {
                    var insertAt = blockEnd
                    while insertAt > mi + 1 && fmLines[insertAt - 1].trimmingCharacters(in: .whitespaces).isEmpty { insertAt -= 1 }
                    fmLines.insert(contentsOf: ["  globalLayers:", "    " + child], at: insertAt)
                    if !fmLines[(mi + 1)..<max(mi + 1, insertAt)].contains(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("version:") }) {
                        fmLines.insert("  version: 1", at: mi + 1)
                    }
                }
            } else {
                fmLines.append("muyan:")
                fmLines.append("  version: 1")
                fmLines.append("  globalLayers:")
                fmLines.append("    " + child)
            }
            let newFM = "---\n" + fmLines.joined(separator: "\n") + "\n---"
            let prefixLines = Array(rawLines[0...closeIdx])
            let endOffset = (prefixLines.joined(separator: "\n") as NSString).length
            textView.insertText(newFM, replacementRange: NSRange(location: 0, length: endOffset))
        } else {
            let block = "---\nmuyan:\n  version: 1\n  globalLayers:\n    \(child)\n---\n\n"
            textView.insertText(block, replacementRange: NSRange(location: 0, length: 0))
        }
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    @objc func slashMuyanBackground(_ sender: NSMenuItem) {
        guard let kind = sender.representedObject as? String else { return }
        insertOrUpdateMuyanBackground(kind: kind)
    }

    /// Insert or replace a nested background template in the current slide's
    /// ```muyan block (gradient / color / image).
    func insertOrUpdateMuyanBackground(kind: String) {
        guard let anchor = muyanSlideAnchor() else { return }
        var actualKind = kind
        var customHex: String?
        var customImage: String?
        if kind.hasPrefix("color:") {
            actualKind = "color"
            customHex = String(kind.dropFirst("color:".count))
        } else if kind.hasPrefix("image:") {
            actualKind = "image"
            customImage = String(kind.dropFirst("image:".count))
        }
        let templateLines: [String]
        switch actualKind {
        case "gradient":
            templateLines = ["background:", "  gradient: \"linear-gradient(135deg, #0f172a, #1e3a8a)\""]
        case "color":
            templateLines = ["background: \"\(customHex ?? "#111827")\""]
        case "image":
            templateLines = ["background:", "  image: \(customImage ?? "./assets/bg.jpg")", "  size: cover"]
        case "clear":
            templateLines = []
        default:
            return
        }
        let text = currentText()
        let ns = text as NSString
        let offset = anchor.offset
        let tail = offset < ns.length ? ns.substring(from: offset) : ""
        if tail.hasPrefix("```muyan") {
            let openerEnd = ns.range(of: "\n", options: [], range: NSRange(location: offset, length: ns.length - offset)).location
            guard openerEnd != NSNotFound else { return }
            let closeRange = ns.range(of: "\n```", options: [], range: NSRange(location: openerEnd + 1, length: ns.length - (openerEnd + 1)))
            let closeLineStart = closeRange.location == NSNotFound ? ns.length : closeRange.location + 1
            let bodyRange = NSRange(location: openerEnd + 1, length: closeLineStart - (openerEnd + 1))
            let body = ns.substring(with: bodyRange)
            let lines = body.components(separatedBy: "\n")
            var out: [String] = []
            var skipping = false
            for line in lines {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("background:") { skipping = true; continue }
                if skipping {
                    if line.hasPrefix(" ") || line.hasPrefix("\t") || trimmed.isEmpty { continue }
                    skipping = false
                }
                out.append(line)
            }
            var trailingEmpty = false
            if out.last == "" { out.removeLast(); trailingEmpty = true }
            out = templateLines + out
            if trailingEmpty { out.append("") }
            var newBody = out.joined(separator: "\n")
            if body.hasSuffix("\n") && !newBody.hasSuffix("\n") { newBody += "\n" }
            textView.insertText(newBody, replacementRange: bodyRange)
        } else {
            guard !templateLines.isEmpty else { return }
            let template = "```muyan\n" + templateLines.joined(separator: "\n") + "\n```\n\n"
            textView.insertText(template, replacementRange: NSRange(location: offset, length: 0))
        }
        let inserted = currentText() as NSString
        let boundary = anchor.offset + ((tail.hasPrefix("```muyan") ? 0 : 0))
        // Put caret near the top of the modified block.
        textView.setSelectedRange(NSRange(location: min(boundary, inserted.length), length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    /// Insert a catalog snippet at the caret (cheat sheet / slash / Insert menu).
    func insertRevealSnippet(_ id: String) {
        guard let entry = RevealCatalog.entry(id: id) else { return }
        let p = RevealCatalog.prepared(entry)
        let start = insertAtCaret(p.text)
        textView.setSelectedRange(NSRange(location: start + p.caret, length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    @objc private func slashRevealById(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        insertRevealSnippet(id)
    }

    @objc func formatTableAtCaret() {
        let loc = textView.selectedRange().location
        guard let r = MarkdownEditing.formatTable(at: loc, in: textView.string) else {
            NSSound.beep()
            return
        }
        applyWrap(r)
    }

    private func buildSlashMenu() -> NSMenu {
        let menu = NSMenu(title: L10n.t("插入", "Insert"))
        func add(_ target: NSMenu, _ title: String, _ action: Selector, _ obj: Any? = nil) {
            let it = NSMenuItem(title: title, action: action, keyEquivalent: "")
            it.target = self
            it.representedObject = obj
            target.addItem(it)
        }
        // --- everyday markdown ---
        add(menu, L10n.t("Muyan 指令块（页面开头）", "Muyan Directive Block (slide top)"), #selector(insertMuyanBlock))
        add(menu, L10n.t("分页（新的一页）", "New Slide"), #selector(insertSlideBreak))
        add(menu, L10n.t("垂直子页（-- 当前页下方）", "Vertical Sub-slide (-- below)"), #selector(insertVerticalSlideBreak))
        addMuyanRegistrySubmenu(to: menu)
        add(menu, L10n.t("表格", "Table"), #selector(insertTable))
        add(menu, L10n.t("图片…", "Image…"), #selector(insertImage))
        add(menu, L10n.t("公式块", "Math Block"), #selector(insertMathBlock))
        add(menu, L10n.t("代码块…", "Code Block…"), #selector(insertCodeBlock))
        add(menu, L10n.t("代码块：限制高度并滚动", "Code block: max height + scroll"), #selector(slashRevealById(_:)), "code-max-height")
        add(menu, L10n.t("代码块：从本地文件导入", "Code block: import from local file"), #selector(slashRevealById(_:)), "code-src")
        add(menu, L10n.t("代码分组（标签页切换）", "Code group (tabbed)"), #selector(slashRevealById(_:)), "code-group")
        let iconRoot = NSMenuItem(title: L10n.t("图标 ▸", "Icon ▸"), action: nil, keyEquivalent: "")
        let iconMenu = NSMenu(title: L10n.t("图标", "Icon"))
        for item in MuyanIcons.all {
            add(iconMenu, L10n.t("图标：\(item.zh) (:\(item.name):)", "Icon: \(item.en) (:\(item.name):)"), #selector(slashRevealById(_:)), "icon-\(item.name)")
        }
        iconRoot.submenu = iconMenu
        menu.addItem(iconRoot)
        let layerRoot = NSMenuItem(title: L10n.t("全局层 / 块级属性 ▸", "Layers / Block Frontmatter ▸"), action: nil, keyEquivalent: "")
        let layerMenu = NSMenu(title: L10n.t("全局层 / 指令块", "Layers / Directive Block"))
        add(layerMenu, L10n.t("Muyan 指令块（页首）", "Muyan directive block (slide top)"), #selector(insertMuyanBlock))
        add(layerMenu, L10n.t("全局层：顶部（globalLayers.top）", "Global top layer (globalLayers.top)"), #selector(slashMuyanGlobalLayer(_:)), "top=**公司名** · 内部资料")
        add(layerMenu, L10n.t("全局层：底部（globalLayers.bottom）", "Global bottom layer (globalLayers.bottom)"), #selector(slashMuyanGlobalLayer(_:)), "bottom={{page}} / {{total}}")
        layerRoot.submenu = layerMenu
        menu.addItem(layerRoot)
        add(menu, L10n.t("Mermaid 图", "Mermaid Diagram"), #selector(insertMermaid))
        add(menu, L10n.t("演讲者备注", "Speaker Note"), #selector(insertSpeakerNote))

        // --- Reveal animations (natural language; apply directly to this slide) ---
        menu.addItem(.separator())
        let animRoot = NSMenuItem(title: L10n.t("本页动画 ▸", "Slide Animation ▸"), action: nil, keyEquivalent: "")
        let anim = NSMenu(title: L10n.t("本页动画", "Slide Animation"))
        add(anim, L10n.t("文字逐条出现（点一下出一条）", "Reveal text step by step (fragment)"), #selector(slashRevealById(_:)), "fragment")
        add(anim, L10n.t("文字按编号顺序出现", "Reveal in numbered order (fragment index)"), #selector(slashRevealById(_:)), "fragment-index")
        add(anim, L10n.t("同一步出现（步骤 1）", "Same step (fragment index 1)"), #selector(slashRevealById(_:)), "fragment-step-same")
        add(anim, L10n.t("指定第 2 步出现", "Appear at step 2"), #selector(slashRevealById(_:)), "fragment-step-2")
        let variantRoot = NSMenuItem(title: L10n.t("文字出现方式 ▸", "Reveal Effect ▸"), action: nil, keyEquivalent: "")
        let variantMenu = NSMenu(title: L10n.t("文字出现方式", "Reveal Effect"))
        let variants: [(String, String)] = [
            (L10n.t("淡入上移", "Fade up"), "frag-fade-up"),
            (L10n.t("淡入下移", "Fade down"), "frag-fade-down"),
            (L10n.t("从左滑入", "From left"), "frag-fade-right"),
            (L10n.t("从右滑入", "From right"), "frag-fade-left"),
            (L10n.t("放大进入", "Zoom in"), "frag-zoom-in"),
            (L10n.t("放大强调", "Grow"), "frag-grow"),
            (L10n.t("删除线", "Strike"), "frag-strike"),
            (L10n.t("红色高亮", "Highlight red"), "frag-highlight-red"),
            (L10n.t("先显示、点击后消失", "Fade out"), "frag-fade-out"),
            (L10n.t("缩小强调", "Shrink"), "frag-shrink"),
            (L10n.t("交替出现（淡入后前一条淡出）", "Alternate (fade in then out)"), "frag-fade-in-then-out"),
            (L10n.t("淡入后半透明", "Fade in then semi out"), "frag-fade-in-then-semi-out"),
            (L10n.t("半透明淡出", "Semi fade out"), "frag-semi-fade-out"),
            (L10n.t("蓝色高亮", "Highlight blue"), "frag-highlight-blue"),
            (L10n.t("绿色高亮", "Highlight green"), "frag-highlight-green"),
            (L10n.t("当前项红色高亮", "Current red"), "frag-highlight-current-red"),
            (L10n.t("当前项蓝色高亮", "Current blue"), "frag-highlight-current-blue"),
            (L10n.t("当前项绿色高亮", "Current green"), "frag-highlight-current-green"),
            (L10n.t("仅当前步骤可见", "Current visible"), "frag-current-visible"),
        ]
        for (title, id) in variants {
            add(variantMenu, title, #selector(slashRevealById(_:)), id)
        }
        variantRoot.submenu = variantMenu
        anim.addItem(variantRoot)
        add(anim, L10n.t("自动动画（两页平滑变形）", "Auto-Animate (two slides)"), #selector(slashMuyanDirective(_:)), "autoAnimate=true")
        add(anim, L10n.t("自动动画：自定义时长（0.8 秒）", "Auto-Animate: duration (0.8s)"), #selector(slashMuyanAutoAnimate(_:)), "duration=0.8")
        add(anim, L10n.t("自动动画：自定义缓动曲线", "Auto-Animate: easing"), #selector(slashMuyanAutoAnimate(_:)), "easing=ease-out")
        add(anim, L10n.t("自动动画：关闭未匹配元素淡入淡出", "Auto-Animate: no unmatched fade"), #selector(slashMuyanAutoAnimate(_:)), "unmatched=false")
        add(anim, L10n.t("自动动画：分组 ID", "Auto-Animate: group ID"), #selector(slashMuyanAutoAnimate(_:)), "id=group-a")
        add(anim, L10n.t("自动动画：重新开始匹配", "Auto-Animate: restart"), #selector(slashMuyanAutoAnimate(_:)), "restart=true")
        anim.addItem(.separator())
        add(anim, L10n.t("清除本页换页覆盖（恢复全局）", "Clear slide transition override (follow deck)"), #selector(slashSetSlideTransition(_:)), "")
        animRoot.submenu = anim
        menu.addItem(animRoot)

        // --- canonical background fields ---
        let bgRoot = NSMenuItem(title: L10n.t("本页背景（更多） ▸", "Slide Background (more) ▸"), action: nil, keyEquivalent: "")
        let bg = NSMenu(title: L10n.t("本页背景（更多）", "Slide Background (more)"))
        add(bg, L10n.t("背景视频（本地文件）", "Background video (local)"), #selector(slashMuyanBackgroundField(_:)), "video=assets/video.mp4")
        add(bg, L10n.t("背景网页 / iframe", "Background iframe"), #selector(slashMuyanBackgroundField(_:)), "iframe=https://example.com")
        let bgTransRoot = NSMenuItem(title: L10n.t("背景切换动画 ▸", "Background Transition ▸"), action: nil, keyEquivalent: "")
        let bgTrans = NSMenu(title: L10n.t("背景切换动画", "Background Transition"))
        for (v, title) in [("fade", L10n.t("淡入 Fade", "Fade")), ("slide", L10n.t("平移 Slide", "Slide")), ("zoom", L10n.t("缩放 Zoom", "Zoom")), ("convex", L10n.t("凸面 Convex", "Convex")), ("concave", L10n.t("凹面 Concave", "Concave")), ("none", L10n.t("无动画 None", "None"))] {
            add(bgTrans, title, #selector(slashMuyanBackgroundField(_:)), "transition=\(v)")
        }
        bgTransRoot.submenu = bgTrans
        bg.addItem(bgTransRoot)
        add(bg, L10n.t("背景图透明度：0.5", "Background opacity: 0.5"), #selector(slashMuyanBackgroundField(_:)), "opacity=0.5")
        let bgSizeRoot = NSMenuItem(title: L10n.t("背景尺寸 ▸", "Background Size ▸"), action: nil, keyEquivalent: "")
        let bgSize = NSMenu(title: L10n.t("背景尺寸", "Background Size"))
        for v in ["cover", "contain", "auto"] {
            add(bgSize, DirectiveRegistry.localizedValueTitle(v, key: "backgroundSize"), #selector(slashMuyanBackgroundField(_:)), "size=\(v)")
        }
        bgSizeRoot.submenu = bgSize
        bg.addItem(bgSizeRoot)
        let bgPosRoot = NSMenuItem(title: L10n.t("背景位置 ▸", "Background Position ▸"), action: nil, keyEquivalent: "")
        let bgPos = NSMenu(title: L10n.t("背景位置", "Background Position"))
        for v in ["center", "top", "bottom", "left", "right"] {
            add(bgPos, DirectiveRegistry.localizedValueTitle(v, key: "backgroundPosition"), #selector(slashMuyanBackgroundField(_:)), "position=\(v)")
        }
        bgPosRoot.submenu = bgPos
        bg.addItem(bgPosRoot)
        let bgRepeatRoot = NSMenuItem(title: L10n.t("背景平铺 ▸", "Background Repeat ▸"), action: nil, keyEquivalent: "")
        let bgRepeat = NSMenu(title: L10n.t("背景平铺", "Background Repeat"))
        for v in ["no-repeat", "repeat", "repeat-x", "repeat-y"] {
            add(bgRepeat, DirectiveRegistry.localizedValueTitle(v, key: "backgroundRepeat"), #selector(slashMuyanBackgroundField(_:)), "repeat=\(v)")
        }
        bgRepeatRoot.submenu = bgRepeat
        bg.addItem(bgRepeatRoot)
        bgRoot.submenu = bg
        menu.addItem(bgRoot)

        // --- image layout ---
        let imgRoot = NSMenuItem(title: L10n.t("图片排版 ▸", "Image Layout ▸"), action: nil, keyEquivalent: "")
        let img = NSMenu(title: L10n.t("图片排版", "Image Layout"))
        add(img, L10n.t("图片居中放大", "Centered large image"), #selector(slashRevealById(_:)), "img-center")
        add(img, L10n.t("两张图并排", "Two images side by side"), #selector(slashRevealById(_:)), "img-pair")
        add(img, L10n.t("三图 / 四图网格", "Image grid (2×2)"), #selector(slashRevealById(_:)), "img-grid")
        add(img, L10n.t("图片铺满整页背景", "Full-bleed background image"), #selector(slashRevealById(_:)), "img-fullbleed")
        imgRoot.submenu = img
        menu.addItem(imgRoot)

        // --- media embeds ---
        let mediaRoot = NSMenuItem(title: L10n.t("媒体嵌入 ▸", "Media ▸"), action: nil, keyEquivalent: "")
        let media = NSMenu(title: L10n.t("媒体嵌入", "Media"))
        add(media, L10n.t("本地视频", "Local video"), #selector(slashRevealById(_:)), "media-video")
        add(media, L10n.t("视频自动循环播放（静音）", "Autoplay looping video (muted)"), #selector(slashRevealById(_:)), "media-video-autoplay")
        add(media, L10n.t("本地音频", "Local audio"), #selector(slashRevealById(_:)), "media-audio")
        add(media, L10n.t("内容区网页 / iframe", "Inline web page / iframe"), #selector(slashRevealById(_:)), "media-iframe")
        mediaRoot.submenu = media
        menu.addItem(mediaRoot)

        // --- Reveal layout ---
        let layoutRoot = NSMenuItem(title: L10n.t("排版与提示 ▸", "Layout & Callouts ▸"), action: nil, keyEquivalent: "")
        let layout = NSMenu(title: L10n.t("排版与提示", "Layout & Callouts"))
        add(layout, L10n.t("三栏", "Three columns"), #selector(slashRevealById(_:)), "columns-3")
        add(layout, L10n.t("提示框", "Callout box"), #selector(slashRevealById(_:)), "callout")
        layoutRoot.submenu = layout
        menu.addItem(layoutRoot)

        // --- deck configuration shortcuts ---
        let cfgRoot = NSMenuItem(title: L10n.t("演示配置 ▸", "Deck Config ▸"), action: nil, keyEquivalent: "")
        let cfg = NSMenu(title: L10n.t("演示配置", "Deck Config"))
        add(cfg, L10n.t("高级配置模板", "Advanced config template"), #selector(slashRevealById(_:)), "config-advanced")
        add(cfg, L10n.t("视差背景", "Parallax background"), #selector(slashRevealById(_:)), "config-parallax")
        add(cfg, L10n.t("RTL / shuffle / loop", "RTL / shuffle / loop"), #selector(slashRevealById(_:)), "config-misc")
        add(cfg, L10n.t("本页样式类（class）", "Slide class"), #selector(slashRevealById(_:)), "data-state")
        cfg.addItem(.separator())
        add(cfg, L10n.t("打开演示设置…", "Open Presentation Settings…"), #selector(openPresentationSettingsFromSlash))
        cfgRoot.submenu = cfg
        menu.addItem(cfgRoot)

        // --- open the full slide settings dialog ---
        add(menu, L10n.t("本页设置…（自己选颜色 / 动画）", "Slide Settings… (pick color / transition)"), #selector(showCurrentSlideSettings))

        return menu
    }

    // MARK: - editor completion (slash / frontmatter / code fence / paths)

    private enum CompletionSessionKind {
        case slash(anchor: Int)
        case frontmatter(range: NSRange)
        case codeFence(range: NSRange)
        case path(range: NSRange)
        case marpDirective(range: NSRange)
        case contextualSlash
    }

    private struct SlashEntry {
        let title: String
        let detail: String
        let category: String
        let keywords: [String]
        let item: NSMenuItem
    }

    private struct FrontmatterContext {
        let range: NSRange
        let candidates: [String]
        let detail: String
    }

    private struct SimpleCompletionContext {
        let range: NSRange
        let candidates: [String]
        let detail: String
    }

    private let codeLanguages = [
        "swift", "python", "javascript", "typescript", "json", "bash", "sh", "zsh",
        "c", "cpp", "objective-c", "java", "kotlin", "go", "rust", "ruby", "php",
        "html", "css", "scss", "sql", "yaml", "toml", "xml", "markdown", "latex", "mermaid",
    ]

    private func caretScreenRect() -> NSRect {
        let len = (textView.string as NSString).length
        let loc = min(max(0, textView.selectedRange().location), len)
        let r = textView.firstRect(forCharacterRange: NSRange(location: loc, length: 0), actualRange: nil)
        if r.width == 0 && r.height == 0 { return NSRect(x: 0, y: 0, width: 1, height: 18) }
        return r
    }

    private func handleCompletionKey(_ event: NSEvent) -> Bool {
        guard completionSession != nil else { return false }
        if !completionPopup.isVisible {
            if event.keyCode == 53 { closeCompletion(); return true }
            return false
        }
        switch event.keyCode {
        case 53: // Esc
            closeCompletion()
            return true
        case 125: // ↓
            completionPopup.moveSelection(1)
            return true
        case 126: // ↑
            completionPopup.moveSelection(-1)
            return true
        case 36, 76, 48: // Return / keypad Enter / Tab
            completionPopup.acceptSelected()
            return true
        default:
            return false
        }
    }

    private func closeCompletion() {
        completionSession = nil
        completionPopup.hide()
    }

    private func startSlashCompletion() {
        let sel = textView.selectedRange()
        let ns = textView.string as NSString
        guard sel.length == 0, sel.location > 0, sel.location <= ns.length,
              ns.character(at: sel.location - 1) == 47 else { return }
        if let ctx = contextualSlashContext() {
            completionSession = .contextualSlash
            showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
            return
        }
        let anchor = sel.location - 1
        completionSession = .slash(anchor: anchor)
        showSlashPopup(anchor: anchor, query: "", caret: sel.location)
    }

    private func refreshCompletionForCurrentText() {
        if let session = completionSession {
            switch session {
            case .slash(let anchor):
                let sel = textView.selectedRange()
                let ns = textView.string as NSString
                guard sel.length == 0, sel.location > anchor, anchor < ns.length,
                      ns.character(at: anchor) == 47 else { closeCompletion(); return }
                let query = ns.substring(with: NSRange(location: anchor + 1, length: sel.location - anchor - 1))
                guard !query.contains("\n") && !query.contains("/") else { closeCompletion(); return }
                showSlashPopup(anchor: anchor, query: query, caret: sel.location)
            case .frontmatter:
                refreshFrontmatterCompletion()
            case .codeFence:
                refreshCodeFenceCompletion()
            case .path:
                refreshPathCompletion()
            case .marpDirective:
                refreshMarpDirectiveCompletion()
            case .contextualSlash:
                if let ctx = contextualSlashContext() {
                    showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
                } else {
                    closeCompletion()
                }
            }
            return
        }
        if let ctx = marpDirectiveContext() {
            completionSession = .marpDirective(range: ctx.range)
            showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
            return
        }
        if let ctx = frontmatterContext() {
            completionSession = .frontmatter(range: ctx.range)
            showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
            return
        }
        if let ctx = codeFenceContext() {
            completionSession = .codeFence(range: ctx.range)
            showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
            return
        }
        if let ctx = pathContext() {
            completionSession = .path(range: ctx.range)
            showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
        }
    }

    private func showCandidatePopup(candidates: [String], range: NSRange, detail: String) {
        guard !candidates.isEmpty else { completionPopup.hide(); return }
        let prev = completionPopup.selectedIndex
        let items = candidates.map { cand in
            let display = MarkdownEditing.friendlyCompletionTitle(cand)
            return CompletionPopup.Item(title: display, detail: detail, action: { [weak self] in
                self?.applyCompletionInsertion(range: range, text: cand)
            })
        }
        completionPopup.show(items: items, near: caretScreenRect(), selected: prev)
    }

    private func applyCompletionInsertion(range: NSRange, text: String) {
        closeCompletion()
        let ns = textView.string as NSString
        guard range.location >= 0, NSMaxRange(range) <= ns.length else { return }
        if textView.shouldChangeText(in: range, replacementString: text) {
            textView.textStorage?.replaceCharacters(in: range, with: text)
            textView.didChangeText()
            textView.setSelectedRange(NSRange(location: range.location + (text as NSString).length, length: 0))
        }
    }

    private func showSlashPopup(anchor: Int, query: String, caret: Int) {
        let entries = filteredSlashEntries(query)
        guard !entries.isEmpty else {
            completionPopup.hide()
            return
        }
        let prev = completionPopup.selectedIndex
        var items: [CompletionPopup.Item] = []
        var lastCategory = ""
        for entry in entries {
            if entry.category != lastCategory {
                items.append(.header(entry.category))
                lastCategory = entry.category
            }
            items.append(CompletionPopup.Item(title: entry.title, detail: "", action: { [weak self] in
                self?.acceptSlashEntry(entry, anchor: anchor, caret: caret)
            }))
        }
        completionPopup.show(items: items, near: caretScreenRect(), selected: prev)
    }

    private func acceptSlashEntry(_ entry: SlashEntry, anchor: Int, caret: Int) {
        closeCompletion()
        let ns = textView.string as NSString
        guard anchor >= 0, anchor < ns.length, ns.character(at: anchor) == 47,
              caret > anchor, caret <= ns.length else { return }
        let range = NSRange(location: anchor, length: caret - anchor)
        if textView.shouldChangeText(in: range, replacementString: "") {
            textView.textStorage?.replaceCharacters(in: range, with: "")
            textView.didChangeText()
        }
        textView.setSelectedRange(NSRange(location: anchor, length: 0))
        window?.makeFirstResponder(textView)
        if let action = entry.item.action {
            _ = NSApp.sendAction(action, to: entry.item.target ?? self, from: entry.item)
        }
    }

    private func slashEntries() -> [SlashEntry] {
        if !slashEntriesCache.isEmpty { return slashEntriesCache }
        let menu = buildSlashMenu()
        slashMenuCache = menu
        var out: [SlashEntry] = []
        func clean(_ s: String) -> String {
            s.replacingOccurrences(of: " ▸", with: "").replacingOccurrences(of: "▸", with: "").trimmingCharacters(in: .whitespaces)
        }
        func walk(_ menu: NSMenu, path: [String]) {
            var submenus: [(NSMenu, String)] = []
            // Emit action items of this level first so common commands like
            // "Vertical Sub-slide" remain visible in the empty-query top results.
            for item in menu.items {
                if item.isSeparatorItem { continue }
                if let sub = item.submenu {
                    submenus.append((sub, item.title))
                } else if item.action != nil {
                    let title = item.title
                    var kws = [title, clean(title)] + path.map(clean)
                    for kw in slashAliases(for: title) { kws.append(kw) }
                    let detail = path.last.map(clean) ?? L10n.t("插入", "Insert")
                    let category = slashCategory(for: title, path: path)
                    out.append(SlashEntry(title: title, detail: detail, category: category, keywords: kws, item: item))
                }
            }
            for (sub, title) in submenus {
                walk(sub, path: path + [clean(title)])
            }
        }
        walk(menu, path: [])
        slashEntriesCache = out
        return out
    }

    func debugSlashTitleDetailPairs() -> [String] {
        slashEntries().map { "\($0.detail) › \($0.title)" }
    }

    private func slashCategory(for title: String, path: [String]) -> String {
        let cleanPath = path.map { $0.replacingOccurrences(of: " ▸", with: "").replacingOccurrences(of: "▸", with: "").trimmingCharacters(in: .whitespaces) }
        if let first = cleanPath.first, first.contains("Muyan") || first.contains("幕演") {
            let prefix = L10n.t("幕演指令", "Muyan")
            if cleanPath.count >= 2 { return prefix + " · " + cleanPath[1] }
            return prefix
        }
        if let first = cleanPath.first {
            return first
        }
        // Root-level everyday commands.
        if title.contains("设置") || title.lowercased().contains("settings") {
            return L10n.t("设置", "Settings")
        }
        return L10n.t("常用操作", "Common")
    }

    private func slashAliases(for title: String) -> [String] {
        let pairs: [(String, [String])] = [
            ("表格", ["table"]), ("图片", ["image", "img", "picture"]),
            ("公式", ["math", "latex", "formula"]), ("代码", ["code", "fence"]),
            ("分页", ["slide", "page break", "new slide"]), ("子页", ["vertical", "sub-slide", "subslide", "subpage", "vslide"]), ("备注", ["note", "speaker"]),
            ("动画", ["animation", "fragment", "effect"]), ("背景", ["background", "bg"]),
            ("换页", ["transition"]), ("排版", ["layout", "columns", "callout"]),
            ("设置", ["settings"]), ("视频", ["video"]), ("网页", ["iframe", "web"]),
            ("链接", ["link", "url"]), ("网格", ["grid"]), ("图注", ["caption"]),
            ("两栏", ["two columns"]), ("三栏", ["three columns"]), ("提示框", ["callout"]),
            ("逐条", ["fragment", "step"]), ("自动轮播", ["auto", "advance"]),
            ("Marp", ["marp", "directive", "bg", "fit", "autoscale", "scoped"]),
            ("分屏", ["split", "bg left", "bg right", "marp"]), ("自动缩放", ["autoscale", "autoscaling", "fit"]),
            ("作用域", ["scoped", "style"]), ("指令", ["directive", "marp"]),
            ("演示配置", ["config", "settings", "aspect", "arrowmode", "codetheme", "parallax", "rtl", "shuffle", "data-state"]),
        ]
        let lower = title.lowercased()
        var out: [String] = []
        for (zh, en) in pairs {
            if title.contains(zh) || en.contains(where: { lower.contains($0) }) {
                out.append(zh)
                out.append(contentsOf: en)
            }
        }
        return out
    }

    private func filteredSlashEntries(_ rawQuery: String) -> [SlashEntry] {
        let q = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let all = slashEntries()
        guard !q.isEmpty else { return Array(all.prefix(40)) }
        var scored: [(Int, Int, SlashEntry)] = []
        for (i, e) in all.enumerated() {
            let t = e.title.lowercased()
            let d = e.detail.lowercased()
            let kws = e.keywords.map { $0.lowercased() }
            var score: Int?
            if t.hasPrefix(q) { score = 0 }
            else if t.contains(q) { score = 1 }
            else if kws.contains(where: { $0.hasPrefix(q) }) { score = 2 }
            else if kws.contains(where: { $0.contains(q) }) { score = 3 }
            else if d.contains(q) { score = 4 }
            if let s = score { scored.append((s, i, e)) }
        }
        return scored.sorted { $0.0 == $1.0 ? $0.1 < $1.1 : $0.0 < $1.0 }.prefix(40).map { $0.2 }
    }

    private func contextualSlashContext() -> SimpleCompletionContext? {
        let themes = DeckTemplates.themes().map(\.id)
        let transitions = DeckTemplates.transitions.map(\.id)
        guard let c = MarkdownEditing.contextualSlash(
            in: textView.string, caretOffset: textView.selectedRange().location,
            themeIDs: themes, transitionIDs: transitions) else { return nil }
        return SimpleCompletionContext(range: c.range, candidates: c.candidates, detail: c.detail)
    }

    private func marpDirectiveContext() -> SimpleCompletionContext? {
        let transitions = DeckTemplates.transitions.map(\.id)
        guard let c = MarkdownEditing.marpDirectiveCompletions(
            in: textView.string, caretOffset: textView.selectedRange().location, transitionIDs: transitions)
        else { return nil }
        return SimpleCompletionContext(range: c.range, candidates: c.candidates, detail: c.detail)
    }

    private func refreshMarpDirectiveCompletion() {
        guard let ctx = marpDirectiveContext() else { closeCompletion(); return }
        completionSession = .marpDirective(range: ctx.range)
        showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
    }

    private func frontmatterContext() -> FrontmatterContext? {
        let ns = textView.string as NSString
        let sel = textView.selectedRange()
        guard sel.length == 0 else { return nil }
        let caret = min(sel.location, ns.length)
        let themes = DeckTemplates.themes().map(\.id)
        let transitions = DeckTemplates.transitions.map(\.id)
        guard let candidates = MarkdownEditing.frontmatterCompletions(
            in: textView.string, caretOffset: caret, themeIDs: themes, transitionIDs: transitions),
            !candidates.isEmpty else { return nil }
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let lineStart = lineRange.location
        let lineUp = ns.substring(with: NSRange(location: lineStart, length: caret - lineStart)) as NSString
        guard lineUp.trimmingCharacters(in: .whitespaces).isEmpty == false else { return nil }
        var lead = 0
        while lead < lineUp.length, lineUp.character(at: lead) == 32 || lineUp.character(at: lead) == 9 { lead += 1 }
        if let colon = lineUp.range(of: ":").location as Int?, colon != NSNotFound {
            var start = colon + 1
            while start < lineUp.length, lineUp.character(at: start) == 32 || lineUp.character(at: start) == 9 { start += 1 }
            let valuePrefix = lineUp.substring(from: start)
            let trimmed = valuePrefix.trimmingCharacters(in: .whitespaces)
            if !trimmed.isEmpty, candidates.count == 1, candidates[0].lowercased() == trimmed.lowercased() {
                return nil
            }
            let range = NSRange(location: lineStart + start, length: lineUp.length - start)
            return FrontmatterContext(range: range, candidates: candidates, detail: L10n.t("文档属性值", "frontmatter value"))
        }
        let range = NSRange(location: lineStart + lead, length: lineUp.length - lead)
        return FrontmatterContext(range: range, candidates: candidates, detail: L10n.t("文档属性键", "frontmatter key"))
    }

    private func refreshFrontmatterCompletion() {
        guard let ctx = frontmatterContext() else { closeCompletion(); return }
        completionSession = .frontmatter(range: ctx.range)
        showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
    }

    private func codeFenceContext() -> SimpleCompletionContext? {
        let ns = textView.string as NSString
        let sel = textView.selectedRange()
        guard sel.length == 0 else { return nil }
        let caret = min(sel.location, ns.length)
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let lineStart = lineRange.location
        let lineUp = ns.substring(with: NSRange(location: lineStart, length: caret - lineStart)) as NSString
        var lead = 0
        while lead < lineUp.length, lineUp.character(at: lead) == 32 || lineUp.character(at: lead) == 9 { lead += 1 }
        guard lead + 3 <= lineUp.length else { return nil }
        let fence = lineUp.substring(with: NSRange(location: lead, length: 3))
        guard fence == "```" || fence == "~~~" else { return nil }
        var contentEnd = NSMaxRange(lineRange)
        if contentEnd > lineStart, ns.character(at: contentEnd - 1) == 10 { contentEnd -= 1 }
        guard caret == contentEnd else { return nil }
        let query = lineUp.substring(from: lead + 3)
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+#.-")
        guard query.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return nil }
        let before = ns.substring(to: lineStart > 0 ? lineStart - 1 : 0)
        let fenceCount = before.components(separatedBy: "\n").filter {
            let t = $0.trimmingCharacters(in: .whitespaces)
            return t.hasPrefix("```") || t.hasPrefix("~~~")
        }.count
        guard fenceCount % 2 == 0 else { return nil }
        let q = query.lowercased()
        let cands = codeLanguages.filter { $0.lowercased().hasPrefix(q) }
        if !q.isEmpty, cands.count == 1, cands[0].lowercased() == q { return nil }
        guard !cands.isEmpty else { return nil }
        let range = NSRange(location: lineStart + lead + 3, length: lineUp.length - (lead + 3))
        return SimpleCompletionContext(range: range, candidates: cands, detail: L10n.t("代码语言", "Language"))
    }

    private func refreshCodeFenceCompletion() {
        guard let ctx = codeFenceContext() else { closeCompletion(); return }
        completionSession = .codeFence(range: ctx.range)
        showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
    }

    private func pathContext() -> SimpleCompletionContext? {
        guard let doc = AppModel.shared.document, !doc.isPDF else { return nil }
        let ns = textView.string as NSString
        let sel = textView.selectedRange()
        guard sel.length == 0 else { return nil }
        let caret = min(sel.location, ns.length)
        let lineRange = ns.lineRange(for: NSRange(location: caret, length: 0))
        let lineStart = lineRange.location
        let linePrefix = ns.substring(with: NSRange(location: lineStart, length: caret - lineStart)) as NSString
        let parenRange = linePrefix.range(of: "(", options: .backwards)
        guard parenRange.location != NSNotFound else { return nil }
        let paren = parenRange.location
        guard paren > 0, linePrefix.character(at: paren - 1) == 93 else { return nil } // preceding "]"
        let beforeBracket = linePrefix.substring(to: paren - 1) as NSString
        let bracketRange = beforeBracket.range(of: "[", options: .backwards)
        guard bracketRange.location != NSNotFound else { return nil }
        let isImage = bracketRange.location > 0 && beforeBracket.character(at: bracketRange.location - 1) == 33 // "!["
        let query = linePrefix.substring(from: paren + 1)
        guard !query.isEmpty, !query.contains(" "), !query.contains("\t"),
              !query.contains(":"), !query.contains(")") else { return nil }
        let q = query.lowercased()
        var rels: [String] = []
        let fm = FileManager.default
        let imageExts: Set<String> = ["png", "jpg", "jpeg", "gif", "svg", "webp", "heic", "bmp", "tiff"]
        if isImage {
            let assets = doc.folderURL.appendingPathComponent("assets", isDirectory: true)
            if let files = try? fm.contentsOfDirectory(at: assets, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for f in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
                where imageExts.contains(f.pathExtension.lowercased()) {
                    rels.append("assets/" + f.lastPathComponent)
                }
            }
            if let files = try? fm.contentsOfDirectory(at: doc.folderURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for f in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
                where imageExts.contains(f.pathExtension.lowercased()) {
                    rels.append(f.lastPathComponent)
                }
            }
        } else {
            if let files = try? fm.contentsOfDirectory(at: doc.folderURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                for f in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent })
                where f.pathExtension.lowercased() == "md" && f.lastPathComponent != doc.fileURL.lastPathComponent {
                    rels.append(f.lastPathComponent)
                }
            }
        }
        let cands = rels.filter { $0.lowercased().contains(q) }
        if cands.count == 1, cands[0].lowercased() == q { return nil }
        guard !cands.isEmpty else { return nil }
        let range = NSRange(location: lineStart + paren + 1, length: linePrefix.length - (paren + 1))
        return SimpleCompletionContext(range: range, candidates: Array(cands.prefix(40)),
                                       detail: isImage ? L10n.t("图片", "Image") : L10n.t("Markdown 文件", "Markdown file"))
    }

    private func refreshPathCompletion() {
        guard let ctx = pathContext() else { closeCompletion(); return }
        completionSession = .path(range: ctx.range)
        showCandidatePopup(candidates: ctx.candidates, range: ctx.range, detail: ctx.detail)
    }

    private func debugCompletionSnapshot() -> String {
        let kind: String
        switch completionSession {
        case .slash(let a)?: kind = "slash@\(a)"
        case .frontmatter(let r)?: kind = "frontmatter[\(r.location),\(r.length)]"
        case .codeFence(let r)?: kind = "code[\(r.location),\(r.length)]"
        case .path(let r)?: kind = "path[\(r.location),\(r.length)]"
        case .marpDirective(let r)?: kind = "marp[\(r.location),\(r.length)]"
        case .contextualSlash?: kind = "contextSlash"
        case nil: kind = "none"
        }
        return "session=\(kind) visible=\(completionPopup.isVisible) count=\(completionPopup.count) selected=\(completionPopup.selectedIndex)"
    }

    private func presentOutlineGenerator() {
        let alert = NSAlert()
        alert.messageText = L10n.t("从大纲生成多页", "Generate slides from outline")
        alert.informativeText = L10n.t("每行写一个页面标题；以 - 开头的行是这页的要点。\n例如：\n第一章 概览\n- 背景\n- 目标\n第二章 方案\n- 做法",
                                       "One slide title per line; lines starting with - become bullets on that slide.\nExample:\nOverview\n- Background\n- Goal\nPlan\n- Steps")
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 440, height: 190))
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.autohidesScrollers = true
        let tv = NSTextView(frame: NSRect(x: 0, y: 0, width: 436, height: 190))
        tv.font = .systemFont(ofSize: 13)
        tv.isRichText = false
        tv.isAutomaticQuoteSubstitutionEnabled = false
        tv.isAutomaticDashSubstitutionEnabled = false
        tv.textContainerInset = NSSize(width: 6, height: 6)
        scroll.documentView = tv
        alert.accessoryView = scroll
        alert.addButton(withTitle: L10n.t("生成", "Generate"))
        alert.addButton(withTitle: L10n.t("取消", "Cancel"))
        alert.window.initialFirstResponder = tv
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        let outline = tv.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !outline.isEmpty else { return }
        guard let doc = AppModel.shared.document else { return }
        let oldCount = doc.deck.slides.count
        let newText = OutlineGenerator.append(to: textView.string, outline: outline)
        guard newText != textView.string else { return }
        applySlideMetaText(newText)
        renderToPreview()
        jumpToSlide(oldCount)
    }

    private func performNewPage(recipeID: String = "default") {
        let recipe = SlideLayoutRecipes.recipe(for: recipeID)
        let skeleton = recipe?.skeleton(zh: L10n.isZh, existingTitle: nil)
            ?? L10n.t("## 新的一页\n\n- 要点一\n- 要点二", "## New slide\n\n- Point one\n- Point two")
        var block = ""
        if let r = recipe, r.id != "default" {
            block += "```muyan\nlayout: \(r.id)\n```\n\n"
        }
        block += skeleton
        let text = textView.string as NSString
        let range = textView.selectedRange()
        let before = text.substring(to: range.location)
        let lead = (!before.isEmpty && !before.hasSuffix("\n")) ? "\n" : ""
        let full = lead + "\n---\n\n" + block + "\n"
        textView.insertText(full, replacementRange: range)
        let end = range.location + (full as NSString).length
        textView.setSelectedRange(NSRange(location: end, length: 0))
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    private func performInsertAction(_ id: String) {
        switch id {
        case "slide-break": performNewPage()
        case "image": insertImage()
        case "table": insertTable()
        case "math": insertMathBlock()
        case "code": insertCodeBlock()
        case "mermaid": insertMermaid()
        case "note": insertSpeakerNote()
        case "outline": presentOutlineGenerator()
        case "h1": insertMarkdownBlock(prefix: "# ", placeholder: L10n.t("标题", "Title"))
        case "h2": insertMarkdownBlock(prefix: "## ", placeholder: L10n.t("标题", "Title"))
        case "h3": insertMarkdownBlock(prefix: "### ", placeholder: L10n.t("标题", "Title"))
        case "ul": insertMarkdownBlock(prefix: "- ", placeholder: L10n.t("列表项", "List item"))
        case "ol": insertMarkdownBlock(prefix: "1. ", placeholder: L10n.t("列表项", "List item"))
        case "quote": insertMarkdownBlock(prefix: "> ", placeholder: L10n.t("引用文字", "Quote"))
        default: break
        }
    }

    private func insertMarkdownBlock(prefix: String, placeholder: String) {
        let ns = textView.string as NSString
        let range = textView.selectedRange()
        let before = ns.substring(to: range.location)
        let needsNewline = !before.isEmpty && !before.hasSuffix("\n")
        let lead = needsNewline ? "\n" : ""
        textView.insertText(lead + prefix + placeholder, replacementRange: range)
        let start = range.location + (lead as NSString).length + (prefix as NSString).length
        textView.setSelectedRange(NSRange(location: start, length: (placeholder as NSString).length))
        textView.scrollRangeToVisible(textView.selectedRange())
        window?.makeFirstResponder(textView)
    }

    func debugPerformInsertAction(_ id: String) { performInsertAction(id) }
    func debugPerformPageAction(_ id: String) { performPageAction(id) }

    func setDirectiveFoldingEnabled(_ enabled: Bool) {
        textView.foldDirectiveBlocks = enabled
    }

    func debugFoldHeight(at char: Int) -> CGFloat { textView.debugFoldLineHeight(at: char) }
    func debugFoldRangeCount() -> Int { textView.debugFoldRangeCount() }

    @objc func showCommandPalette() {
        var entries = slashEntries().map { e in
            CommandPaletteController.Entry(title: e.title, detail: e.detail, keywords: e.keywords) { [weak self] in
                self?.runSlashEntry(e)
            }
        }
        let fileLabel = L10n.t("文件", "File")
        let presentLabel = L10n.t("演示", "Presentation")
        let viewLabel = L10n.t("显示", "View")
        func appEntry(_ title: String, _ detail: String, _ keywords: [String], _ run: @escaping () -> Void) -> CommandPaletteController.Entry {
            CommandPaletteController.Entry(title: title, detail: detail, keywords: keywords, run: run)
        }
        entries.append(contentsOf: [
            appEntry(L10n.t("新建演示…", "New Presentation…"), fileLabel,
                     ["new", "create", "新建", "新演示"], { AppModel.shared.presentNewDeck() }),
            appEntry(L10n.t("打开示例演示", "Open Example Deck"), fileLabel,
                     ["example", "sample", "demo", "示例", "例子"], { AppModel.shared.openExampleDeck() }),
            appEntry(L10n.t("从大纲生成多页…", "Slides from Outline…"), viewLabel,
                     ["outline", "大纲", "批量生成"], { [weak self] in self?.performInsertAction("outline") }),
            appEntry(L10n.t("开始演示", "Start Presenting"), presentLabel,
                     ["present", "play", "slideshow", "放映", "演讲"], { AppModel.shared.startPresentation() }),
            appEntry(L10n.t("结束演示", "End Presentation"), presentLabel,
                     ["end", "stop", "exit", "退出", "结束"], { AppModel.shared.endPresentation() }),
            appEntry(L10n.t("文档设置…", "Deck Settings…"), viewLabel,
                     ["theme", "size", "aspect", "主题", "画幅", "全局设置"], { AppModel.shared.showPresentationSettings() }),
            appEntry(L10n.t("本页设置…", "Slide Settings…"), viewLabel,
                     ["slide settings", "当前页", "本页"], { [weak self] in self?.showCurrentSlideSettings() }),
            appEntry(L10n.t("导出前体检…", "Preflight Check…"), fileLabel,
                     ["check", "validate", "体检", "检查", "错误"], { [weak self] in self?.presentPreflight() }),
            appEntry(L10n.t("导出中心…", "Export Center…"), fileLabel,
                     ["export", "pdf", "html", "png", "导出"], { [weak self] in self?.presentExportCenter() }),
            appEntry(L10n.t("导出 PDF…", "Export PDF…"), fileLabel,
                     ["export", "pdf", "导出"], { [weak self] in self?.presentExport(asPDF: true) }),
        ])
        let palette = CommandPaletteController(entries: entries)
        commandPalette = palette
        palette.showWindow(nil)
    }

    private func runSlashEntry(_ entry: SlashEntry) {
        guard let action = entry.item.action else { return }
        NSApp.sendAction(action, to: entry.item.target ?? self, from: entry.item)
    }

    private func performPageAction(_ id: String) {
        let idx = currentCursorSlideIndex()
        let text = textView.string
        switch id {
        case "duplicate":
            let newText = MarkdownPipeline.duplicateSlide(at: idx, in: text)
            guard newText != text else { return }
            applySlideMetaText(newText)
            jumpOverride = idx + 1
            renderToPreview()
            jumpToSlide(idx + 1)
        case "delete":
            let count = AppModel.shared.document?.deck.slides.count ?? 0
            guard count > 1 else {
                NSSound.beep(); return
            }
            let alert = NSAlert()
            alert.messageText = L10n.t("删除这一页？", "Delete this slide?")
            alert.informativeText = L10n.t("删除后可以用撤销恢复。", "You can undo this action.")
            alert.addButton(withTitle: L10n.t("删除", "Delete"))
            alert.addButton(withTitle: L10n.t("取消", "Cancel"))
            guard alert.runModal() == .alertFirstButtonReturn else { return }
            let newText = MarkdownPipeline.deleteSlide(at: idx, in: text)
            guard newText != text else { return }
            jumpOverride = max(0, idx - 1)
            applySlideMetaText(newText)
            renderToPreview()
        case "up":
            guard idx > 0 else { NSSound.beep(); return }
            let newText = MarkdownPipeline.moveSlide(from: idx, to: idx - 1, in: text)
            guard newText != text else { return }
            jumpOverride = idx - 1
            applySlideMetaText(newText)
            jumpToSlide(idx - 1)
        case "down":
            let count = AppModel.shared.document?.deck.slides.count ?? 0
            guard idx < count - 1 else { NSSound.beep(); return }
            let newText = MarkdownPipeline.moveSlide(from: idx, to: idx + 1, in: text)
            guard newText != text else { return }
            jumpOverride = idx + 1
            applySlideMetaText(newText)
            jumpToSlide(idx + 1)
        case "cover", "section", "end":
            setSlideLayoutShortcut(id, at: idx)
        case "notes":
            insertSpeakerNote()
        default:
            if id.hasPrefix("paginate:") {
                setCurrentSlideScalar(key: "paginate", value: String(id.dropFirst("paginate:".count)))
            } else if id.hasPrefix("list:") {
                setCurrentSlideScalar(key: "list", value: String(id.dropFirst("list:".count)))
            } else if id.hasPrefix("autoAnimate:") {
                setCurrentSlideScalar(key: "autoAnimate", value: String(id.dropFirst("autoAnimate:".count)))
            }
        }
    }

    private func setSlideLayoutShortcut(_ value: String, at idx: Int) {
        let text = textView.string
        let newText: String
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            newText = MarkdownPipeline.updateMuyanSlideField(slideIndex: idx, key: "layout", value: value, in: text)
        } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            newText = MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: "layout", value: value, in: text)
        } else {
            newText = MarkdownPipeline.updateSlideMeta(slideIndex: idx, updates: ["layout": value], in: text)
        }
        applySlideMetaText(newText)
    }

    /// Apply a layout from the visual picker. On an empty slide (or a fresh
    /// placeholder heading) also inject an editable starter skeleton; on a
    /// page that already has content, only change the layout so nothing is lost.
    private func applyLayoutChoice(_ value: String) {
        let idx = currentCursorSlideIndex()
        let text = textView.string
        let layoutID = value.isEmpty ? "default" : value
        guard let recipe = SlideLayoutRecipes.recipe(for: layoutID) else {
            setCurrentSlideScalar(key: "layout", value: value)
            return
        }
        guard let src = MarkdownPipeline.slideSource(idx, in: text) else {
            setCurrentSlideScalar(key: "layout", value: value)
            return
        }
        let info = SlideLayoutRecipes.analyzeSlideSource(src)
        if !info.canReplaceBody {
            let anchor = slideSettingsBar?.composerAnchorView ?? textView
            let oldLayout = currentSlideLayoutID(at: idx)
            if oldLayout == layoutID {
                // Same layout: just open the Arrange panel for editing.
                presentComposerPanel(anchor: anchor, slideIndex: idx)
                return
            }
            let layoutText = slideTextSettingLayout(at: idx, value: value, in: text)
            let updatedSrc = MarkdownPipeline.slideSource(idx, in: layoutText) ?? ""
            let updatedPrefix = SlideLayoutRecipes.analyzeSlideSource(updatedSrc).prefix
            let oldRecipe = SlideLayoutRecipes.recipe(for: oldLayout) != nil ? oldLayout : "default"
            let migrated = SlideComposer.migrate(source: src, from: oldRecipe, to: layoutID,
                                                  newPrefix: updatedPrefix)
            let newSource = SlideComposer.serialize(migrated)
            let newText = MarkdownPipeline.replaceSlide(idx, with: newSource, in: layoutText)
            if newText != text { applySlideMetaText(newText) }
            presentComposerPanel(anchor: anchor, slideIndex: idx)
            return
        }

        let skeleton = recipe.skeleton(zh: L10n.isZh, existingTitle: info.title)
        var newText = text
        let hasMuyan = MarkdownPipeline.slideHasMuyanBlock(idx, in: text)
        let hasBlockYaml = MarkdownPipeline.slideHasBlockYaml(idx, in: text)
        if hasMuyan || hasBlockYaml {
            if hasMuyan {
                newText = MarkdownPipeline.updateMuyanSlideField(slideIndex: idx, key: "layout",
                                                                 value: value.isEmpty ? nil : value, in: newText)
            } else {
                newText = MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: "layout",
                                                                 value: value.isEmpty ? nil : value, in: newText)
            }
            let updated = MarkdownPipeline.slideSource(idx, in: newText) ?? ""
            let uinfo = SlideLayoutRecipes.analyzeSlideSource(updated)
            let merged = [uinfo.prefix, skeleton].filter { !$0.isEmpty }.joined(separator: "\n\n")
            newText = MarkdownPipeline.replaceSlide(idx, with: merged, in: newText)
        } else {
            var parts: [String] = []
            if !info.prefix.isEmpty { parts.append(info.prefix) }
            if !value.isEmpty { parts.append("```muyan\nlayout: \(value)\n```") }
            parts.append(skeleton)
            newText = MarkdownPipeline.replaceSlide(idx, with: parts.joined(separator: "\n\n"), in: newText)
        }
        if newText != text { applySlideMetaText(newText) }
    }

    /// Text-only layout update (no render/cursor side effects) used by the
    /// migration flow before re-shaping the body into the new layout.
    private func slideTextSettingLayout(at idx: Int, value: String, in text: String) -> String {
        let arg: String? = value.isEmpty ? nil : value
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            return MarkdownPipeline.updateMuyanSlideField(slideIndex: idx, key: "layout", value: arg, in: text)
        }
        if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            return MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: "layout", value: arg, in: text)
        }
        guard let arg else {
            return MarkdownPipeline.updateSlideMeta(slideIndex: idx, updates: ["layout": nil], in: text)
        }
        guard let src = MarkdownPipeline.slideSource(idx, in: text) else { return text }
        let lines = src.components(separatedBy: "\n")
        var i = 0
        var inComment = false
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            if inComment {
                if t.contains("-->") { inComment = false }
                i += 1; continue
            }
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("<!--") {
                if !t.contains("-->") { inComment = true }
                i += 1; continue
            }
            break
        }
        let before = lines[0..<i].joined(separator: "\n")
        let after = lines[i...].joined(separator: "\n")
        var parts: [String] = []
        if !before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { parts.append(before) }
        parts.append("```muyan\nlayout: \(arg)\n```")
        if !after.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { parts.append(after) }
        return MarkdownPipeline.replaceSlide(idx, with: parts.joined(separator: "\n\n"), in: text)
    }

    // MARK: - Right-click Arrange flow

    private func arrangeSlideFromContext(at offset: Int) {
        let text = textView.string
        let ns = text as NSString
        let clamped = max(0, min(offset, ns.length))
        let idx = MarkdownPipeline.slideIndex(forUTF16Offset: clamped, in: text)
        textView.setSelectedRange(NSRange(location: clamped, length: 0))
        let anchor = slideSettingsBar?.composerAnchorView ?? textView
        let layout = currentSlideLayoutID(at: idx)
        if layout == "default" || SlideLayoutRecipes.recipe(for: layout) == nil {
            presentLayoutPickerForArrange(anchor: anchor, slideIndex: idx)
        } else {
            presentComposerPanel(anchor: anchor, slideIndex: idx)
        }
    }

    private func presentLayoutPickerForArrange(anchor: NSView, slideIndex: Int) {
        arrangePopover?.performClose(nil)
        composerPopover?.performClose(nil)
        let controller = LayoutPickerController(common: SlideLayoutRecipes.common,
                                                more: SlideLayoutRecipes.more,
                                                current: currentSlideLayoutID(at: slideIndex),
                                                heading: L10n.t("选择版式并排版", "Choose a layout"),
                                                subheading: L10n.t("会把本页现有内容迁移进版式，随后在排版面板里修改。",
                                                                   "Existing content is mapped into the layout, then opened in the Arrange panel.")) { [weak self] id in
            self?.arrangePopover?.performClose(nil)
            self?.arrangePopover = nil
            self?.applyLayoutChoice(id == "default" ? "" : id)
        }
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = controller
        arrangePopover = pop
        pop.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxY)
    }

    // MARK: - Visual slide composer panel

    private func currentSlideLayoutID(at idx: Int) -> String {
        guard let doc = AppModel.shared.document, doc.deck.slides.indices.contains(idx) else { return "default" }
        let classes = (doc.deck.slides[idx].meta["class"] ?? "").split(separator: " ").map(String.init)
        if let tok = classes.first(where: { $0.hasPrefix("layout-") }) {
            return String(tok.dropFirst(7))
        }
        return "default"
    }

    private func presentComposerPanel(anchor: NSView, slideIndex: Int? = nil) {
        composerPopover?.performClose(nil)
        let idx = slideIndex ?? currentCursorSlideIndex()
        let text = textView.string
        guard let src = MarkdownPipeline.slideSource(idx, in: text) else { NSSound.beep(); return }
        var layout = currentSlideLayoutID(at: idx)
        if SlideLayoutRecipes.recipe(for: layout) == nil { layout = "default" }
        let model = SlideComposer.parse(source: src, recipeID: layout)
        let vc = SlideComposerViewController(document: model, overflow: overflowSlides.contains(idx), pickImage: { [weak self] completion in
            self?.pickImageForComposer(completion)
        }) { [weak self] updated in
            self?.applyComposerDocument(updated, slideIndex: idx)
        }
        composerController = vc
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = vc
        composerPopover = pop
        pop.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxY)
    }

    private func applyComposerDocument(_ doc: ComposerDocument, slideIndex: Int) {
        let newSource = SlideComposer.serialize(doc)
        let oldText = textView.string
        let newText = MarkdownPipeline.replaceSlide(slideIndex, with: newSource, in: oldText)
        if newText != oldText { applySlideMetaText(newText) }
        composerPopover?.performClose(nil)
        composerPopover = nil
        composerController = nil
    }

    private func pickImageForComposer(_ completion: @escaping (String) -> Void) {
        let panel = NSOpenPanel()
        panel.title = L10n.t("选择图片", "Choose Image")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.png, .jpeg, .image, .gif].compactMap { $0 }
        guard let window else { panel.begin { _ in }; return }
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK, let url = panel.url, let rel = self?.copyImageToAssets(url) else { return }
            completion(rel)
        }
    }

    private func setCurrentSlideScalar(key: String, value: String) {
        let idx = currentCursorSlideIndex()
        let text = textView.string
        let newText: String
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            newText = MarkdownPipeline.updateMuyanSlideField(slideIndex: idx, key: key, value: value.isEmpty ? nil : value, in: text)
        } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            newText = MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: key, value: value.isEmpty ? nil : value, in: text)
        } else if value.isEmpty {
            let legacyKey: String
            switch key {
            case "layout": legacyKey = "layout"
            case "transition": legacyKey = "data-transition"
            case "visibility": legacyKey = "data-visibility"
            case "paginate": legacyKey = "data-paginate"
            case "autoAnimate": legacyKey = "data-auto-animate"
            default: legacyKey = key
            }
            newText = MarkdownPipeline.updateSlideMeta(slideIndex: idx, updates: [legacyKey: nil], in: text)
        } else {
            insertOrUpdateMuyanDirective(key: key, value: value)
            return
        }
        applySlideMetaText(newText)
    }

    private func copyImageToAssets(_ url: URL) -> String? {
        guard let doc = AppModel.shared.document else { return nil }
        if url.path.hasPrefix(doc.folderURL.path + "/assets/") {
            return "assets/" + url.lastPathComponent
        }
        let fm = FileManager.default
        let assets = doc.folderURL.appendingPathComponent("assets", isDirectory: true)
        try? fm.createDirectory(at: assets, withIntermediateDirectories: true)
        let base = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        var name = url.lastPathComponent
        var dest = assets.appendingPathComponent(name)
        var i = 1
        while fm.fileExists(atPath: dest.path) {
            name = "\(base)-\(i).\(ext)"
            dest = assets.appendingPathComponent(name)
            i += 1
        }
        do { try fm.copyItem(at: url, to: dest) } catch { return nil }
        return "assets/" + name
    }

    private func presentImageBackgroundPicker() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("选择背景图片", "Choose Background Image")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.png, .jpeg, .image, .gif].compactMap { $0 }
        guard let window else { panel.begin { _ in }; return }
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK, let url = panel.url, let self else { return }
            guard let rel = self.copyImageToAssets(url) else { NSSound.beep(); return }
            let idx = self.currentCursorSlideIndex()
            let text = self.textView.string
            if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
                self.insertOrUpdateMuyanBackground(kind: "image:\(rel)")
            } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
                var t = MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: "backgroundImage", value: rel, in: text)
                t = MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: "backgroundSize", value: "cover", in: t)
                self.applySlideMetaText(t)
            } else {
                self.insertOrUpdateMuyanBackground(kind: "image:\(rel)")
            }
        }
    }

    private func setCurrentSlideBackgroundChoice(_ value: String) {
        let idx = currentCursorSlideIndex()
        let text = textView.string
        if value == "pick-image" {
            presentImageBackgroundPicker()
            return
        }
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            insertOrUpdateMuyanBackground(kind: value == "clear" ? "clear" : (value == "gradient" ? "gradient" : "color:\(value)"))
        } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            let newText = MarkdownPipeline.updateBlockYamlBackground(slideIndex: idx,
                colorHex: value == "clear" || value == "gradient" ? nil : value,
                gradient: value == "gradient" ? "linear-gradient(135deg, #0f172a, #1e3a8a)" : nil, in: text)
            applySlideMetaText(newText)
        } else if value == "clear" {
            let newText = MarkdownPipeline.updateSlideMeta(slideIndex: idx, updates: ["data-background": nil, "data-background-gradient": nil], in: text)
            applySlideMetaText(newText)
        } else if value == "gradient" {
            insertOrUpdateMuyanBackground(kind: "gradient")
        } else {
            insertOrUpdateMuyanBackground(kind: "color:\(value)")
        }
    }

    func debugSlideSettingsBarSummary() -> String {
        slideSettingsBar?.debugSummary() ?? "nil"
    }

    func debugSlideSettingsApply(layout: String?, background: String?, transition: String?, visibility: String?) {
        if let layout { setCurrentSlideScalar(key: "layout", value: layout) }
        if let background { setCurrentSlideBackgroundChoice(background) }
        if let transition { setCurrentSlideScalar(key: "transition", value: transition) }
        if let visibility { setCurrentSlideScalar(key: "visibility", value: visibility) }
    }

    private func scheduleThumbnailRender(deck: MarkdownDeck) {
        thumbWorkItem?.cancel()
        guard !isPDFMode, !deck.slides.isEmpty else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            SlideThumbnailService.shared.request(deck: deck) { [weak self] images in
                guard let self else { return }
                guard let current = AppModel.shared.document?.deck, current.slides.count == deck.slides.count else { return }
                self.slideThumbnails = images
                self.outlineTable?.reloadData()
                // Thumbnails arrive asynchronously; reloading rows must not
                // drop the current slide's sidebar selection.
                self.selectOutlineRow(self.currentCursorSlideIndex())
            }
        }
        thumbWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: work)
    }

    private func updateEditorDockInset() {
        let base: CGFloat = focusMode ? 28 : 14
        textView.textContainerInset = NSSize(width: textView.textContainerInset.width, height: base)
    }

    @objc private func editorScrollFrameChanged() {
        layoutEditorDock()
    }

    /// Manually position the floating dock over the editor column. Using
    /// frames keeps it completely independent of NSSplitView/Auto Layout
    /// sizing, so hiding the sidebar or switching modes can never shrink or
    /// pin the editor pane.
    private func layoutEditorDock() {
        guard let bar = slideSettingsBar, !bar.isHidden else { return }
        guard !isPDFMode, !presentationMode, editorMode == .edit || editorMode == .split else { return }
        let s = scrollView.frame
        guard s.width > 1 else { return }
        // Native inline toolbar row: full editor-column width, 38pt tall,
        // sitting immediately above the text pane (same flat chrome as the
        // surrounding window — no floating capsule or overlay).
        let hostH = bar.superview?.bounds.height ?? s.maxY
        bar.frame = NSRect(x: s.minX, y: hostH - 38, width: s.width, height: 38)
    }

    private func refreshSlideSettingsBar() {
        guard let bar = slideSettingsBar else { return }
        let shown = !isPDFMode && !presentationMode && (editorMode == .edit || editorMode == .split) && AppModel.shared.document != nil
        bar.setVisible(shown)
        if shown { layoutEditorDock() }
        updateEditorDockInset()
        guard shown, let doc = AppModel.shared.document else { return }
        let idx = currentCursorSlideIndex()
        guard doc.deck.slides.indices.contains(idx) else { return }
        let slide = doc.deck.slides[idx]
        let classes = (slide.meta["class"] ?? "").split(separator: " ").map(String.init)
        var layout = "default"
        if let tok = classes.first(where: { $0.hasPrefix("layout-") }) {
            layout = String(tok.dropFirst(7))
        }
        var bg = "clear"
        if classes.contains("muyan-has-gradient") { bg = "gradient" }
        else if let c = slide.meta["data-background-color"] ?? slide.meta["data-background"], c.hasPrefix("#") { bg = c.lowercased() }
        else if let im = slide.meta["data-background-image"] ?? (slide.meta["data-background"].flatMap { $0.hasPrefix("#") ? nil : $0 }), !im.isEmpty { bg = "pick-image" }
        let tr = slide.meta["data-transition"] ?? ""
        let vis = slide.meta["data-visibility"] ?? "normal"
        let paginate = slide.meta["data-paginate"] ?? ""
        let autoAnimate = slide.meta["data-auto-animate"] != nil ? "true" : "false"
        let listMode = currentSlideListMode(at: idx)
        bar.update(layout: layout, background: bg, transition: tr, visibility: vis,
                   paginate: paginate, listMode: listMode, autoAnimate: autoAnimate,
                   canMoveUp: idx > 0, canMoveDown: idx < doc.deck.slides.count - 1,
                   slideCount: doc.deck.slides.count)
    }

    private func currentSlideListMode(at idx: Int) -> String {
        let src = MarkdownPipeline.slideSource(idx, in: textView.string) ?? ""
        for line in src.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            guard t.hasPrefix("list:") else { continue }
            let v = t.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if v == "steps" || v == "normal" { return v }
        }
        return "normal"
    }

    private func layoutHealthStatus(at idx: Int) -> String {
        guard AppModel.shared.document != nil,
              let src = MarkdownPipeline.slideSource(idx, in: textView.string) else { return "" }
        var layout = currentSlideLayoutID(at: idx)
        if SlideLayoutRecipes.recipe(for: layout) == nil { layout = "default" }
        let doc = SlideComposer.parse(source: src, recipeID: layout)
        let issues = SlideLayoutHealth.issues(document: doc, overflow: overflowSlides.contains(idx))
        guard let first = issues.first else { return "" }
        if first.severity == .warning { return L10n.t("排版提示：", "Layout: ") + first.text }
        return ""
    }

    private func applySlideMetaText(_ newText: String) {
        guard newText != textView.string else { return }
        applyTextReplacementPreservingCaret(newText)
        renderToPreview()
    }

    @objc private func slashSetSlideTransition(_ sender: NSMenuItem) {
        let id = (sender.representedObject as? String) ?? ""
        let idx = currentCursorSlideIndex()
        let text = textView.string
        let newText: String
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            newText = MarkdownPipeline.updateMuyanSlideField(slideIndex: idx, key: "transition", value: id.isEmpty ? nil : id, in: text)
        } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            newText = MarkdownPipeline.updateBlockYamlField(slideIndex: idx, key: "transition", value: id.isEmpty ? nil : id, in: text)
        } else {
            newText = MarkdownPipeline.updateSlideMeta(slideIndex: idx, updates: ["data-transition": id.isEmpty ? nil : id], in: text)
        }
        applySlideMetaText(newText)
    }

    @objc private func slashSetSlideBackground(_ sender: NSMenuItem) {
        let hex = (sender.representedObject as? String) ?? ""
        let idx = currentCursorSlideIndex()
        let text = textView.string
        let newText: String
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            newText = MarkdownPipeline.updateMuyanSlideBackground(slideIndex: idx, colorHex: hex.isEmpty ? nil : hex, gradient: nil, in: text)
        } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            newText = MarkdownPipeline.updateBlockYamlBackground(slideIndex: idx, colorHex: hex.isEmpty ? nil : hex, gradient: nil, in: text)
        } else {
            newText = MarkdownPipeline.updateSlideMeta(
                slideIndex: idx,
                updates: ["data-background": hex.isEmpty ? nil : hex, "data-background-gradient": nil],
                in: text)
        }
        applySlideMetaText(newText)
    }

    @objc private func slashSetSlideGradient(_ sender: NSMenuItem) {
        let value = (sender.representedObject as? String) ?? ""
        let idx = currentCursorSlideIndex()
        let text = textView.string
        let newText: String
        if MarkdownPipeline.slideHasMuyanBlock(idx, in: text) {
            newText = MarkdownPipeline.updateMuyanSlideBackground(slideIndex: idx, colorHex: nil, gradient: value.isEmpty ? nil : value, in: text)
        } else if MarkdownPipeline.slideHasBlockYaml(idx, in: text) {
            newText = MarkdownPipeline.updateBlockYamlBackground(slideIndex: idx, colorHex: nil, gradient: value.isEmpty ? nil : value, in: text)
        } else {
            newText = MarkdownPipeline.updateSlideMeta(
                slideIndex: idx,
                updates: ["data-background": nil, "data-background-gradient": value.isEmpty ? nil : value],
                in: text)
        }
        applySlideMetaText(newText)
    }

    // MARK: - per-slide transition / background

    @objc private func outlineContextPageAction(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String,
              let table = outlineTable else { return }
        let row = table.clickedRow >= 0 ? table.clickedRow : table.selectedRow
        guard outlineItems.indices.contains(row) else { return }
        if isPDFMode { NSSound.beep(); return }
        let off = outlineItems[row].offset
        textView.setSelectedRange(NSRange(location: off, length: 0))
        performPageAction(id)
    }

    @objc private func outlineContextSlideSettings(_ sender: Any?) {
        let clicked = outlineTable?.clickedRow ?? -1
        let row = clicked >= 0 ? clicked : (outlineTable?.selectedRow ?? -1)
        guard outlineItems.indices.contains(row) else { return }
        showSlideSettings(for: row)
    }

    func setLaser(_ on: Bool) {
        preview.setLaser(on)
        hud?.setLaserActive(on)
    }

    func laserAt(_ x: Double, _ y: Double, _ on: Bool) { preview.laserAt(x, y, on) }

    func setLaserStyle(_ style: String, customJSON: String = "{}") {
        preview.setLaserStyle(style, customJSON: customJSON)
    }

    func toggleCrossfadeSetting() {
        let on = !SettingsStore.crossfade
        SettingsStore.crossfade = on
        renderToPreview()
    }

    func setInk(_ on: Bool) {
        preview.setInk(on)
        hud?.setInkActive(on)
    }

    /// Clear strokes on the preview and let the preview tell the audience.
    func clearInkAll() {
        preview.clearInk(broadcast: true)
        hud?.setInkActive(false)
    }

    func undoInk() {
        preview.undoInk(broadcast: true)
    }

    func redoInk() {
        preview.redoInk(broadcast: true)
    }

    func setInkStyle(color: String?, width: Double?, brush: String?) {
        let effectiveBrush = brush ?? AppModel.shared.inkBrush
        preview.setInkStyle(color: color ?? AppModel.shared.inkColor,
                            width: width ?? AppModel.shared.inkWidth,
                            brush: effectiveBrush)
        hud?.setInkBrush(effectiveBrush)
    }

    func clearPageInk() {
        preview.clearPageInk(broadcast: true)
    }

    func resetInkSilently() {
        preview.resetInkSilently()
    }

    func applyInkMap(_ json: String) {
        preview.setInkMap(json)
    }

    func inkMapJSON(_ completion: @escaping (String) -> Void) {
        preview.inkMapJSON(completion)
    }

    func inkMapJSONSync() -> String? {
        var out: String?
        let sem = DispatchSemaphore(value: 0)
        inkMapJSON { json in out = json; sem.signal() }
        _ = sem.wait(timeout: .now() + 1.5)
        return out
    }

    /// Snapshot the preview pane (current page, annotations included) to PNG.
    func snapshotPNG(to url: URL, completion: @escaping (Bool) -> Void) {
        preview.takeSnapshot(with: nil) { image, _ in
            MainActor.assumeIsolated {
                guard let image, let tiff = image.tiffRepresentation,
                      let rep = NSBitmapImageRep(data: tiff),
                      let png = rep.representation(using: .png, properties: [:]) else {
                    completion(false); return
                }
                do {
                    try png.write(to: url)
                    completion(true)
                } catch {
                    completion(false)
                }
            }
        }
    }

    func searchableMarkdownText() -> String { textView.string }
    func jumpToPreviewSlideFromSearch(_ index: Int) {
        previewSlideIndex = index
        preview.goToSlide(index)
    }

    func openSlideSearch() {
        let js = """
        (function(){
          var p = (window.Reveal && Reveal.getPlugin) ? Reveal.getPlugin('search') : null;
          if (p && p.open) { p.open(); return; }
          document.dispatchEvent(new KeyboardEvent('keydown', { key: 'F', ctrlKey: true, shiftKey: true, bubbles: true }));
        })();
        """
        preview.evaluateJavaScript(js, completionHandler: nil)
    }

    func toggleOverviewPresentation() {
        preview.evaluateJavaScript("window.Reveal && Reveal.toggleOverview()", completionHandler: nil)
    }

    func deckConfigString(_ key: String, default def: String = "") -> String {
        guard let v = AppModel.shared.document?.deck.config[key]?.value else { return def }
        if let s = v as? String { return s }
        if let b = v as? Bool { return b ? "true" : "false" }
        if let i = v as? Int { return String(i) }
        if let d = v as? Double { return String(d) }
        return "\(v)"
    }

    func applyDeckConfig(_ updates: [String: String]) {
        guard !isPDFMode else { return }
        let newText = MarkdownPipeline.updateDeckConfig(in: textView.string, updates: updates)
        guard newText != textView.string else { return }
        applyTextReplacementPreservingCaret(newText)
        renderToPreview()
        refreshDeckSettingsCard()
    }

    func applyStylePreset(_ id: String) {
        guard !isPDFMode else { return }
        let newText = StylePresets.apply(id, to: textView.string)
        guard newText != textView.string else { return }
        applyTextReplacementPreservingCaret(newText)
        renderToPreview()
        refreshDeckSettingsCard()
    }

    // MARK: - compact deck settings card

    func toggleDeckSettingsCard(anchor: NSView) {
        if let pop = deckSettingsPopover, pop.isShown {
            closeDeckSettingsCard()
        } else {
            showDeckSettingsCard(anchor: anchor)
        }
    }

    func showDeckSettingsCard(anchor: NSView) {
        closeDeckSettingsCard()
        let card = DeckSettingsCard()
        card.onStylePreset = { [weak self] id in self?.applyStylePreset(id) }
        card.onTheme = { [weak self] v in self?.applyDeckConfig(["theme": v]) }
        card.onAspect = { [weak self] v in
            switch v {
            case "4:3": self?.applyDeckConfig(["width": "1024", "height": "768"])
            case "9:16": self?.applyDeckConfig(["width": "720", "height": "1280"])
            default: self?.applyDeckConfig(["width": "1280", "height": "720"])
            }
        }
        card.onTransition = { [weak self] v in self?.applyDeckConfig(["transition": v]) }
        card.onSlideNumber = { [weak self] v in
            self?.applyDeckConfig(["slideNumber": v == "false" ? "" : v])
        }
        card.onAutoSlide = { [weak self] v in self?.applyDeckConfig(["autoSlide": v]) }
        card.onMoreSettings = { [weak self] in
            self?.closeDeckSettingsCard()
            AppModel.shared.showPresentationSettings()
        }
        card.onDone = { [weak self] in self?.closeDeckSettingsCard() }
        deckSettingsCard = card
        refreshDeckSettingsCard()

        let vc = NSViewController()
        vc.view = card
        let pop = NSPopover()
        pop.behavior = .transient
        pop.animates = true
        pop.contentViewController = vc
        pop.contentSize = NSSize(width: 360, height: 300)
        pop.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .maxY)
        deckSettingsPopover = pop
    }

    private func closeDeckSettingsCard() {
        deckSettingsPopover?.close()
        deckSettingsPopover = nil
        deckSettingsCard = nil
    }

    private func currentDeckAspectPreset() -> String {
        let w = deckConfigString("width", default: "1280")
        let h = deckConfigString("height", default: "720")
        switch (w, h) {
        case ("1024", "768"): return "4:3"
        case ("720", "1280"): return "9:16"
        case ("1280", "720"): return "16:9"
        default:
            let ratio = (Double(w) ?? 1280) / max(Double(h) ?? 720, 1)
            return Self.aspectLabel(ratio)
        }
    }

    /// Sync the card's dropdowns from the current document frontmatter.
    private func refreshDeckSettingsCard() {
        guard let card = deckSettingsCard else { return }
        let theme = deckConfigString("theme", default: SettingsStore.defaultTheme).lowercased()
        let transition = deckConfigString("transition", default: SettingsStore.defaultTransition)
        var slideNumber = deckConfigString("slideNumber", default: SettingsStore.defaultSlideNumber)
        if slideNumber == "true" { slideNumber = "c/t" }
        if slideNumber.isEmpty { slideNumber = "false" }
        let autoSlide = deckConfigString("autoSlide", default: "0")
        card.update(theme: theme, aspect: currentDeckAspectPreset(),
                    transition: transition, slideNumber: slideNumber, autoSlide: autoSlide)
    }

    func debugShowDeckSettingsCard() {
        guard let bar = slideSettingsBar else { return }
        showDeckSettingsCard(anchor: bar.deckSettingsAnchorView)
    }

    func debugDeckSettingsCardShown() -> Bool {
        deckSettingsPopover?.isShown ?? false
    }

    func debugDeckSettingsCardSummary() -> String {
        deckSettingsCard?.debugSummary() ?? "nil"
    }

    func debugDeckSettingsCardApply(theme: String?, aspect: String?, transition: String?,
                                    slideNumber: String?, autoSlide: String?) {
        deckSettingsCard?.debugSelect(theme: theme, aspect: aspect, transition: transition,
                                      slideNumber: slideNumber, autoSlide: autoSlide)
    }

    /// Global auto-advance (frontmatter autoSlide). 0 turns it off.
    func setDeckAutoSlide(seconds: Int) {
        let newText = MarkdownPipeline.updateDeckConfig(in: textView.string,
                                                        updates: ["autoSlide": String(seconds)])
        guard newText != textView.string else { return }
        applyTextReplacementPreservingCaret(newText)
        renderToPreview()
    }

    /// Audience blackout: keep the presenter preview visible, only lock its
    /// navigation and reflect the state on the HUD button.
    func setBlackout(_ on: Bool) {
        preview.setNavLock(on)
        hud?.setBlackoutActive(on)
        syncTopBarStates()
    }

    func setWhiteout(_ on: Bool) {
        preview.setNavLock(on)
        hud?.setWhiteoutActive(on)
        syncTopBarStates()
    }

    func setWhiteCanvas(_ on: Bool) {
        preview.setWhiteCanvas(on)
        hud?.setWhiteCanvasActive(on)
    }

    /// Wrap the current selection in a fragment span with the chosen effect.
    /// Wrap one source line's content (keeping list markers, blockquotes and
    /// heading hashes outside the fragment span so markdown stays valid).
    private static func wrapFragmentLine(_ line: String, open: String, close: String) -> String {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed == "---" { return line }
        let ns = line as NSString
        let pattern = #"^(\s*(?:>\s*)*(?:(?:[-*+]|\d+[.)])\s+|#{1,6}\s+)?)(.*)$"#
        guard let re = try? NSRegularExpression(pattern: pattern),
              let m = re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 2 else { return line }
        let lead = ns.substring(with: m.range(at: 1))
        let content = ns.substring(with: m.range(at: 2))
        if content.trimmingCharacters(in: .whitespaces).isEmpty { return line }
        return lead + open + content + close
    }

    func fragmentSelection(effect: String, fragmentIndex: Int? = nil) {
        let ns = textView.string as NSString
        let range = textView.selectedRange()
        guard range.length > 0, range.location + range.length <= ns.length else { return }
        let selected = ns.substring(with: range)
        let cls = effect.isEmpty ? "fragment" : "fragment \(effect)"
        let idxAttr = fragmentIndex.map { " data-fragment-index=\"\($0)\"" } ?? ""
        let prefix = "<span class=\"\(cls)\"\(idxAttr)>"
        let suffix = "</span>"
        let lines = selected.components(separatedBy: "\n")
        let blockLike = selected.contains("\n") || lines.first.map(Self.lineStartsWithBlockMarker) == true
        let replacement: String
        if blockLike {
            // Multi-line or whole-line selections: wrap each line separately
            // and keep Markdown markers/list syntax outside the span.
            replacement = lines.map { Self.wrapFragmentLine($0, open: prefix, close: suffix) }
                .joined(separator: "\n")
        } else {
            replacement = prefix + selected + suffix
        }
        let newText = ns.replacingCharacters(in: range, with: replacement)
        applyTextReplacement(newText)
        if blockLike {
            textView.setSelectedRange(NSRange(location: range.location, length: (replacement as NSString).length))
        } else {
            textView.setSelectedRange(NSRange(location: range.location + (prefix as NSString).length,
                                              length: (selected as NSString).length))
        }
        updateSelectionBar()
    }

    private static func lineStartsWithBlockMarker(_ line: String) -> Bool {
        let ns = line as NSString
        guard let re = try? NSRegularExpression(pattern: #"^(\s*(?:>\s*)*(?:[-*+]|\d+[.)])\s+|\s*#{1,6}\s+)"#) else { return false }
        return re.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) != nil
    }

    func isEditorFocused() -> Bool { window?.firstResponder === textView }

    /// Any text input (Markdown editor, HUD notes field, search field, sheet)
    /// owns the keyboard; plain-letter shortcuts must stay off.
    func isTextInputActive() -> Bool {
        if window?.attachedSheet != nil { return true }
        guard let fr = window?.firstResponder else { return false }
        if fr is NSTextView { return true }
        if fr is NSTextField { return true }
        return false
    }

    func setFreezeUI(_ on: Bool) { hud?.setFreezeState(on); syncTopBarStates() }
    func updateBreakUI(active: Bool, remaining: Int?) { hud?.setBreakState(active: active, remaining: remaining); syncTopBarStates() }

    private func syncTopBarStates() {
        presentTopBar?.setStates(freeze: AppModel.shared.isAudienceFrozen,
                                 blackout: AppModel.shared.isBlackedOut,
                                 whiteout: AppModel.shared.isWhitedOut,
                                 breakRemaining: AppModel.shared.breakActive ? AppModel.shared.breakRemaining : nil)
        presentTopBar?.setAudienceWindow(visible: AppModel.shared.audienceWindow?.window?.isVisible ?? false,
                                         movable: AppModel.shared.audienceWindow?.canMoveBetweenDesktops ?? false)
    }

    func debugTopBarInfo() -> String { presentTopBar?.debugInfo() ?? "none" }
    func debugHUDBottomRectsForProbe() -> String { "notesH=\(Int(hud?.notesHeightForProbe ?? 0))" }
    func debugTopBarCurtainTitles() -> String { presentTopBar?.debugCurtainTitles() ?? "none" }

    func debugHUDTools() -> String { hud?.debugToolSummary() ?? "no-hud" }

    func debugHUDNextView(_ completion: @escaping (String) -> Void) {
        guard let hud else { completion("no-hud"); return }
        hud.debugNextView(completion)
    }

    var currentHUDFragmentVisible: Int { hud?.currentFragmentVisibleForRemote ?? 0 }
    func debugHUDLayout() -> String { hud?.debugLayoutPresetInfo ?? "no-hud" }
    func debugCycleHUDLayout() { hud?.debugCycleHUDLayout() }
    func debugTimerState() -> String { hud?.debugTimerState() ?? "no-hud" }
    func debugTimerButtonsInfo() -> String { hud?.debugTimerButtonsInfo() ?? "no-hud" }
    func debugPauseTimer() { hud?.debugTogglePause() }
    func debugResetTimer() { hud?.debugResetTimer() }
    func debugSetTimerTarget(_ sec: Int) { hud?.debugSetTimerTarget(sec) }
    func debugSetTimerMode(_ mode: String) { hud?.debugSetTimerMode(mode) }
    func debugNextEndInfo() -> String { hud?.debugNextEndInfo() ?? "no-hud" }

    /// Advance one step during a talk: next fragment first, then next slide.
    var currentPreviewSlideIndex: Int { previewSlideIndex }
    var presentationTotal: Int { max(1, lastSlideCount) }
    var slideCountForExport: Int { max(1, lastSlideCount) }
    var currentDocumentIsPDF: Bool { AppModel.shared.document?.isPDF ?? false }
    func presentExportCenter() { ExportCenterController.shared.present(for: self) }
    var isLANShareActive: Bool { lanShareServer != nil }
    func presentShareCenter() { ShareCenterController.shared.present(for: self) }
    var currentHUDNotes: String { hud?.currentNotesText ?? "" }
    var currentHUDEmbeddedNotes: String { hud?.currentEmbeddedNotesText ?? "" }
    var currentTimerElapsed: Int { hud?.timerElapsedSeconds ?? 0 }
    var currentTimerRunning: Bool { hud?.timerIsRunning ?? false }
    var currentTimerMode: String { hud?.timerModeName ?? "stopwatch" }
    var currentTimerTarget: Int { hud?.timerTargetSeconds ?? 0 }
    func configureTimerFromRemote(minutes: Int) { hud?.configureTimer(minutes: minutes) }
    func toggleTimerPauseFromRemote() { hud?.toggleTimerPauseFromRemote() }

    /// PDF recompiled on disk: rebuild preview/audience keeping the current page.
    func reloadPDFDeck(keeping page: Int) {
        guard isPDFMode, let doc = AppModel.shared.document else { return }
        let clamped = min(max(0, page), max(0, doc.deck.slides.count - 1))
        previewSlideIndex = clamped
        if presentationMode {
            let emb = doc.isPDF ? (doc.pdfDeck?.auxiliaryNotes(at: clamped) ?? "") : ""
            hud?.update(deck: doc.deck, index: clamped, forceNotes: false, embeddedNote: emb)
        }
        jumpOverride = clamped
        renderToPreview()
        preview.goToSlide(clamped)
        pdfNavigator?.refresh()
        if presentationMode {
            AppModel.shared.presenterMoved(to: clamped)
        }
    }

    func togglePDFThumbnails() {
        guard isPDFMode else { return }
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.toggle()
    }

    func showPDFThumbnails() {
        guard isPDFMode else { return }
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.show()
    }

    func debugPDFThumbsInfo() -> String { pdfNavigator?.debugInfo ?? "none" }
    func debugHUDInkInfo() -> String { hud?.debugInkBarInfo() ?? "none" }
    func debugOverflowInfo(_ completion: @escaping (String) -> Void) {
        let js = """
        (function(){
          if (!window.Reveal) return 'no-reveal';
          var slides = Reveal.getSlides ? Reveal.getSlides() : [];
          var out = [];
          for (var i=0;i<slides.length;i++) {
            var sec=slides[i]; var r=sec.getBoundingClientRect();
            var maxB=r.top, maxR=r.left;
            var kids=sec.querySelectorAll(':scope > *');
            for (var j=0;j<kids.length;j++){ var er=kids[j].getBoundingClientRect(); if(er.bottom>maxB)maxB=er.bottom; if(er.right>maxR)maxR=er.right; }
            out.push({i:i, sec:[Math.round(r.left),Math.round(r.top),Math.round(r.width),Math.round(r.height)], maxB:Math.round(maxB), maxR:Math.round(maxR), sh:sec.scrollHeight, ch:sec.clientHeight, kids:kids.length});
          }
          return JSON.stringify(out);
        })()
        """
        preview.evaluateJavaScript(js) { r, _ in completion((r as? String) ?? "nil") }
    }
    func debugMarpDeckInfo() -> String {
        guard let deck = AppModel.shared.document?.deck else { return "no-deck" }
        let theme = (deck.config["theme"]?.value as? String) ?? "-"
        let nums = (deck.config["slideNumber"]?.value as? String) ?? "\(deck.config["slideNumber"]?.value ?? "-")"
        let m0 = deck.slides.first?.meta ?? [:]
        let hasH = deck.slides.first?.html.contains("marp-header") ?? false
        let scoped = deck.slides.contains { ($0.meta["class"] ?? "").contains("marp-scope-") }
        return "slides=\(deck.slides.count) theme=\(theme) slideNumber=\(nums) meta0=\(m0) header=\(hasH) scoped=\(scoped) overflow=\(overflowSlides.sorted())"
    }
    func debugPDFPresentSidebar() -> String {
        "leftHidden=\(leftPane?.isHidden ?? true) previewHidden=\(previewPane?.isHidden ?? true) sideHidden=\(sideView?.isHidden ?? true) outlineHidden=\(outlineScroll?.isHidden ?? true) outlineW=\(Int(outlineWidth?.constant ?? -1)) rows=\(outlineItems.count) splitX=\(Int(splitView.subviews.first?.frame.width ?? -1)) preview=\(Int(preview.frame.width))x\(Int(preview.frame.height))"
    }
    func debugCompletionInfo() -> String { debugCompletionSnapshot() }
    func debugCompletionAccept() { completionPopup.acceptSelected() }
    func debugMarkedTextSafety() -> String {
        window?.makeFirstResponder(textView)
        textView.setSelectedRange(NSRange(location: 0, length: 0))
        textView.setMarkedText("ni", selectedRange: NSRange(location: 2, length: 0),
                               replacementRange: NSRange(location: NSNotFound, length: 0))
        let before = textView.hasMarkedText()
        MarkdownHighlighter.apply(to: textView)
        let after = textView.hasMarkedText()
        textView.unmarkText()
        return "before=\(before) after=\(after)"
    }
    func debugCompletionAppearance() -> String { completionPopup.debugAppearanceInfo() }
    func debugSetCaretForTest(_ offset: Int) {
        let len = (textView.string as NSString).length
        textView.setSelectedRange(NSRange(location: min(max(0, offset), len), length: 0))
        window?.makeFirstResponder(textView)
    }
    func debugTextForTest() -> String { textView.string }
    func debugEditingFreezeInfo() -> String {
        "frozen=\(AppModel.shared.isAudienceFrozen) auto=\(AppModel.shared.isAudienceFrozenAuto) dirty=\(isDirty) pendingDeck=\(AppModel.shared.hasPendingDeckWhileFrozen)"
    }
    func debugPresentationSplitInfo() -> String {
        "vertical=\(presentationVerticalActive) isVertical=\(splitView.isVertical) sub0=\(splitView.subviews.first === previewPane ? "preview" : (splitView.subviews.first === leftPane ? "editor" : "?")) split=\(Int(splitView.bounds.width))x\(Int(splitView.bounds.height)) pos0=\(Int(splitView.subviews.first?.frame.height ?? 0))/w=\(Int(splitView.subviews.first?.frame.width ?? 0)) hudHostRoot=\(hud?.superview === window?.contentView) sideHidden=\(sideView?.isHidden ?? true) sideSupRoot=\(sideView?.superview === window?.contentView) sideFrame=\(Int(sideView?.frame.width ?? 0))x\(Int(sideView?.frame.height ?? 0)) preview=\(Int(preview.frame.width))x\(Int(preview.frame.height)) hud=\(Int(hud?.frame.width ?? 0))x\(Int(hud?.frame.height ?? 0))"
    }
    func debugSimulateNotesMouseExit() { hud?.debugSimulateNotesMouseExit() }
    func debugFocusInfo() -> String {
        let fr = window?.firstResponder
        return "fr=\(fr.map { String(describing: type(of: $0)) } ?? "nil") textInput=\(isTextInputActive()) notesEditing=\(hud?.debugNotesIsFirstResponder ?? false) previewFR=\(fr === preview)"
    }
    func debugHUDBottomRects() -> String { hud?.debugBottomRects() ?? "none" }
    func debugHUDScreenRect() -> String {
        guard let hud, let win = window else { return "none" }
        let inWin = hud.convert(hud.bounds, to: nil)
        let scr = win.convertToScreen(inWin)
        return "x=\(Int(scr.minX)) yBottom=\(Int(scr.minY)) w=\(Int(scr.width)) h=\(Int(scr.height))"
    }
    func debugHUDLayoutInfo() -> String {
        let hostH = previewPane?.bounds.height ?? 0
        return "win=\(Int(window?.frame.width ?? 0))x\(Int(window?.frame.height ?? 0)) hostH=\(Int(hostH)) hudW=\(Int(hudWidthConstraint?.constant ?? -1)) " + (hud?.debugLayoutInfo() ?? "none")
    }
    func debugPDFNavGrid(_ on: Bool) -> String {
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.show()
        return pdfNavigator?.debugSetGridMode(on) ?? "none"
    }
    func debugPDFNavPageQuery(_ text: String) -> String {
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.show()
        return pdfNavigator?.debugJumpPageQuery(text) ?? "none"
    }
    func debugPDFNavSubmitPage(_ text: String) -> String {
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.show()
        return pdfNavigator?.debugSubmitPageQuery(text) ?? "none"
    }

    func showPDFSearch() {
        guard isPDFMode else { return }
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.showSearch()
    }

    func debugPDFSearch(_ query: String) -> String {
        guard isPDFMode else { return "not-pdf" }
        if pdfNavigator == nil { pdfNavigator = PDFNavigatorController(editor: self) }
        pdfNavigator?.show()
        return pdfNavigator?.debugSearch(query) ?? "none"
    }

    func debugPDFSearchNextHit() { pdfNavigator?.debugNextHit() }

    @objc private func zoomInAction() { AppModel.shared.zoomPDF(by: 0.25) }
    @objc private func zoomOutAction() { AppModel.shared.zoomPDF(by: -0.25) }
    @objc private func zoomResetAction() { AppModel.shared.setPDFZoom(scale: 1, panX: 0, panY: 0) }

    func setPDFZoom(_ scale: CGFloat, panX: CGFloat, panY: CGFloat) {
        preview.setPDFZoom(scale, panX: panX, panY: panY)
    }

    func updatePDFZoomUI(_ scale: CGFloat) {
        zoomLabel?.stringValue = "\(Int((scale * 100).rounded()))%"
    }

    func debugZoomUI() -> String { "label=\(zoomLabel?.stringValue ?? "")" }

    func setSearchHighlights(_ rects: [CGRect]) { preview.setSearchHighlights(rects) }
    func clearSearchHighlights() { preview.clearSearchHighlights() }
    func clearPDFSearchHighlights() { AppModel.shared.clearPDFSearchHighlights() }

    func jumpToPDFSearchHit(pageIndex: Int, range: NSRange) {
        jumpPresentationToPage(pageIndex)
        let rects = AppModel.shared.document?.pdfDeck?.highlightRects(forPage: pageIndex, range: range) ?? []
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
            guard let self, AppModel.shared.document?.isPDF == true,
                  self.previewSlideIndex == pageIndex else { return }
            AppModel.shared.broadcastSearchHighlights(rects)
        }
    }

    func jumpPresentationToPage(_ index: Int) {
        if presentationMode {
            preview.evaluateJavaScript("Reveal.slide(\(index))", completionHandler: nil)
        } else {
            jumpToSlide(index)
        }
    }

    func goToPresentationIndex(_ index: Int) {
        guard presentationMode else { return }
        preview.evaluateJavaScript("Reveal.slide(\(index))", completionHandler: nil)
    }

    func debugHUDNotesEditable() -> Bool { hud?.debugNotesEditable ?? false }

    func debugHUDNotesText() -> String { hud?.debugNotesString ?? "" }
    func debugHUDEmbeddedNotes() -> String { hud?.debugEmbeddedNotes ?? "" }
    func debugAudienceHUDTitle() -> String { hud?.debugAudienceTitle ?? "" }
    func debugPreviewInfo() -> String { previewInfo?.stringValue ?? "" }
    func debugHUDControlInfo() -> String { hud?.debugControlInfo() ?? "no-hud" }
    func debugFocusHUDNotes() -> Bool {
        hud?.debugFocusNotes()
        return isTextInputActive()
    }
    func debugClickAudienceHUD() { hud?.debugClickAudience() }
    func debugSimulateFocusNotes() { _ = debugFocusHUDNotes() }

    func refreshPDFHUDForDebug() {
        guard let doc = AppModel.shared.document, let hud else { return }
        let emb = doc.isPDF ? (doc.pdfDeck?.auxiliaryNotes(at: hud.index) ?? "") : ""
        hud.update(deck: doc.deck, index: hud.index, forceNotes: true, embeddedNote: emb)
    }
    func debugHUDPageJumpVisible() -> Bool { hud?.debugPageJumpVisible ?? false }

    func debugPDFOutlineInfo() -> String {
        let sel = outlineTable?.selectedRow ?? -1
        let pages = pdfOutlinePages.map(String.init).joined(separator: ",")
        return "leftHidden=\(leftPane?.isHidden ?? true) outlineHidden=\(outlineScroll?.isHidden ?? true) scrollHidden=\(scrollView.isHidden) rows=\(outlineItems.count) pages=[\(pages)] selected=\(sel) splitX=\(Int(splitView.arrangedSubviews.first?.frame.width ?? 0))"
    }

    func debugMDPreviewState() -> String {
        "mode=\(editorMode.rawValue) leftHidden=\(leftPane?.isHidden ?? true) previewHidden=\(previewPane?.isHidden ?? true) scrollHidden=\(scrollView.isHidden) frontHidden=\(frontBar?.isHidden ?? true) sideHidden=\(sideView?.isHidden ?? true) outlineHidden=\(outlineScroll?.isHidden ?? true) deckHidden=\(deckScroll?.isHidden ?? true) outlineRows=\(outlineItems.count) splitX=\(Int(splitView.bounds.width > 0 ? splitView.arrangedSubviews.first?.frame.width ?? 0 : 0))"
    }

    func debugPDFUIState() -> String {
        "modeHidden=\(modeControl?.isHidden ?? true) quickHidden=\(quickButton?.isHidden ?? true) appearanceHidden=\(appearanceButton?.isHidden ?? true) pdfThumbHidden=\(pdfThumbButton?.isHidden ?? true) leftHidden=\(leftPane?.isHidden ?? true)"
    }

    func debugHeaderLayout() -> String {
        let tbVisible = window?.toolbar?.isVisible ?? false
        guard let bar = headerBar else { return "toolbarVisible=\(tbVisible) no-header" }
        let items: [String] = bar.subviews.compactMap { v in
            var label = ""
            if let b = v as? NSButton { label = b.title }
            else if let t = v as? NSTextField { label = t.stringValue }
            else if let seg = v as? NSSegmentedControl { label = "SEG" + seg.selectedSegment.description }
            if label.isEmpty { return nil }
            let f = v.convert(v.bounds, to: bar)
            return "\(label)@\(Int(f.minX)),\(Int(f.minY)),\(Int(f.width))x\(Int(f.height))"
        }
        return "toolbarVisible=\(tbVisible) barSize=\(Int(bar.bounds.width))x\(Int(bar.bounds.height)) | " + items.joined(separator: " | ")
    }

    func debugPDFChrome() -> String {
        let lp = leftPane.map { "\(Int($0.frame.width))x\(Int($0.frame.height)) hidden=\($0.isHidden)" } ?? "nil"
        let pp = previewPane.map { "\(Int($0.frame.width))x\(Int($0.frame.height)) hidden=\($0.isHidden)" } ?? "nil"
        return "pdf=\(isPDFMode) preview=[\(previewInfo?.stringValue ?? "")] status=[\(statusLabel.stringValue)] pill=[\(savedPillLabel?.stringValue ?? "")] toolbar=\(window?.toolbar?.isVisible ?? false) index=\(previewSlideIndex) leftPane=\(lp) previewPane=\(pp)"
    }

    func retreatPresentation() {
        guard presentationMode, !AppModel.shared.isBlackedOut else { return }
        preview.evaluateJavaScript("Reveal.prev()", completionHandler: nil)
    }

    func presentationJump(first: Bool) {
        guard presentationMode, !AppModel.shared.isBlackedOut else { return }
        let js = first ? "Reveal.slide(0)" : "Reveal.slide(Reveal.getHorizontalSlides().length - 1)"
        preview.evaluateJavaScript(js, completionHandler: nil)
    }

    func advancePresentation() {
        guard presentationMode, !AppModel.shared.isBlackedOut else { return }
        preview.evaluateJavaScript("Reveal.next()", completionHandler: nil)
    }

    @objc func showCurrentSlideSettings() {
        showSlideSettings(for: currentCursorSlideIndex())
    }

    private func color(fromHex hex: String) -> NSColor? {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        return NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255.0,
                       green: CGFloat((v >> 8) & 0xff) / 255.0,
                       blue: CGFloat(v & 0xff) / 255.0, alpha: 1)
    }

    private func hexString(from color: NSColor) -> String {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        return String(format: "#%02x%02x%02x",
                      Int(round(rgb.redComponent * 255)),
                      Int(round(rgb.greenComponent * 255)),
                      Int(round(rgb.blueComponent * 255)))
    }

    /// Sheet to pick a per-slide transition and background color. Writes
    /// Reveal attributes via `<!-- .slide: ... -->` at the top of the slide.
    func showSlideSettings(for index: Int) {
        guard let window else { return }
        let deck = MarkdownPipeline.render(text: textView.string)
        guard deck.slides.indices.contains(index) else { return }
        let meta = deck.slides[index].meta
        if presentationMode {
            // Sheets over the integrated presenter view are awkward; use a
            // non-blocking alert window instead when a talk is running.
        }

        let presets: [(String, String)] = [
            (L10n.t("深蓝", "Navy"), "#0f172a"),
            (L10n.t("纯黑", "Black"), "#111111"),
            (L10n.t("纯白", "White"), "#ffffff"),
            (L10n.t("浅灰", "Light Gray"), "#f3f4f6"),
            (L10n.t("暗红", "Dark Red"), "#7f1d1d"),
            (L10n.t("墨绿", "Dark Green"), "#064e3b"),
            (L10n.t("紫色", "Purple"), "#4c1d95"),
        ]
        let customIndex = 1

        let transPopup = NSPopUpButton(frame: NSRect(x: 120, y: 126, width: 220, height: 26))
        transPopup.addItem(withTitle: L10n.t("跟随全局", "Follow deck setting"))
        for t in DeckTemplates.transitions { transPopup.addItem(withTitle: t.title) }
        if let cur = meta["data-transition"],
           let ti = DeckTemplates.transitions.firstIndex(where: { $0.id == cur }) {
            transPopup.selectItem(at: ti + 1)
        }

        let autoPopup = NSPopUpButton(frame: NSRect(x: 120, y: 46, width: 220, height: 26))
        autoPopup.addItem(withTitle: L10n.t("跟随整份设置", "Follow deck setting"))
        autoPopup.addItem(withTitle: L10n.t("关闭本页自动翻页", "No auto-advance on this slide"))
        let autoChoices = [3, 5, 10, 30]
        for sec in autoChoices { autoPopup.addItem(withTitle: L10n.t("每 \(sec) 秒翻页", "Advance every \(sec)s")) }
        if let raw = meta["data-autoslide"], let v = Int(raw) {
            if v == 0 { autoPopup.selectItem(at: 1) }
            else if let i = autoChoices.firstIndex(of: v) { autoPopup.selectItem(at: i + 2) }
        }

        let bgPopup = NSPopUpButton(frame: NSRect(x: 120, y: 86, width: 220, height: 26))
        bgPopup.addItem(withTitle: L10n.t("跟随主题（无背景）", "Follow theme (no background)"))
        bgPopup.addItem(withTitle: L10n.t("自定义颜色…", "Custom color…"))
        for (name, _) in presets { bgPopup.addItem(withTitle: "\(name) ") }
        let well = NSColorWell(frame: NSRect(x: 348, y: 86, width: 44, height: 26))
        let currentHex = meta["data-background"] ?? "#0f172a"
        well.color = color(fromHex: currentHex) ?? .black
        if let bg = meta["data-background"] {
            if let pi = presets.firstIndex(where: { $0.1.lowercased() == bg.lowercased() }) {
                bgPopup.selectItem(at: pi + 2)
            } else {
                bgPopup.selectItem(at: customIndex)
            }
        }
        well.isEnabled = bgPopup.indexOfSelectedItem == customIndex

        class BgPopupTarget: NSObject {
            weak var popup: NSPopUpButton?
            weak var well: NSColorWell?
            @objc func changed(_ sender: NSPopUpButton) {
                well?.isEnabled = sender.indexOfSelectedItem == 1
            }
        }
        let target = BgPopupTarget()
        target.popup = bgPopup
        target.well = well
        bgPopup.target = target
        bgPopup.action = #selector(BgPopupTarget.changed(_:))
        bgPopupTarget = target

        let accessory = NSView(frame: NSRect(x: 0, y: 0, width: 400, height: 166))
        let l1 = NSTextField(labelWithString: L10n.t("换页动画", "Transition"))
        l1.frame = NSRect(x: 0, y: 130, width: 110, height: 18)
        let l2 = NSTextField(labelWithString: L10n.t("背景颜色", "Background"))
        l2.frame = NSRect(x: 0, y: 90, width: 110, height: 18)
        let l3 = NSTextField(labelWithString: L10n.t("自动翻页", "Auto-advance"))
        l3.frame = NSRect(x: 0, y: 50, width: 110, height: 18)
        accessory.addSubview(l1); accessory.addSubview(transPopup)
        accessory.addSubview(l2); accessory.addSubview(bgPopup); accessory.addSubview(well)
        accessory.addSubview(l3); accessory.addSubview(autoPopup)

        let alert = NSAlert()
        alert.messageText = L10n.t("本页设置 · 第 \(index + 1) 页", "Slide \(index + 1) Settings")
        alert.informativeText = L10n.t("只影响当前这一页，写入该页开头的 <!-- .slide: … --> 注释。",
                                       "Applies only to this slide via a <!-- .slide: … --> comment.")
        alert.accessoryView = accessory
        alert.addButton(withTitle: L10n.t("应用", "Apply"))
        alert.addButton(withTitle: L10n.t("取消", "Cancel"))
        alert.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .alertFirstButtonReturn, let self else { return }
            let transition: String? = transPopup.indexOfSelectedItem == 0
                ? nil : DeckTemplates.transitions[transPopup.indexOfSelectedItem - 1].id
            var background: String?
            switch bgPopup.indexOfSelectedItem {
            case 0: background = nil
            case customIndex: background = self.hexString(from: well.color)
            default:
                let pi = bgPopup.indexOfSelectedItem - 2
                background = presets.indices.contains(pi) ? presets[pi].1 : nil
            }
            let autoSlide: String?
            switch autoPopup.indexOfSelectedItem {
            case 0: autoSlide = nil
            case 1: autoSlide = "0"
            default:
                let i = autoPopup.indexOfSelectedItem - 2
                autoSlide = autoChoices.indices.contains(i) ? String(autoChoices[i]) : nil
            }
            let text = self.textView.string
            let newText: String
            if MarkdownPipeline.slideHasMuyanBlock(index, in: text) {
                var t = MarkdownPipeline.updateMuyanSlideField(slideIndex: index, key: "transition", value: transition, in: text)
                t = MarkdownPipeline.updateMuyanSlideBackground(slideIndex: index, colorHex: background, gradient: nil, in: t)
                t = MarkdownPipeline.updateSlideMeta(slideIndex: index, updates: ["data-autoslide": autoSlide], in: t)
                newText = t
            } else if MarkdownPipeline.slideHasBlockYaml(index, in: text) {
                var t = MarkdownPipeline.updateBlockYamlField(slideIndex: index, key: "transition", value: transition, in: text)
                t = MarkdownPipeline.updateBlockYamlBackground(slideIndex: index, colorHex: background, gradient: nil, in: t)
                t = MarkdownPipeline.updateSlideMeta(slideIndex: index, updates: ["data-autoslide": autoSlide], in: t)
                newText = t
            } else {
                newText = MarkdownPipeline.updateSlideMeta(
                    slideIndex: index,
                    updates: ["data-transition": transition,
                              "data-background": background,
                              "data-background-gradient": nil,
                              "data-autoslide": autoSlide],
                    in: text)
            }
            guard newText != self.textView.string else { return }
            self.applyTextReplacementPreservingCaret(newText)
            self.renderToPreview()
        }
    }

    private func refreshAppearanceIcon() {
        let dark = EditorStyle.currentPalette.bg.brightnessComponent < 0.5
        appearanceButton?.title = dark ? "☀" : "☾"
        refreshChromeColors(dark: dark)
    }

    /// Every custom-painted surface follows day / night.
    private func refreshChromeColors(dark: Bool) {
        headerBar?.layer?.backgroundColor = (dark ? NSColor(calibratedWhite: 0.145, alpha: 1)
                                                 : NSColor(calibratedWhite: 0.965, alpha: 1)).cgColor
        frontBar?.layer?.backgroundColor = (dark ? NSColor(calibratedWhite: 0.165, alpha: 1)
                                                  : NSColor(calibratedWhite: 0.925, alpha: 1)).cgColor
        savedPillLabel?.layer?.backgroundColor = (dark ? NSColor(calibratedWhite: 0.24, alpha: 1)
                                                        : NSColor(calibratedWhite: 0.86, alpha: 1)).cgColor
        previewStage?.layer?.backgroundColor = (dark ? NSColor(calibratedWhite: 0.12, alpha: 1)
                                                      : NSColor(calibratedWhite: 0.90, alpha: 1)).cgColor
        preview.layer?.borderColor = nil
        presentTopBackground?.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
    }

    @objc private func toggleQuickSettings(_ sender: NSButton) {
        if let pop = quickPopover, pop.isShown { pop.close(); return }
        let panel = NSView(frame: NSRect(x: 0, y: 0, width: 280, height: 84))
        let themeLabel = NSTextField(labelWithString: L10n.t("主题", "Theme"))
        themeLabel.font = .systemFont(ofSize: 11); themeLabel.textColor = .secondaryLabelColor
        themeLabel.frame = NSRect(x: 14, y: 48, width: 48, height: 16)
        let trLabel = NSTextField(labelWithString: L10n.t("动画", "Transition"))
        trLabel.font = .systemFont(ofSize: 11); trLabel.textColor = .secondaryLabelColor
        trLabel.frame = NSRect(x: 14, y: 14, width: 48, height: 16)
        for v in [headerThemePopup, headerTransitionPopup] {
            v.removeFromSuperview()
            v.translatesAutoresizingMaskIntoConstraints = true
            v.controlSize = .regular
            v.font = .systemFont(ofSize: 12)
        }
        headerThemePopup.frame = NSRect(x: 66, y: 42, width: 200, height: 26)
        headerTransitionPopup.frame = NSRect(x: 66, y: 8, width: 200, height: 26)
        for v in [themeLabel, trLabel, headerThemePopup, headerTransitionPopup] { panel.addSubview(v) }
        let vc = NSViewController()
        vc.view = panel
        let pop = NSPopover()
        pop.contentViewController = vc
        pop.behavior = .transient
        pop.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxY)
        quickPopover = pop
    }

    @objc private func headerThemeChanged() {
        let i = headerThemePopup.indexOfSelectedItem
        let list = DeckTemplates.themes()
        guard list.indices.contains(i) else { return }
        applyTheme(theme: list[i].id, transition: currentTransitionID())
    }

    @objc private func headerTransitionChanged() {
        let i = headerTransitionPopup.indexOfSelectedItem
        guard DeckTemplates.transitions.indices.contains(i) else { return }
        applyTheme(theme: currentThemeID(), transition: DeckTemplates.transitions[i].id)
    }

    @objc private func modeChanged(_ sender: NSSegmentedControl) {
        guard let mode = EditorMode(rawValue: sender.selectedSegment) else { return }
        setEditorMode(mode)
    }

    func setEditorMode(_ mode: EditorMode, persist: Bool = true) {
        editorMode = mode
        modeControl?.selectedSegment = mode.rawValue
        guard !presentationMode else { return }
        if isPDFMode {
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            window?.contentView?.layoutSubtreeIfNeeded()
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
            return
        }
        switch mode {
        case .edit:
            setPreviewOutlineSidebar(true)
            leftPane?.isHidden = false
            previewPane?.isHidden = true
        case .split:
            setPreviewOutlineSidebar(true)
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            splitView.setPosition(max(420, splitView.bounds.width * 0.45), ofDividerAt: 0)
        case .preview:
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            window?.contentView?.layoutSubtreeIfNeeded()
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
            DispatchQueue.main.async { [weak self] in
                self?.splitView.setPosition(236, ofDividerAt: 0)
            }
        }
        if persist { UserDefaults.standard.set(mode.rawValue, forKey: "muyan.editorMode") }
        refreshSlideSettingsBar()
    }

    private func setHorizontalCompression(_ view: NSView?, _ priority: NSLayoutConstraint.Priority) {
        guard let view else { return }
        view.setContentCompressionResistancePriority(priority, for: .horizontal)
        for sub in view.subviews { setHorizontalCompression(sub, priority) }
    }

    /// Preview mode keeps a narrow outline sidebar (no Markdown source pane).
    private func setPreviewOutlineSidebar(_ normalEditorLayout: Bool) {
        scrollView.isHidden = !normalEditorLayout
        frontBar?.isHidden = !normalEditorLayout
        statusLabel.isHidden = !normalEditorLayout
        let priority: NSLayoutConstraint.Priority = normalEditorLayout ? .defaultHigh : NSLayoutConstraint.Priority(1)
        setHorizontalCompression(scrollView, priority)
        setHorizontalCompression(frontBar, priority)
        setHorizontalCompression(statusLabel, priority)
        setHorizontalCompression(diagButton, priority)
        savedPillMinWidth?.constant = normalEditorLayout ? 82 : 0
        if normalEditorLayout {
            let library = sidebarSegment?.selectedSegment == 1
            outlineScroll?.isHidden = library
            deckScroll?.isHidden = !library
            updateStatusBar()
        } else {
            sideView?.isHidden = false
            sidebarSegment?.isHidden = false
            sidebarSegment?.selectedSegment = 0
            outlineScroll?.isHidden = false
            deckScroll?.isHidden = true
            outlineTopCompact?.isActive = false
            outlineTopRegular?.isActive = true
            outlineWidth?.constant = 236
            diagButton?.isHidden = true
        }
        refreshSlideSettingsBar()
    }

    private func updatePreviewInfo(page: Int) {
        let total = max(1, lastSlideCount)
        if isPDFMode {
            let base = L10n.t("PDF · 第 \(min(page, total))/\(total) 页 · 只读",
                              "PDF · Page \(min(page, total))/\(total) · Read-only")
            var info = base
            if let pdf = AppModel.shared.document?.pdfDeck {
                let fs = pdf.frameStep(forPage: max(0, min(page - 1, pdf.pageCount - 1)))
                if fs.total > 1 {
                    info += L10n.t(" · 帧 \(pdf.frameNumber(forPage: page - 1))/\(pdf.frames().count) 步骤 \(fs.index + 1)/\(fs.total)",
                                   " · Frame \(pdf.frameNumber(forPage: page - 1))/\(pdf.frames().count) step \(fs.index + 1)/\(fs.total)")
                }
            }
            let ocr = AppModel.shared.ocrStatusText
            previewInfo?.stringValue = ocr.isEmpty ? info : info + " · " + ocr
            return
        }
        let ratio = AppModel.shared.document?.deck.aspectRatio ?? (16.0 / 9.0)
        let aspect = Self.aspectLabel(ratio)
        previewInfo?.stringValue = L10n.t("\(aspect) · 第 \(min(page, total))/\(total) 页 · ● 实时",
                                           "\(aspect) · Slide \(min(page, total))/\(total) · ● Live")
    }

    nonisolated static func aspectLabel(_ ratio: Double) -> String {
        let known: [(String, Double)] = [("16:9", 16.0 / 9.0), ("4:3", 4.0 / 3.0), ("9:16", 9.0 / 16.0), ("3:4", 3.0 / 4.0), ("1:1", 1.0)]
        for (label, r) in known where abs(ratio - r) < 0.02 { return label }
        return String(format: "%.2f:1", ratio)
    }

    private func updateHeader() {
        docTitleLabel?.stringValue = AppModel.shared.document?.fileURL.lastPathComponent
            ?? L10n.t("未打开文档", "No document")
        docPathLabel?.stringValue = AppModel.shared.document
            .map { ($0.fileURL.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath } ?? ""
    }

    private func frontmatterParts(_ text: String) -> (theme: String, transition: String, number: String) {
        var theme = "", transition = "", number = ""
        let lines = text.components(separatedBy: "\n")
        guard lines.first?.trimmingCharacters(in: .whitespaces) == "---" else { return ("", "", "") }
        for line in lines.dropFirst() {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t == "---" { break }
            if t.hasPrefix("theme:") { theme = String(t.dropFirst(6)).trimmingCharacters(in: .whitespaces) }
            if t.hasPrefix("transition:") { transition = String(t.dropFirst(11)).trimmingCharacters(in: .whitespaces) }
            if t.hasPrefix("slideNumber:") { number = String(t.dropFirst(12)).trimmingCharacters(in: .whitespaces) }
        }
        return (theme, transition, number)
    }

    private func themeDisplayName(_ id: String) -> String {
        DeckTemplates.themes().first(where: { $0.id == id })?.title ?? id
    }

    private func updateFrontBar() {
        let parts = frontmatterParts(textView.string)
        lastThemeLabel = parts.theme.isEmpty ? "—" : themeDisplayName(parts.theme)
        lastTransitionLabel = parts.transition.isEmpty ? "—" : parts.transition
        let name = AppModel.shared.document?.fileURL.lastPathComponent ?? "—"
        if isPDFMode {
            let pages = AppModel.shared.document?.pdfDeck?.pageCount ?? 0
            frontChips?.stringValue = "📄  \(name)   /   PDF · \(pages) 页"
            frontChips?.toolTip = L10n.t("PDF 演示（只读源文件）", "PDF presentation (read-only source)")
        } else {
            frontChips?.stringValue = "📄  \(name)   /   Markdown"
            frontChips?.toolTip = L10n.t(
                "主题 \(lastThemeLabel) · 动画 \(lastTransitionLabel) · 页码 \(parts.number.isEmpty ? "默认" : parts.number)",
                "Theme \(lastThemeLabel) · Transition \(lastTransitionLabel)")
        }
        // Keep the breadcrumb/drag strip visible while presenting so
        // double-clicking the top bar still zooms the window.
        frontBar?.isHidden = false
        refreshSlideSettingsBar()
    }

    /// Range right after the closing `---` of the frontmatter, if present.
    private func bodyStartRange() -> NSRange? {
        let text = textView.string as NSString
        guard text.length > 3 else { return nil }
        guard text.hasPrefix("---") else { return nil }
        let afterOpen = text.range(of: "\n")
        guard afterOpen.location != NSNotFound else { return nil }
        let close = text.range(of: "\n---", options: [], range: NSRange(location: afterOpen.location,
                                                                     length: text.length - afterOpen.location))
        guard close.location != NSNotFound else { return nil }
        var loc = close.location + close.length
        if loc < text.length, text.character(at: loc) == 10 { loc += 1 }
        return NSRange(location: loc, length: 0)
    }

    private func scrollEditorPastFrontmatter() {
        guard let range = bodyStartRange() else { return }
        textView.scrollRangeToVisible(range)
    }

    @objc private func jumpToBody() {
        guard let range = bodyStartRange() else { return }
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
        window?.makeFirstResponder(textView)
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        // NSSplitView keeps the subview frames it was born with; lay out once
        // the window has its real size or the top of the sidebar gets clipped.
        window?.contentView?.layoutSubtreeIfNeeded()
        if isPDFMode {
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            window?.contentView?.layoutSubtreeIfNeeded()
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
            return
        }
        splitView.adjustSubviews()
        if splitView.subviews.count == 2 {
            splitView.setPosition(window!.frame.width * 0.45, ofDividerAt: 0)
        }
    }

    /// Closing the presenter view is not the same as ending the talk: the
    /// audience keeps showing the current slide, the editor stays open and
    /// the presenter view can be reopened.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        closeCompletion()
        if presentationMode, AppModel.shared.isPresenting {
            exitPresentationModeKeepingTalk()
            return false
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        closeCompletion()
    }

    func windowDidResignKey(_ notification: Notification) {
        closeCompletion()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        closeCompletion()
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
        hud?.invalidateDeck()
        overflowCheckTask?.cancel()
        overflowSlides = []
        thumbWorkItem?.cancel()
        slideThumbnails = [:]
        if !doc.isPDF { pdfNavigator?.hide() }
        applyPDFChromeVisibility()
        if doc.isPDF {
            textView.isEditable = false
            textView.string = ""
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            window?.contentView?.layoutSubtreeIfNeeded()
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
            previewSlideIndex = 0
            jumpOverride = 0
            isDirty = false
            window?.toolbar?.isVisible = false
            hud?.setNotesEnabled(true)
            updateHeader()
            updateWindowTitle()
            renderToPreview()
            let emb = doc.isPDF ? (doc.pdfDeck?.auxiliaryNotes(at: 0) ?? "") : ""
            if let hud { hud.update(deck: doc.deck, index: 0, forceNotes: false, embeddedNote: emb) }
            pdfNavigator?.refresh()
            syncToolbarToDocument()
            return
        }
        textView.isEditable = true
        window?.toolbar?.isVisible = false
        hud?.setNotesEnabled(true)
        if leftPane?.isHidden == true { leftPane?.isHidden = false }
        textView.string = doc.text
        if !presentationMode { setEditorMode(editorMode, persist: false) }
        updateHeader()
        updateFrontBar()
        // Setting .string parks the caret at EOF — start at the top (or at
        // the first content line under folded settings blocks) so the preview
        // opens on slide 1 and cursor-follow begins from there.
        if SettingsStore.foldDirectiveBlocks {
            textView.setSelectedRange(NSRange(location: textView.foldedContentStartOffset(), length: 0))
        } else {
            textView.setSelectedRange(NSRange(location: 0, length: 0))
        }
        textView.refreshDirectiveFolding()
        isDirty = false
        renderToPreview()
        scrollEditorPastFrontmatter()
        updateWindowTitle()
        syncToolbarToDocument()
        startWatching()
    }

    func loadText(_ text: String) {
        textView.string = text
        AppModel.shared.document?.text = text
        AppModel.shared.document?.externalModified = 0
    }

    private func applyDeckAspectRatio() {
        guard let doc = AppModel.shared.document else { return }
        let ratio: CGFloat = doc.isPDF ? (16.0 / 9.0) : CGFloat(doc.deck.aspectRatio)
        guard abs(ratio - currentPreviewAspect) > 0.0005 else { return }
        currentPreviewAspect = ratio
        guard let old = canvasAspectConstraint else { return }
        NSLayoutConstraint.deactivate([old])
        let repl = preview.widthAnchor.constraint(equalTo: preview.heightAnchor, multiplier: ratio)
        canvasAspectConstraint = repl
        if let i = canvasConstraints.firstIndex(of: old) {
            canvasConstraints[i] = repl
        } else {
            canvasConstraints.append(repl)
        }
        NSLayoutConstraint.activate([repl])
        window?.contentView?.layoutSubtreeIfNeeded()
    }

    func renderToPreview() {
        renderGeneration += 1
        applyDeckAspectRatio()
        guard let doc = AppModel.shared.document else { return }
        let deck: MarkdownDeck
        if doc.isPDF {
            deck = doc.deck
        } else {
            deck = MarkdownPipeline.render(text: textView.string, baseURL: doc.fileURL)
            doc.text = textView.string
        }
        applyRenderedDeck(deck)
    }

    private func applyParsedDeckForTyping(_ deck: MarkdownDeck, sourceText: String) {
        guard let doc = AppModel.shared.document else { return }
        guard textView.string == sourceText else { return }
        doc.text = sourceText
        applyDeckAspectRatio()
        applyRenderedDeck(deck)
    }

    private func applyRenderedDeck(_ deck: MarkdownDeck) {
        // Cursor-follows-preview: render, then land on the slide being edited.
        // While presenting, every re-render must land on the slide that is
        // actually on screen — the hidden markdown caret is irrelevant and
        // would otherwise drag the deck back to its own slide.
        renderCount += 1
        let idx = presentationMode
            ? (hud?.index ?? jumpOverride ?? currentCursorSlideIndex())
            : (jumpOverride ?? currentCursorSlideIndex())
        jumpOverride = nil
        let demo = demoNextRender
        demoNextRender = false
        previewSlideIndex = idx
        preview.push(deck: deck, jumpTo: idx, demo: demo)
        AppModel.shared.publish(deck: deck)
        if let hud {
            hud.invalidateDeck()
            if presentationMode { updateHUD(index: idx, forceNotes: false) }
        }
        lastSlideCount = max(1, deck.slides.count)
        lastSlideNotes = deck.slides.map { !$0.notes.isEmpty }
        updatePreviewInfo(page: previewSlideIndex + 1)
        cachedWordCount = (AppModel.shared.document?.isPDF ?? false) ? 0 : MarkdownEditing.wordCount(textView.string)
        if window?.firstResponder === textView {
            scheduleOutlineRefresh()
        } else {
            rebuildOutline()
        }
        updateFrontBar()
        refreshSlideSettingsBar()
        textView.refreshDirectiveFolding()
        scheduleThumbnailRender(deck: deck)
        updateStatusBar()
        scheduleOverflowCheck()
    }

    private func scheduleOverflowCheck() {
        overflowCheckTask?.cancel()
        guard !isPDFMode else {
            if !overflowSlides.isEmpty { overflowSlides = []; refreshDiagnostics() }
            return
        }
        overflowCheckTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard !Task.isCancelled, let self else { return }
            self.preview.overflowSlides { [weak self] indices in
                Task { @MainActor in
                    guard let self else { return }
                    let next = Set(indices)
                    if next != self.overflowSlides {
                        self.overflowSlides = next
                        self.refreshDiagnostics()
                    }
                }
            }
        }
    }

    /// Slide index under the caret, clamped to the rendered deck.
    private func currentCursorSlideIndex() -> Int {
        MarkdownPipeline.slideIndex(forUTF16Offset: textView.selectedRange().location,
                                    in: textView.string)
    }

    /// Caret moved: jump the preview after a short debounce (arrow-key bursts
    /// shouldn't re-render anything, just Reveal.slide).
    private func selectionMoved() {
        if completionSession != nil { refreshCompletionForCurrentText() }
        updateSelectionBar()
        selectionTask?.cancel()
        selectionTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 120_000_000)
            guard !Task.isCancelled, let self else { return }
            self.updateStatusBar()
            self.refreshSlideSettingsBar()
            self.selectOutlineRow(self.currentCursorSlideIndex())
            // A pending render with its own jump target owns the preview.
            guard self.jumpOverride == nil else { return }
            let idx = self.currentCursorSlideIndex()
            guard idx != self.previewSlideIndex else { return }
            self.previewSlideIndex = idx
            self.preview.goToSlide(idx)
        }
    }

    func currentText() -> String { textView.string }

    /// Land the editor on a slide (after a talk ends): caret + preview jump.
    func jumpToSlide(_ index: Int) {
        if isPDFMode {
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            previewSlideIndex = index
            pdfNavigator?.updateSelection(index)
            selectPDFOutlineRow(pageIndex: index)
            preview.goToSlide(index)
            return
        }
        let text = textView.string
        guard let offset = MarkdownPipeline.slideStartOffset(index, in: text) else { return }
        textView.setSelectedRange(NSRange(location: offset, length: 0))
        textView.scrollRangeToVisible(NSRange(location: offset, length: 1))
        jumpOverride = index
        previewSlideIndex = index
        renderToPreview()
        selectOutlineRow(index)
        updateStatusBar()
        window?.makeFirstResponder(textView)
    }

    /// Click in the preview → put the caret on the matching source line.
    /// `line` is slide-local (data-sourcepos restarts per slide); `slide` is
    /// the current page index, so the document line = slide base + line - 1.
    func jumpToSourceLine(_ line: Int, slide: Int) {
        let text = textView.string
        guard let base = MarkdownPipeline.slideStartOffset(slide, in: text) else { return }
        let baseLine = MarkdownEditing.lineNumber(at: base, in: text)
        let offset = MarkdownEditing.utf16Offset(ofLine: baseLine + max(0, line - 1), in: text)
        if presentationMode {
            // The editor is live during the talk; clicking the slide just puts
            // the caret on the matching source line.
            textView.setSelectedRange(NSRange(location: offset, length: 0))
            textView.scrollRangeToVisible(NSRange(location: offset, length: 1))
            return
        }
        textView.setSelectedRange(NSRange(location: offset, length: 0))
        textView.scrollRangeToVisible(NSRange(location: offset, length: 1))
        // Keep the sidebar outline and status bar locked to the clicked slide,
        // even before the debounced selectionMoved task runs.
        previewSlideIndex = slide
        selectOutlineRow(slide)
        updateStatusBar()
        refreshSlideSettingsBar()
        window?.makeFirstResponder(textView)
    }

    func startCompletion() {
        closeCompletion()
        window?.makeFirstResponder(textView)
        textView.complete(nil)
    }

    /// Smoke hook: click the first source-mapped element in the preview.
    func debugClickFirstSource() {
        preview.evaluateJavaScript("""
        (function(){
          var el = document.querySelector('section p[data-sourcepos]') || document.querySelector('[data-sourcepos]');
          if (!el) return false;
          el.dispatchEvent(new MouseEvent('click', { bubbles: true }));
          return true;
        })()
        """, completionHandler: nil)
    }

    /// Smoke hook: click the first source-mapped element inside one slide.
    func debugClickSource(slide: Int) {
        let js = """
        (function(){
          var sections = document.querySelectorAll('.slides > section');
          var sec = sections[\(slide)];
          if (!sec) return false;
          var el = sec.querySelector('[data-sourcepos]');
          if (!el) return false;
          el.dispatchEvent(new MouseEvent('click', { bubbles: true }));
          return true;
        })()
        """
        preview.evaluateJavaScript(js, completionHandler: nil)
    }

    /// Smoke hook: select a sidebar slide row through the table's own
    /// selection delegate path.
    func debugSelectOutlineRow(_ row: Int) {
        guard let table = outlineTable, outlineItems.indices.contains(row) else { return }
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    /// Smoke hook: inspect the selection pill (hidden state + entries).
    func debugFormatBarInfo() -> String {
        "hidden=\(formatBar?.isHidden ?? true) titles=[\(formatBar?.debugButtonTitles() ?? "")]"
    }

    func debugCaretSlide() -> Int { currentCursorSlideIndex() }

    /// Smoke hook: 1-based line number of the caret.
    func debugCaretLine() -> Int {
        let ns = textView.string as NSString
        let loc = min(textView.selectedRange().location, ns.length)
        var line = 1
        for i in 0..<loc where ns.character(at: i) == 10 { line += 1 }
        return line
    }

    /// Smoke diagnostics: editor geometry (font/layout sanity).
    func debugStatus() -> String { statusLabel.stringValue }

    private func useCanvasLayout(_ canvas: Bool) {
        if canvas {
            NSLayoutConstraint.deactivate(fillConstraints)
            NSLayoutConstraint.activate(canvasConstraints)
        } else {
            NSLayoutConstraint.deactivate(canvasConstraints)
            NSLayoutConstraint.activate(fillConstraints)
        }
    }

    func debugFrame() -> String {
        "win=\(window?.frame ?? .zero) content=\(window?.contentView?.frame ?? .zero) visible=\(window?.isVisible ?? false)"
    }

    func debugP1Info() -> String {
        "preview=\(Int(preview.frame.width))x\(Int(preview.frame.height)) stage=\(Int(preview.superview?.frame.width ?? -1))x\(Int(preview.superview?.frame.height ?? -1)) info=[\(previewInfo?.stringValue ?? "")] rowH=\(outlineTable?.rowHeight ?? -1) notes=\(lastSlideNotes.map { $0 ? 1 : 0 })"
    }

    func debugModeInfo() -> String {
        "mode=\(editorMode.rawValue) leftHidden=\(leftPane?.isHidden ?? true) previewHidden=\(previewPane?.isHidden ?? true) chips=[\(frontChips?.stringValue ?? "")] header=\(headerBar?.isHidden == false) status=[\(statusLabel.stringValue)]"
    }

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
        let newText = MarkdownPipeline.updateDeckConfig(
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
        isDirty = true
        if suppressEditorSideEffects {
            autosaveTask?.cancel()
            if SettingsStore.autosave {
                autosaveTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    guard !Task.isCancelled else { return }
                    self?.save()
                }
            }
            return
        }
        handlePresentationEditingAutoFreeze()
        scheduleCompletionRefresh()
        // Highlighting mutates the text storage (font/paragraph/color), so it
        // must never run synchronously inside textDidChange — that breaks IME
        // marked text and makes fast typing stutter. Debounce instead.
        scheduleHighlight()
        scheduleRender()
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

    private func scheduleCompletionRefresh() {
        if completionSession != nil {
            completionRefreshTask?.cancel()
            refreshCompletionForCurrentText()
            return
        }
        completionRefreshTask?.cancel()
        completionRefreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 80_000_000)
            guard !Task.isCancelled, let self else { return }
            guard !self.textView.hasMarkedText() else { return }
            self.refreshCompletionForCurrentText()
        }
    }

    private func scheduleOutlineRefresh() {
        outlineRefreshTask?.cancel()
        outlineRefreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled, let self else { return }
            guard !self.textView.hasMarkedText() else {
                self.scheduleOutlineRefresh()
                return
            }
            self.rebuildOutline()
        }
    }

    private func scheduleRender(delay: UInt64 = 450_000_000) {
        renderTask?.cancel()
        renderGeneration += 1
        let gen = renderGeneration
        renderTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self else { return }
            // Don't re-render half-typed pinyin/IME composition.
            guard !self.textView.hasMarkedText() else {
                self.scheduleRender(delay: 220_000_000)
                return
            }
            if self.isPDFMode {
                self.renderToPreview()
                return
            }
            let source = self.textView.string
            let parsed = await Task.detached(priority: .userInitiated) {
                MarkdownPipeline.render(text: source)
            }.value
            guard !Task.isCancelled, self.renderGeneration == gen else { return }
            guard self.textView.string == source else { return }
            self.applyParsedDeckForTyping(parsed, sourceText: source)
        }
    }

    private func scheduleHighlight(delay: UInt64 = 340_000_000) {
        highlightTask?.cancel()
        highlightTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, let self else { return }
            guard !self.textView.hasMarkedText() else {
                self.scheduleHighlight(delay: 250_000_000)
                return
            }
            MarkdownHighlighter.apply(to: self.textView)
        }
    }

    func save() {
        guard let doc = AppModel.shared.document else { return }
        if doc.isPDF { return }
        commitPendingHUDNoteIfNeeded()
        if SettingsStore.cleanOnSave {
            let cleaned = MarkdownEditing.cleanup(textView.string)
            if cleaned != textView.string {
                let caret = textView.selectedRange().location
                applyTextReplacement(cleaned)
                textView.setSelectedRange(NSRange(location: min(caret, (cleaned as NSString).length), length: 0))
            }
        }
        doc.text = textView.string
        DeckHistory.snapshotBeforeSave(url: doc.fileURL)
        doc.save()
        isDirty = false
        lastSaveAt = Date()
        updateWindowTitle()
        updateStatusBar()
        AppModel.shared.releaseEditingFreezeIfAuto()
    }

    /// While presenting, editing source text freezes the audience on the
    /// current page. After typing settles and autosave completes, release
    /// that automatic freeze (never a manual freeze).
    private func handlePresentationEditingAutoFreeze() {
        guard presentationMode, AppModel.shared.isPresenting else { return }
        if !AppModel.shared.isAudienceFrozen {
            AppModel.shared.setAudienceFrozen(true, automatic: true)
        } else if !AppModel.shared.isAudienceFrozenAuto {
            autoFreezeReleaseTask?.cancel()
            autoFreezeReleaseTask = nil
            return
        }
        autoFreezeReleaseTask?.cancel()
        autoFreezeReleaseTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            guard !Task.isCancelled, let self else { return }
            if self.isDirty {
                self.save()
            } else {
                AppModel.shared.releaseEditingFreezeIfAuto()
            }
        }
    }

    private func updateWindowTitle() {
        guard let doc = AppModel.shared.document else {
            window?.title = L10n.t("幕演 — 未打开文档", "Muyan — No document")
            return
        }
        window?.title = L10n.t("幕演 — \(doc.fileURL.lastPathComponent)", "Muyan — \(doc.fileURL.lastPathComponent)")
    }

    // MARK: - integrated presentation

    /// Present without a second window: hide the markdown pane, let the live
    /// preview fill the editor window, and float the console on top.
    func enterPresentationMode() {
        guard !presentationMode, let sv = splitView else { return }
        presentationMode = true
        preview.setEditingPreview(false)
        preview.setClickAdvance(true)
        useCanvasLayout(false)
        suppressedMode = editorMode
        editorMode = .split
        leftPane?.isHidden = false
        previewPane?.isHidden = false
        if isPDFMode {
            // PDF reads are different: keep the outline/page sidebar visible
            // (no Markdown source pane) as a compact live table of contents.
            setPreviewOutlineSidebar(false)
        }
        headerBar?.isHidden = true
        installPresentZoomStripIfNeeded()
        presentTopBackground?.isHidden = false
        presentZoomStrip?.isHidden = false
        frontBar?.isHidden = isPDFMode
        savedSplitX = sv.subviews.first?.frame.width ?? 576
        // The outline's fixed width would floor the editor pane at 176pt;
        // collapse it so the preview can truly fill the window.
        savedOutlineVisible = outlineVisible
        let showTalkSidebar = isPDFMode || SettingsStore.presentationSidebarVisible
        outlineVisible = showTalkSidebar
        if showTalkSidebar {
            // Keep a narrow outline as a live table of contents while talking.
            sideView?.isHidden = false
            outlineWidth?.constant = 168
            sidebarSegment?.isHidden = true
            sidebarPlus?.isHidden = true
            sidebarCollapse?.isHidden = true
            outlineTopRegular?.isActive = false
            outlineTopCompact?.isActive = true
            outlineScroll?.isHidden = false
            deckScroll?.isHidden = true
        } else {
            sideView?.isHidden = true
            outlineWidth?.constant = 0
            outlineTopRegular?.isActive = true
            outlineTopCompact?.isActive = false
        }

        let hudHost = window?.contentView ?? previewPane
        if hud == nil, let host = hudHost {
            let panel = PresentationHUD()
            panel.translatesAutoresizingMaskIntoConstraints = false
            host.addSubview(panel, positioned: .above, relativeTo: nil)
            panel.onPrev = { [weak self] in self?.retreatPresentation() }
            panel.onNext = { [weak self] in self?.advancePresentation() }
            panel.onDirection = { [weak self] dir in self?.navigatePresentation(direction: dir) }
            panel.onShowShortcuts = {
                NSApp.sendAction(#selector(AppDelegate.showPresentationShortcutsAction), to: NSApp.delegate, from: nil)
            }
            panel.onEnd = { AppModel.shared.endPresentation() }
            panel.onToggleAudience = { AppModel.shared.toggleAudienceWindow() }
            panel.onToggleFreeze = { AppModel.shared.toggleFreezeAudience() }
            panel.onStartBreak = { minutes in AppModel.shared.startBreak(minutes: minutes) }
            panel.onEndBreak = { AppModel.shared.endBreak() }
            panel.onBlackout = { AppModel.shared.toggleBlackout() }
            panel.onWhiteout = { AppModel.shared.toggleWhiteout() }
            panel.onToggleWhiteCanvas = { AppModel.shared.toggleWhiteCanvas() }
            panel.onToggleOverview = { [weak self] in self?.toggleOverviewPresentation() }
            panel.onToggleInk = { AppModel.shared.toggleInk() }
            panel.onInkBrush = { AppModel.shared.setInkBrush($0) }
            panel.onInkColor = { AppModel.shared.setInkColor($0) }
            panel.onUndoInk = { AppModel.shared.undoInk() }
            panel.onRedoInk = { AppModel.shared.redoInk() }
            panel.onClearPageInk = { AppModel.shared.clearPageInk() }
            panel.onToggleLaser = { AppModel.shared.toggleLaser() }
            panel.spaceLister = { DesktopSpaces.list() }
            panel.displayLister = {
                DesktopSpaces.displays(audienceScreen: AppModel.shared.audienceWindow?.window?.screen,
                                       editorScreen: AppModel.shared.editorWindow?.window?.screen)
            }
            panel.onMoveAudienceToSpace = { id in AppModel.shared.moveAudience(toSpaceID: id) }
            panel.onMoveAudienceToDisplay = { id in AppModel.shared.moveAudience(toDisplayID: id) }
            panel.onNoteChanged = { [weak self] note in
                guard let self, let index = self.hud?.index else { return }
                AppModel.shared.applyNote(slideIndex: index, note: note)
            }
            panel.onNotesEditingFinished = { [weak self] in
                guard let self else { return }
                self.window?.makeFirstResponder(self.preview)
            }
            panel.pageJumpProvider = { AppModel.shared.pdfJumpMenuItems() }
            panel.onJumpToPage = { [weak self] index in self?.jumpPresentationToPage(index) }
            panel.onOpenThumbnails = { [weak self] in self?.showPDFThumbnails() }
            panel.onOpenPDFSearch = { [weak self] in self?.showPDFSearch() }
            hud = panel
        }
        // (Re)establish the split on EVERY entry: exit tears these down, so a
        // second presentation would otherwise show a zero-sized HUD.
        if let host = hudHost, let panel = hud {
            if hudPaneConstraints.isEmpty {
                let widthC = panel.widthAnchor.constraint(equalToConstant: 360)
                hudWidthConstraint = widthC
                hudPaneConstraints = [
                    panel.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -16),
                    panel.topAnchor.constraint(equalTo: host.topAnchor, constant: 76),
                    panel.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -16),
                    widthC,
                ]
            }
            NSLayoutConstraint.activate(hudPaneConstraints)
            if previewToHUDRight == nil {
                previewToHUDRight = preview.trailingAnchor.constraint(equalTo: panel.leadingAnchor, constant: -12)
            }
            previewTrailing?.isActive = false
            previewToHUDRight?.isActive = true
        }
        hud?.isHidden = false
        if isPDFMode {
            window?.contentView?.layoutSubtreeIfNeeded()
            sv.adjustSubviews()
            sv.setPosition(168, ofDividerAt: 0)
        } else {
            sv.setPosition(0, ofDividerAt: 0)
        }
        window?.toolbar?.isVisible = false
        // One page number only: the HUD owns it while presenting.
        preview.evaluateJavaScript("Reveal.configure({slideNumber:false})", completionHandler: nil)
        hud?.setNotesEnabled(true)
        let index = AppModel.shared.isPresenting
            ? AppModel.shared.presentedIndex
            : (isPDFMode ? previewSlideIndex : currentCursorSlideIndex())
        updateHUD(index: index, forceNotes: true)
        if AppModel.shared.isPresenting {
            preview.evaluateJavaScript("Reveal.slide(\(index))", completionHandler: nil)
        }
        hud?.startTimer()
        applyPresentationResponsiveLayout()
        applyPresentationSplitLayout()
        updatePresentItem(presenting: AppModel.shared.isPresenting)
        window?.makeFirstResponder(preview)
    }

    var isPresentationViewActive: Bool { presentationMode }

    /// Leave the presenter view but KEEP the talk running (audience stays).
    func exitPresentationModeKeepingTalk() {
        guard presentationMode else { return }
        commitPendingHUDNoteIfNeeded()
        autoFreezeReleaseTask?.cancel()
        autoFreezeReleaseTask = nil
        closeCompletion()
        presentationMode = false
        preview.setEditingPreview(true)
        preview.setClickAdvance(false)
        headerBar?.isHidden = false
        presentZoomStrip?.isHidden = true
        presentTopBackground?.isHidden = true
        resetPresentationSplitLayoutForExit()
        hud?.isHidden = true
        hud?.stopTimer()
        NSLayoutConstraint.deactivate(hudPaneConstraints)
        previewToHUDRight?.isActive = false
        previewTrailing?.isActive = false
        useCanvasLayout(true)
        splitView.setPosition(savedSplitX, ofDividerAt: 0)
        restoreSidebarAfterPresentation()
        if isPDFMode {
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
        }
        // Keep the deck on the last presented page.
        AppModel.shared.presenterMoved(to: AppModel.shared.presentedIndex)
        updatePresentItem(presenting: true)
        if let m = suppressedMode { suppressedMode = nil; setEditorMode(m, persist: false) }
        window?.makeFirstResponder(textView)
    }

    func exitPresentationMode(lastSlide: Int) {
        guard presentationMode else { return }
        commitPendingHUDNoteIfNeeded()
        autoFreezeReleaseTask?.cancel()
        autoFreezeReleaseTask = nil
        closeCompletion()
        presentationMode = false
        preview.setEditingPreview(true)
        preview.setClickAdvance(false)
        headerBar?.isHidden = false
        presentZoomStrip?.isHidden = true
        presentTopBackground?.isHidden = true
        resetPresentationSplitLayoutForExit()
        hud?.isHidden = true
        hud?.stopTimer()
        NSLayoutConstraint.deactivate(hudPaneConstraints)
        previewToHUDRight?.isActive = false
        previewTrailing?.isActive = false
        useCanvasLayout(true)
        splitView.setPosition(savedSplitX, ofDividerAt: 0)
        restoreSidebarAfterPresentation()
        if isPDFMode {
            leftPane?.isHidden = false
            previewPane?.isHidden = false
            setPreviewOutlineSidebar(false)
            splitView.adjustSubviews()
            splitView.setPosition(236, ofDividerAt: 0)
        }
        jumpToSlide(lastSlide)
        if let m = suppressedMode { suppressedMode = nil; setEditorMode(m, persist: false) }
    }

    /// Presenter follows the deck: put the editor caret (and scroll) on the
    /// source of the slide now on screen. No preview sync, no focus steal.
    func debugInsertAtCaret(_ text: String) {
        textView.insertText(text, replacementRange: textView.selectedRange())
    }

    /// ⌘E while presenting: jump into the live source editor at the current slide.
    func focusEditorForLiveEdit() {
        if isPDFMode { return }
        if presentationMode {
            let index = hud?.index ?? currentCursorSlideIndex()
            moveEditorCaret(toSlide: index)
            window?.makeFirstResponder(textView)
        }
    }

    private func moveEditorCaret(toSlide index: Int) {
        guard let offset = MarkdownPipeline.slideStartOffset(index, in: textView.string) else { return }
        let length = (textView.string as NSString).length
        guard offset <= length else { return }
        suppressPreviewSync = true
        textView.setSelectedRange(NSRange(location: offset, length: 0))
        textView.scrollRangeToVisible(NSRange(location: offset, length: 1))
        suppressPreviewSync = false
        updateStatusBar()
    }

    func debugCaretInfo() -> String {
        let offset = textView.selectedRange().location
        let line = MarkdownEditing.lineNumber(at: offset, in: textView.string)
        let slide = MarkdownPipeline.slideIndex(forUTF16Offset: offset, in: textView.string)
        return "caretLine=\(line) caretSlide=\(slide) outlineRow=\(outlineTable?.selectedRow ?? -1)"
    }

    private func previewSlideChanged(_ index: Int) {
        // Frozen while the page editor is open: the deck waits on the edited
        // slide instead of following stray reload events.
        guard presentationMode, !suppressPreviewSync, Date() >= ignoreSlideEventsUntil else { return }
        // Rendering caused by typing reloads Reveal and emits slidechanged;
        // never pull the caret/outline away while the user is writing.
        if window?.firstResponder === textView { return }
        previewSlideIndex = index
        if isPDFMode { AppModel.shared.resetPDFZoomIfNeeded() }
        pdfNavigator?.updateSelection(index)
        updateHUD(index: index, forceNotes: false)
        updatePreviewInfo(page: index + 1)
        if !isPDFMode {
            moveEditorCaret(toSlide: index)
            selectOutlineRow(index)
        } else {
            selectPDFOutlineRow(pageIndex: index)
        }
        AppModel.shared.presenterMoved(to: index)
    }

    func debugTopBar() -> String {
        guard let fb = frontBar, let w = window else { return "no frontBar" }
        let r = fb.convert(fb.bounds, to: nil)
        let scr = w.convertToScreen(r)
        return "hidden=\(fb.isHidden) alpha=\(fb.alphaValue) winRect=\(r) screen=\(scr) win=\(w.frame) headerHidden=\(headerBar?.isHidden ?? true) presenting=\(presentationMode)"
    }

    func refreshHUDMoveButton() {
        hud?.setMoveAvailable(AppModel.shared.audienceWindow?.isWindowedDisplay ?? false)
        syncTopBarStates()
    }

    private func updateHUD(index: Int, forceNotes: Bool) {
        guard let doc = AppModel.shared.document else { return }
        hud?.setMoveAvailable(AppModel.shared.audienceWindow?.isWindowedDisplay ?? false)
        let embedded = doc.isPDF ? (doc.pdfDeck?.auxiliaryNotes(at: index) ?? "") : ""
        hud?.setPDFMode(doc.isPDF)
        hud?.update(deck: doc.deck, index: index, forceNotes: forceNotes, embeddedNote: embedded)
        let pageInfo = doc.deck.countedPageInfo(for: index)
        presentTopBar?.update(page: pageInfo.current, total: pageInfo.total)
        presentTopBar?.setSidebar(visible: outlineVisible, available: !isPDFMode)
        syncTopBarStates()
        refreshHUDRouteState()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self, self.presentationMode else { return }
            self.refreshHUDRouteState()
        }
    }

    private var hudRouteFetchBusy = false
    func refreshHUDRouteState() {
        guard presentationMode, !hudRouteFetchBusy else { return }
        hudRouteFetchBusy = true
        let js = RevealJSBridge.navStateJS()
        preview.evaluateJavaScript(js) { [weak self] result, _ in
            guard let self else { return }
            self.hudRouteFetchBusy = false
            guard self.presentationMode,
                  let json = result as? String,
                  let data = json.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            func int(_ key: String) -> Int { (obj[key] as? NSNumber)?.intValue ?? 0 }
            func bool(_ key: String) -> Bool { (obj[key] as? NSNumber)?.boolValue ?? false }
            var st = HUDRouteState()
            st.flatIndex = int("flat")
            st.horizontalIndex = int("hDisp")
            st.horizontalTotal = max(1, int("hDispTotal"))
            st.verticalIndex = int("v")
            st.verticalTotal = max(1, int("vTotal"))
            st.hasVertical = bool("hasVertical")
            st.left = bool("left")
            st.right = bool("right")
            st.up = bool("up")
            st.down = bool("down")
            st.prevFragment = bool("prevFragment")
            st.nextFragment = bool("nextFragment")
            st.fragmentVisible = int("fragmentVisible")
            st.fragmentTotal = int("fragmentTotal")
            st.isPDF = AppModel.shared.document?.isPDF ?? false
            self.hud?.updateNavigation(st)
        }
    }

    func navigatePresentation(direction: String) {
        guard presentationMode, !AppModel.shared.isBlackedOut else { return }
        let js: String
        switch direction {
        case "left": js = "Reveal.left()"
        case "right": js = "Reveal.right()"
        case "up": js = "Reveal.up()"
        case "down": js = "Reveal.down()"
        default: return
        }
        preview.evaluateJavaScript(js, completionHandler: nil)
    }

    func debugResponsiveInfo() -> String {
        "winW=\(Int(window?.frame.width ?? 0)) hudW=\(Int(hudWidthConstraint?.constant ?? -1)) sideHidden=\(sideView?.isHidden ?? true) outlineW=\(Int(outlineWidth?.constant ?? -1)) previewW=\(Int(preview.frame.width))"
    }

    func debugMoveButton() -> String { "moveHidden=\(hud?.debugMoveHidden ?? true) moveFrame=\(hud?.debugMoveFrame ?? .zero) windowedAud=\(AppModel.shared.audienceWindow?.isWindowedDisplay ?? false) audMask=\(AppModel.shared.audienceWindow?.window.map { Int($0.styleMask.rawValue) } ?? -1)" }

    func debugHUDRouteInfo() -> String {
        guard let hud else { return "no-hud" }
        let st = hud.lastNavigation
        return "flat=\(st?.flatIndex ?? -1) h=\(st?.horizontalIndex ?? -1)/\(st?.horizontalTotal ?? 0) v=\(st?.verticalIndex ?? -1)/\(st?.verticalTotal ?? 0) hasV=\(st?.hasVertical ?? false) L=\(st?.left ?? false) R=\(st?.right ?? false) U=\(st?.up ?? false) D=\(st?.down ?? false) prevF=\(st?.prevFragment ?? false) nextF=\(st?.nextFragment ?? false) frag=\(st?.fragmentVisible ?? 0)/\(st?.fragmentTotal ?? 0) detail=[\(hud.debugNavDetailText)] nextTitle=[\(hud.debugNextTitleText)] nextBtn=[\(hud.debugNextButtonTitle)]"
    }

    func hudDebugNextView(_ completion: @escaping (String) -> Void) { hud?.debugNextView(completion) ?? completion("no-hud") }

    func debugHUDInfo() -> String {
        "hud=\(hud != nil && hud?.isHidden == false) splitX=\(Int(splitView.subviews.first?.frame.width ?? -1)) page=\(hud.map { "\($0.index + 1)" } ?? "-") mode=\(presentationMode) previewW=\(Int(preview.frame.width)) hudW=\(Int(hud?.frame.width ?? -1)) paneW=\(Int(previewPane?.frame.width ?? -1))"
    }

    /// Replace the buffer without losing the caret or the running slide —
    /// used for note write-backs while presenting.
    func applyTextReplacementPreservingCaret(_ newText: String, quiet: Bool = false) {
        let selection = textView.selectedRange()
        let slide = presentationMode ? (hud?.index ?? currentCursorSlideIndex()) : currentCursorSlideIndex()
        suppressPreviewSync = true
        if quiet { suppressEditorSideEffects = true }
        applyTextReplacement(newText)
        let length = (newText as NSString).length
        textView.setSelectedRange(NSRange(location: min(selection.location, length), length: 0))
        if quiet { suppressEditorSideEffects = false }
        suppressPreviewSync = false
        if quiet { return }
        if presentationMode {
            // The rebuild fires slidechanged for slide 0 while it reloads;
            // ignore stragglers briefly so the presented page cannot regress.
            ignoreSlideEventsUntil = Date().addingTimeInterval(0.8)
            preview.evaluateJavaScript("Reveal.slide(\(slide))", completionHandler: nil)
        } else {
            jumpOverride = slide
            renderToPreview()
        }
    }

    func debugSetHUDNote(_ text: String) { hud?.debugSetNote(text) }
    func debugInsertHUDNote(_ text: String) { hud?.debugInsertNoteText(text) }
    func debugForceHUDUpdate() { updateHUD(index: hud?.index ?? 0, forceNotes: false) }
    func debugHUDNotesEditing() -> Bool { hud?.debugNotesIsFirstResponder ?? false }
    func debugHUDNotesEditingText() -> String { hud?.debugNotesEditingText ?? "" }
    func debugCommitHUDNotes() { hud?.commitNotesIfEditing() }
    var isHUDNotesEditing: Bool { hud?.debugNotesIsFirstResponder ?? false }
    func commitHUDNotesAndReturnToPreview() {
        hud?.commitNotesIfEditing(returnFocus: true)
    }
    func commitPendingHUDNoteIfNeeded() {
        hud?.commitNotesIfEditing(returnFocus: false)
    }

    func debugRenderCount() -> Int { renderCount }

    func debugHUDNotes() -> String { hud?.debugNotesInfo() ?? "no-hud" }

    var presentationIndex: Int { hud?.index ?? currentCursorSlideIndex() }

    func debugMovePreview(to index: Int) {
        preview.evaluateJavaScript("Reveal.slide(\(index))", completionHandler: nil)
    }

    private func rebuildOutline() {
        if isPDFMode, let pdf = AppModel.shared.document?.pdfDeck {
            outlineItems = []
            pdfOutlinePages = []
            if !pdf.outlineEntries.isEmpty {
                for e in pdf.outlineEntries {
                    let indent = String(repeating: "  ", count: max(0, e.level))
                    outlineItems.append((title: indent + e.title, offset: 0))
                    pdfOutlinePages.append(e.pageIndex)
                }
            } else {
                for i in 0..<pdf.pageCount {
                    outlineItems.append((title: L10n.t("第 \(i + 1) 页", "Page \(i + 1)"), offset: 0))
                    pdfOutlinePages.append(i)
                }
            }
            outlineTable?.reloadData()
            selectPDFOutlineRow(pageIndex: previewSlideIndex)
            return
        }
        pdfOutlinePages = []
        let themeID = frontmatterParts(textView.string).theme.lowercased()
        thumbIsLight = ["white", "beige", "sky", "serif", "simple", "solarized", "default", "gaia"].contains(themeID)
        outlineItems = MarkdownPipeline.slideTitles(in: textView.string)
        outlineTable?.reloadData()
        selectOutlineRow(currentCursorSlideIndex())
    }

    private func selectOutlineRow(_ index: Int) {
        guard let table = outlineTable, outlineItems.indices.contains(index) else { return }
        if table.selectedRow == index { return }
        syncingOutline = true
        table.selectRowIndexes(IndexSet(integer: index), byExtendingSelection: false)
        table.scrollRowToVisible(index)
        syncingOutline = false
    }

    private func selectPDFOutlineRow(pageIndex: Int) {
        guard let table = outlineTable,
              let row = pdfOutlinePages.firstIndex(of: pageIndex) else { return }
        if table.selectedRow == row { return }
        syncingOutline = true
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
        syncingOutline = false
    }


    // MARK: - Sidebar deck tree

    @objc private func sidebarSegmentChanged(_ sender: NSSegmentedControl) {
        let library = sender.selectedSegment == 1
        outlineScroll?.isHidden = library
        deckScroll?.isHidden = !library
        if library { reloadDeckTree() }
    }

    private func libraryRootURL() -> URL { AppModel.shared.libraryRootURL() }

    func reloadDeckTree() {
        deckRoot = DeckNode(url: libraryRootURL(), isDirectory: true)
        deckOutline?.reloadData()
    }

    @objc private func refreshDeckTree() {
        deckRoot?.invalidate()
        reloadDeckTree()
    }

    @objc private func chooseLibraryRootMenu() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.t("设为演示库", "Use as Library")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        AppModel.shared.setLibraryRoot(url)
        reloadDeckTree()
    }

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        (item as? DeckNode)?.children.count ?? (deckRoot?.children.count ?? 0)
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        (item as? DeckNode)?.isDirectory == true
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        (item as? DeckNode)?.children[index] ?? deckRoot!.children[index]
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? DeckNode else { return nil }
        let id = NSUserInterfaceItemIdentifier("deckCell")
        let cell: NSTableCellView
        if let reused = outlineView.makeView(withIdentifier: id, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = id
            let image = NSImageView()
            image.translatesAutoresizingMaskIntoConstraints = false
            let label = NSTextField(labelWithString: "")
            label.translatesAutoresizingMaskIntoConstraints = false
            label.lineBreakMode = .byTruncatingMiddle
            label.font = .systemFont(ofSize: 12)
            cell.addSubview(image)
            cell.addSubview(label)
            cell.imageView = image
            cell.textField = label
            NSLayoutConstraint.activate([
                image.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                image.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
                image.widthAnchor.constraint(equalToConstant: 14),
                image.heightAnchor.constraint(equalToConstant: 14),
                label.leadingAnchor.constraint(equalTo: image.trailingAnchor, constant: 5),
                label.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                label.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        cell.textField?.stringValue = node.url.lastPathComponent
        cell.textField?.textColor = node.isDirectory ? .labelColor : .systemBlue
        cell.imageView?.image = NSImage(systemSymbolName: node.isDirectory ? "folder" : "doc.richtext",
                                        accessibilityDescription: nil)
        cell.imageView?.contentTintColor = node.isDirectory ? .systemBlue : .secondaryLabelColor
        return cell
    }

    func outlineViewSelectionDidChange(_ notification: Notification) {
        guard notification.object as? NSOutlineView === deckOutline else { return }
        guard let outline = deckOutline, outline.selectedRow >= 0,
              let node = outline.item(atRow: outline.selectedRow) as? DeckNode, !node.isDirectory else { return }
        AppModel.shared.openPath(node.url.path)
    }

    func debugShowLibraryTab() {
        sidebarSegment?.selectedSegment = 1
        if let seg = sidebarSegment { sidebarSegmentChanged(seg) }
    }

    func debugSidebarVisible() -> Bool { sideView?.isHidden == false && sideView?.superview != nil }

    func debugDeckCount() -> Int {
        reloadDeckTree()
        return deckRoot?.children.count ?? -1
    }

    @objc private func libraryChanged() { reloadDeckTree() }

    private func restoreSidebarAfterPresentation() {
        updateSidebarHeaderButton()
        presentTopBar?.setSidebar(visible: true, available: true)
        sidebarSegment?.isHidden = false
        sidebarPlus?.isHidden = false
        sidebarCollapse?.isHidden = false
        outlineTopCompact?.isActive = false
        outlineTopRegular?.isActive = true
        if savedOutlineVisible {
            outlineVisible = true
            sideView?.isHidden = false
            outlineWidth?.constant = 236
            outlineScroll?.isHidden = sidebarSegment?.selectedSegment == 1
            deckScroll?.isHidden = sidebarSegment?.selectedSegment != 1
        } else {
            outlineVisible = false
            sideView?.isHidden = true
            outlineWidth?.constant = 0
        }
    }

    @objc func toggleOutline() {
        outlineVisible.toggle()
        if !presentationMode {
            SettingsStore.sidebarVisible = outlineVisible
        }
        sideView?.isHidden = !outlineVisible
        outlineWidth?.constant = outlineVisible ? (presentationMode ? 168 : 236) : 0
        updateSidebarHeaderButton()
        if presentationMode {
            presentTopBar?.setSidebar(visible: outlineVisible, available: !isPDFMode)
        }
    }

    @objc func togglePresentationSidebar() {
        guard presentationMode, !isPDFMode else { return }
        outlineVisible.toggle()
        SettingsStore.presentationSidebarVisible = outlineVisible
        sideView?.isHidden = !outlineVisible
        outlineWidth?.constant = outlineVisible ? 168 : 0
        sidebarSegment?.isHidden = true
        sidebarPlus?.isHidden = true
        sidebarCollapse?.isHidden = true
        outlineTopRegular?.isActive = false
        outlineTopCompact?.isActive = true
        outlineScroll?.isHidden = false
        deckScroll?.isHidden = true
        updateSidebarHeaderButton()
        presentTopBar?.setSidebar(visible: outlineVisible, available: true)
    }

    func toggleFocusMode() {
        guard let sv = splitView else { return }
        if !focusMode {
            savedSplitPosition = sv.subviews.first?.frame.width ?? savedSplitPosition
            sv.setPosition(sv.bounds.width, ofDividerAt: 0)
            if outlineVisible { toggleOutline() }
            let width = sv.bounds.width
            textView.textContainerInset = NSSize(width: max(40, (width - 760) / 2), height: 28)
            focusMode = true
            updateEditorDockInset()
            layoutEditorDock()
        } else {
            sv.setPosition(savedSplitPosition, ofDividerAt: 0)
            textView.textContainerInset = NSSize(width: 12, height: 14)
            focusMode = false
            updateEditorDockInset()
            layoutEditorDock()
        }
    }

    /// Spell checking / editor preferences that can change at runtime.
    func applyEditorSettings() {
        textView.isContinuousSpellCheckingEnabled = SettingsStore.spellCheck
        textView.isAutomaticSpellingCorrectionEnabled = SettingsStore.spellCheck
        textView.isGrammarCheckingEnabled = SettingsStore.spellCheck
    }

    /// Completion source for frontmatter keys/values (Esc triggers it).
    func textView(_ textView: NSTextView, completions words: [String],
                  forPartialWordRange charRange: NSRange,
                  indexOfSelectedItem index: UnsafeMutablePointer<Int>?) -> [String] {
        guard textView === self.textView else { return words }
        let themes = DeckTemplates.themes().map(\.id)
        let transitions = DeckTemplates.transitions.map(\.id)
        if let candidates = MarkdownEditing.frontmatterCompletions(
            in: textView.string,
            caretOffset: charRange.location + charRange.length,
            themeIDs: themes,
            transitionIDs: transitions) {
            index?.pointee = -1
            return candidates
        }
        if let candidates = MarkdownEditing.muyanCompletions(
            in: textView.string,
            caretOffset: charRange.location + charRange.length) {
            index?.pointee = -1
            return candidates
        }
        return words
    }

    // MARK: - export (PDF / image sequence)

    enum ExportError: LocalizedError {
        case emptyDeck
        case snapshotFailed
        var errorDescription: String? { "export failed" }
    }

    /// Export presenter notes as a plain-text script (Marp `--notes` style).
    @discardableResult
    func exportNotesTXT(to url: URL) -> Int {
        guard let doc = AppModel.shared.document, !doc.isPDF else { return 0 }
        let base = doc.fileURL.deletingPathExtension().lastPathComponent
        try? MarkdownExports.writeNotes(deck: doc.deck, title: base, to: url)
        return doc.deck.slides.count
    }

    func exportStandaloneHTML(to url: URL) throws -> Int {
        guard let doc = AppModel.shared.document, !doc.isPDF else { throw ExportError.emptyDeck }
        return try StandaloneHTMLExporter.export(deck: doc.deck,
            title: doc.fileURL.deletingPathExtension().lastPathComponent, to: url)
    }

    func presentExportStandaloneHTML() {
        guard let doc = AppModel.shared.document, !doc.isPDF, !doc.deck.slides.isEmpty else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = doc.fileURL.deletingPathExtension().lastPathComponent + ".html"
        panel.allowedContentTypes = [.html]
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            do {
                let n = try self?.exportStandaloneHTML(to: url) ?? 0
                self?.reportExport(.success(n), url: url)
            } catch {
                self?.reportExport(.failure(error), url: url)
            }
        }
    }

    func presentExportNotesTXT() {
        guard let doc = AppModel.shared.document, !doc.isPDF, !doc.deck.slides.isEmpty else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = doc.fileURL.deletingPathExtension().lastPathComponent + "-notes.txt"
        panel.allowedContentTypes = [.plainText]
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            let n = self?.exportNotesTXT(to: url) ?? 0
            self?.reportExport(.success(n), url: url)
        }
    }

    @discardableResult
    func startLANShare() -> [String]? {
        guard let doc = AppModel.shared.document, !doc.isPDF, !doc.deck.slides.isEmpty else { return nil }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("muyan-share-\(UUID().uuidString).html")
        do {
            let base = doc.fileURL.deletingPathExtension().lastPathComponent
            _ = try StandaloneHTMLExporter.export(deck: doc.deck, title: base, to: tmp)
            let data = try Data(contentsOf: tmp)
            try? FileManager.default.removeItem(at: tmp)
            let html = String(decoding: data, as: UTF8.self)
            let sharedHTML = LANShareServer.injectFollowSync(html: html)
            stopLANShare()
            let server = LANShareServer(html: Data(sharedHTML.utf8))
            server.stateProvider = { [lanShareState] in lanShareState.json() }
            let info = try server.start()
            lanShareServer = server
            let ips = LANShareServer.localIPv4Addresses()
            let hosts = ips.isEmpty ? ["127.0.0.1"] : ips
            return hosts.map { "http://\($0):\(info.port)/s/\(info.token)/" }
        } catch {
            return nil
        }
    }

    func stopLANShare() {
        lanShareServer?.stop()
        lanShareServer = nil
    }

    private func qrImage(for string: String) -> NSImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(string.data(using: .utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let output = filter.outputImage else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let rep = NSCIImageRep(ciImage: scaled)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }

    func presentLANShare() {
        guard let urls = startLANShare() else {
            let alert = NSAlert()
            alert.messageText = L10n.t("无法开启局域网分享", "Could not start LAN share")
            alert.informativeText = L10n.t("请确认当前是 Markdown 演示且本机网络可用。", "Make sure the current deck is Markdown and the network is up.")
            if let window { alert.beginSheetModal(for: window) }
            return
        }
        let alert = NSAlert()
        alert.messageText = L10n.t("局域网分享已开启", "LAN share is on")
        alert.informativeText = L10n.t("同一 Wi-Fi 下用手机/电脑浏览器打开（链接含随机访问令牌，页面会跟随主讲翻页，停止分享即失效）：", "Open in a phone/computer browser on the same Wi-Fi (token-protected; follows presenter slides; stops when sharing ends):")
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 460, height: 200))
        let imageView = NSImageView(frame: NSRect(x: 8, y: 10, width: 190, height: 190))
        imageView.image = qrImage(for: urls[0])
        imageView.imageScaling = .scaleProportionallyUpOrDown
        container.addSubview(imageView)
        let field = NSTextField(wrappingLabelWithString: urls.joined(separator: "\n"))
        field.frame = NSRect(x: 210, y: 12, width: 242, height: 176)
        field.isSelectable = true
        field.font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        container.addSubview(field)
        alert.accessoryView = container
        alert.addButton(withTitle: L10n.t("好", "OK"))
        alert.addButton(withTitle: L10n.t("停止分享", "Stop Sharing"))
        alert.beginSheetModal(for: window!) { [weak self] resp in
            if resp == .alertSecondButtonReturn { self?.stopLANShare() }
        }
    }

    func presentSmartNotesDraft() {
        guard let doc = AppModel.shared.document, !doc.isPDF else { return }
        let base = doc.fileURL.deletingPathExtension().lastPathComponent
        let draft = SmartNotes.draft(for: doc.deck, title: base)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(draft, forType: .string)
        let alert = NSAlert()
        alert.messageText = L10n.t("备注草稿已生成并复制到剪贴板", "Speaker-note drafts copied to clipboard")
        alert.informativeText = draft
        if let window { alert.beginSheetModal(for: window) }
    }

    func preflightIssues() -> [PreflightIssue] {
        guard let doc = AppModel.shared.document, !doc.isPDF else { return [] }
        return DeckPreflight.check(text: textView.string, fileURL: doc.fileURL,
                                   overflowSlides: overflowSlides, deck: doc.deck)
    }

    func preflightIssuesWithTypography(_ completion: @escaping ([PreflightIssue]) -> Void) {
        guard let doc = AppModel.shared.document, !doc.isPDF else { completion([]); return }
        let base = preflightIssues()
        preview.typographyIssues { extra in
            DispatchQueue.main.async { completion(base + extra) }
        }
    }

    private func showPreflightAlert(_ issues: [PreflightIssue]) {
        let alert = NSAlert()
        alert.messageText = issues.isEmpty
            ? L10n.t("导出前体检通过", "Preflight passed")
            : L10n.t("发现 \(issues.count) 项问题", "\(issues.count) issues found")
        alert.informativeText = DeckPreflight.reportText(issues)
        let overflowCount = overflowSlides.count
        let hasSizeFix = MarkdownPipeline.fixMuyanSizeQuotes(in: textView.string) != textView.string
        let hasBgFix = MarkdownPipeline.fixMuyanBackgroundConflicts(in: textView.string) != textView.string
        let hasEnumFix = PreflightRepair.fixInvalidEnums(in: textView.string) != textView.string
        let fixCount = overflowCount + (hasSizeFix ? 1 : 0) + (hasBgFix ? 1 : 0) + (hasEnumFix ? 1 : 0)
        if fixCount > 0 {
            alert.addButton(withTitle: L10n.t("一键修复 \(fixCount) 项", "Fix \(fixCount) automatically"))
        }
        guard let window else { return }
        alert.beginSheetModal(for: window) { [weak self] response in
            guard let self else { return }
            let fixButton: NSApplication.ModalResponse = fixCount > 0 ? .alertSecondButtonReturn : .alertFirstButtonReturn
            if fixCount > 0, response == fixButton {
                self.applyAutoFixes()
            }
        }
    }

    private func applyAutoFixes() {
        var text = MarkdownPipeline.fixMuyanSizeQuotes(in: textView.string)
        text = MarkdownPipeline.fixMuyanBackgroundConflicts(in: text)
        text = PreflightRepair.fixInvalidEnums(in: text)
        for idx in overflowSlides.sorted() {
            text = MarkdownPipeline.setAutoScaling(slideIndex: idx, enabled: true, in: text)
        }
        applySlideMetaText(text)
        renderToPreview()
    }

    func presentPreflight() {
        guard let doc = AppModel.shared.document, !doc.isPDF else { return }
        preflightIssuesWithTypography { [weak self] issues in
            self?.showPreflightAlert(issues)
        }
    }

    func exportEditablePPTX(to url: URL) throws -> Int {
        guard let doc = AppModel.shared.document, !doc.isPDF else { throw ExportError.emptyDeck }
        let theme = (doc.deck.config["theme"]?.value as? String) ?? "black"
        let base = doc.fileURL.deletingPathExtension().lastPathComponent
        return try PPTXExporter.writeEditable(deck: doc.deck, theme: theme, to: url, title: base)
    }

    func presentExportEditablePPTX() {
        guard lastSlideCount > 0 else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + "-editable.pptx"
        if let type = UTType(filenameExtension: "pptx") { panel.allowedContentTypes = [type] }
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            do {
                let n = try self?.exportEditablePPTX(to: url) ?? 0
                self?.reportExport(.success(n), url: url)
            } catch {
                self?.reportExport(.failure(error), url: url)
            }
        }
    }

    func presentExportPPTX() {
        guard lastSlideCount > 0 else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + ".pptx"
        if let type = UTType(filenameExtension: "pptx") { panel.allowedContentTypes = [type] }
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.exportSlides(asPDF: false, to: url, asPPTX: true) { result in
                self?.reportExport(result, url: url)
            }
        }
    }

    /// Export the active theme's resolved CSS (with inheritance inlined) so it
    /// can be shared/imported as a custom theme in another install.
    @discardableResult
    func exportCurrentThemeCSS(to url: URL) -> Bool {
        guard let doc = AppModel.shared.document else { return false }
        let theme = (doc.deck.config["theme"]?.value as? String) ?? "black"
        guard let css = DeckTemplates.resolvedThemeCSS(id: theme) else { return false }
        do { try css.write(to: url, atomically: true, encoding: .utf8); return true } catch { return false }
    }

    func presentExportThemeCSS() {
        guard let doc = AppModel.shared.document else { return }
        let theme = (doc.deck.config["theme"]?.value as? String) ?? "black"
        let panel = NSSavePanel()
        panel.nameFieldStringValue = theme + ".css"
        if let cssType = UTType(filenameExtension: "css") { panel.allowedContentTypes = [cssType] }
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            let ok = self?.exportCurrentThemeCSS(to: url) ?? false
            let alert = NSAlert()
            alert.messageText = ok ? L10n.t("主题导出完成", "Theme exported") : L10n.t("主题导出失败", "Theme export failed")
            alert.informativeText = url.path
            alert.beginSheetModal(for: self?.window ?? NSWindow())
        }
    }

    /// Export a complete package into `dir`: standalone HTML, speaker-notes
    /// TXT, PDF handout (notes + outlines) and PNG image sequence.
    func exportBatch(to dir: URL, completion: @escaping (Result<Int, Error>) -> Void) {
        guard let doc = AppModel.shared.document, !doc.isPDF, !doc.deck.slides.isEmpty else {
            completion(.failure(ExportError.emptyDeck)); return
        }
        let fm = FileManager.default
        let base = doc.fileURL.deletingPathExtension().lastPathComponent
        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            _ = try StandaloneHTMLExporter.export(deck: doc.deck, title: base, to: dir.appendingPathComponent(base + ".html"))
            try MarkdownExports.writeNotes(deck: doc.deck, title: base, to: dir.appendingPathComponent(base + "-notes.txt"))
        } catch {
            completion(.failure(error)); return
        }
        let pdfURL = dir.appendingPathComponent(base + "-handout.pdf")
        let imagesDir = dir.appendingPathComponent(base + "-images")
        self.exportSlides(asPDF: true, to: pdfURL, includeNotes: true) { pdfResult in
            MainActor.assumeIsolated {
                switch pdfResult {
                case .failure(let err):
                    completion(.failure(err))
                case .success:
                    self.exportSlides(asPDF: false, to: imagesDir) { imgResult in
                        MainActor.assumeIsolated {
                            switch imgResult {
                            case .failure(let err): completion(.failure(err))
                            case .success: completion(.success(4))
                            }
                        }
                    }
                }
            }
        }
    }

    func presentBatchExport() {
        guard let doc = AppModel.shared.document, !doc.isPDF, !doc.deck.slides.isEmpty else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = L10n.t("导出到此文件夹", "Export Here")
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let dir = panel.url else { return }
            self?.exportBatch(to: dir) { result in
                MainActor.assumeIsolated {
                    let alert = NSAlert()
                    switch result {
                    case .success(let n):
                        alert.messageText = L10n.t("批量导出完成", "Batch export finished")
                        alert.informativeText = L10n.t("\(n) 项（HTML / 备注 TXT / PDF / PNG）→ \(dir.path)", "\(n) files (HTML / notes TXT / PDF / PNG) → \(dir.path)")
                    case .failure(let error):
                        alert.messageText = L10n.t("批量导出失败", "Batch export failed")
                        alert.informativeText = error.localizedDescription
                    }
                    alert.beginSheetModal(for: self?.window ?? NSWindow())
                }
            }
        }
    }

    func presentExportPDFWithNotes() {
        guard lastSlideCount > 0 else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + "-handout.pdf"
        panel.allowedContentTypes = [.pdf]
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.exportSlides(asPDF: true, to: url, includeNotes: true) { result in
                self?.reportExport(result, url: url)
            }
        }
    }

    func presentExportPDFWithFragments() {
        guard lastSlideCount > 0 else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + "-fragments.pdf"
        panel.allowedContentTypes = [.pdf]
        panel.beginSheetModal(for: window!) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.exportSlides(asPDF: true, to: url, separateFragments: true) { result in
                self?.reportExport(result, url: url)
            }
        }
    }

    /// Parse a 1-based slide range like "1,3-5,8". Returns 0-based indices.
    nonisolated static func parseSlideRange(_ spec: String, total: Int) -> [Int]? {
        guard total > 0 else { return nil }
        var result: [Int] = []
        var seen = Set<Int>()
        let parts = spec.replacingOccurrences(of: "，", with: ",").split(separator: ",")
        guard !parts.isEmpty else { return nil }
        for raw in parts {
            let token = raw.trimmingCharacters(in: .whitespaces)
            if token.isEmpty { continue }
            if token.contains("-") {
                let bounds = token.split(separator: "-", omittingEmptySubsequences: false)
                guard bounds.count == 2, let a = Int(bounds[0]), let b = Int(bounds[1]), a <= b else { return nil }
                let lo = max(1, a), hi = min(total, b)
                if lo <= hi { for n in lo...hi where seen.insert(n).inserted { result.append(n - 1) } }
            } else {
                guard let n = Int(token), n >= 1, n <= total else { return nil }
                if seen.insert(n).inserted { result.append(n - 1) }
            }
        }
        return result.isEmpty ? nil : result.sorted()
    }

    func presentExportPDFRange() {
        guard lastSlideCount > 0 else { return }
        let alert = NSAlert()
        alert.messageText = L10n.t("导出 PDF（指定页码范围）", "Export PDF (Slide Range)")
        alert.informativeText = L10n.t("输入页码范围，例如 1,3-5,8（当前共 \(lastSlideCount) 页）", "Enter a range like 1,3-5,8 (total \(lastSlideCount) slides)")
        let input = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        input.stringValue = "1-\(lastSlideCount)"
        alert.accessoryView = input
        alert.addButton(withTitle: L10n.t("继续", "Continue"))
        alert.addButton(withTitle: L10n.t("取消", "Cancel"))
        guard let window else { return }
        alert.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .alertFirstButtonReturn, let self else { return }
            guard let indices = Self.parseSlideRange(input.stringValue, total: self.lastSlideCount) else {
                let warn = NSAlert()
                warn.messageText = L10n.t("页码范围无效", "Invalid slide range")
                warn.informativeText = L10n.t("请使用 1,3-5 这样的格式", "Use a format like 1,3-5")
                warn.beginSheetModal(for: window)
                return
            }
            let panel = NSSavePanel()
            panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + "-range.pdf"
            panel.allowedContentTypes = [.pdf]
            panel.beginSheetModal(for: window) { [weak self] r2 in
                guard r2 == .OK, let url = panel.url else { return }
                self?.exportSlideRange(asPDF: true, to: url, indices: indices) { result in
                    self?.reportExport(result, url: url)
                }
            }
        }
    }

    func exportSlideRange(asPDF: Bool, to destination: URL, indices: [Int], completion: @escaping (Result<Int, Error>) -> Void) {
        let total = lastSlideCount
        let valid = indices.filter { $0 >= 0 && $0 < total }
        guard !valid.isEmpty else { completion(.failure(ExportError.emptyDeck)); return }
        preview.evaluateJavaScript("Reveal.getConfig().transition") { value, _ in
            MainActor.assumeIsolated {
                let originalTransition = (value as? String) ?? "slide"
                self.preview.evaluateJavaScript("Reveal.configure({transition:'none'})") { _, _ in
                    MainActor.assumeIsolated {
                        self.rangeExportStep(0, indices: valid, images: [], map: [], destination: destination,
                                             originalTransition: originalTransition, completion: completion)
                    }
                }
            }
        }
    }

    private func rangeExportStep(_ pos: Int, indices: [Int], images: [NSImage], map: [Int],
                                 destination: URL, originalTransition: String,
                                 completion: @escaping (Result<Int, Error>) -> Void) {
        if pos >= indices.count {
            preview.evaluateJavaScript("Reveal.configure({transition:'\(originalTransition)'})", completionHandler: nil)
            do {
                let n = try writeExport(images: images, asPDF: true, to: destination, includeNotes: false, asPPTX: false, pageSlideMap: map)
                completion(.success(n))
            } catch { completion(.failure(error)) }
            return
        }
        let idx = indices[pos]
        preview.evaluateJavaScript("Reveal.slide(\(idx), 0)") { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                MainActor.assumeIsolated {
                    let cfg = WKSnapshotConfiguration()
                    let w = self.preview.bounds.width
                    let h = w / max(0.25, self.currentPreviewAspect)
                    let y = max(0, (self.preview.bounds.height - h) / 2)
                    cfg.rect = NSRect(x: 0, y: y, width: w, height: h)
                    cfg.snapshotWidth = NSNumber(value: 1280)
                    self.preview.takeSnapshot(with: cfg) { image, _ in
                        MainActor.assumeIsolated {
                            var next = images
                            if let image { next.append(image) }
                            var nextMap = map
                            nextMap.append(idx)
                            self.rangeExportStep(pos + 1, indices: indices, images: next, map: nextMap,
                                                 destination: destination, originalTransition: originalTransition, completion: completion)
                        }
                    }
                }
            }
        }
    }

    func presentExportCurrentSlidePNG() {
        guard lastSlideCount > 0 else { return }
        let panel = NSSavePanel()
        panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + "-slide.png"
        if let type = UTType(filenameExtension: "png") { panel.allowedContentTypes = [type] }
        guard let window else { return }
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK, let url = panel.url, let self else { return }
            let cfg = WKSnapshotConfiguration()
            let w = self.preview.bounds.width
            let h = w / max(0.25, self.currentPreviewAspect)
            let y = max(0, (self.preview.bounds.height - h) / 2)
            cfg.rect = NSRect(x: 0, y: y, width: w, height: h)
            cfg.snapshotWidth = NSNumber(value: 1280)
            self.preview.takeSnapshot(with: cfg) { image, _ in
                MainActor.assumeIsolated {
                    guard let image, let tiff = image.tiffRepresentation,
                          let rep = NSBitmapImageRep(data: tiff),
                          let png = rep.representation(using: .png, properties: [:]) else {
                        self.reportExport(.failure(ExportError.snapshotFailed), url: url)
                        return
                    }
                    do {
                        try png.write(to: url)
                        self.reportExport(.success(1), url: url)
                    } catch { self.reportExport(.failure(error), url: url) }
                }
            }
        }
    }

    func presentExport(asPDF: Bool) {
        guard lastSlideCount > 0 else { return }
        if asPDF {
            let panel = NSSavePanel()
            panel.nameFieldStringValue = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "deck") + ".pdf"
            panel.allowedContentTypes = [.pdf]
            panel.beginSheetModal(for: window!) { [weak self] resp in
                guard resp == .OK, let url = panel.url else { return }
                self?.exportSlides(asPDF: true, to: url) { result in self?.reportExport(result, url: url) }
            }
        } else {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.prompt = L10n.t("导出到此文件夹", "Export Here")
            panel.beginSheetModal(for: window!) { [weak self] resp in
                guard resp == .OK, let dir = panel.url else { return }
                self?.exportSlides(asPDF: false, to: dir) { result in self?.reportExport(result, url: dir) }
            }
        }
    }

    private func reportExport(_ result: Result<Int, Error>, url: URL) {
        let alert = NSAlert()
        switch result {
        case .success(let n):
            alert.messageText = L10n.t("导出完成", "Export finished")
            alert.informativeText = L10n.t("\(n) 页 → \(url.path)", "\(n) pages → \(url.path)")
        case .failure(let error):
            alert.messageText = L10n.t("导出失败", "Export failed")
            alert.informativeText = error.localizedDescription
        }
        alert.beginSheetModal(for: window!)
    }

    /// Render every slide off-screen and write PNGs (or one PDF) locally.
    /// Transitions are disabled during the run and restored afterwards.
    func exportSlides(asPDF: Bool, to destination: URL, includeNotes: Bool = false, asPPTX: Bool = false, separateFragments: Bool = false, completion: @escaping (Result<Int, Error>) -> Void) {
        if separateFragments && asPDF && !asPPTX {
            exportSlidesSeparateFragments(to: destination, includeNotes: includeNotes, completion: completion)
            return
        }
        preview.evaluateJavaScript("[Reveal.getTotalSlides(), Reveal.getConfig().transition]") { info, _ in
            MainActor.assumeIsolated {
                guard let arr = info as? [Any],
                      let total = (arr.first as? NSNumber)?.intValue, total > 0 else {
                    completion(.failure(ExportError.emptyDeck))
                    return
                }
                let originalTransition = (arr.last as? String) ?? "slide"
                self.preview.evaluateJavaScript("Reveal.configure({transition:'none'})") { _, _ in
                    MainActor.assumeIsolated {
                        self.exportStep(0, total: total, asPDF: asPDF, destination: destination,
                                        originalTransition: originalTransition, includeNotes: includeNotes,
                                        asPPTX: asPPTX, images: [], completion: completion)
                    }
                }
            }
        }
    }

    private func exportSlidesSeparateFragments(to destination: URL, includeNotes: Bool,
                                               completion: @escaping (Result<Int, Error>) -> Void) {
        preview.evaluateJavaScript("[Reveal.getTotalSlides(), Reveal.getConfig().transition]") { info, _ in
            MainActor.assumeIsolated {
                guard let arr = info as? [Any],
                      let total = (arr.first as? NSNumber)?.intValue, total > 0 else {
                    completion(.failure(ExportError.emptyDeck))
                    return
                }
                let originalTransition = (arr.last as? String) ?? "slide"
                let restoreEditing = !AppModel.shared.isPresenting
                self.preview.setEditingPreview(false)
                self.preview.evaluateJavaScript("Reveal.configure({transition:'none'})") { _, _ in
                    MainActor.assumeIsolated {
                        self.separateSlideStep(0, total: total, images: [], pageMap: [],
                                               destination: destination, originalTransition: originalTransition,
                                               includeNotes: includeNotes, restoreEditing: restoreEditing,
                                               completion: completion)
                    }
                }
            }
        }
    }

    private func separateSlideStep(_ index: Int, total: Int, images: [NSImage], pageMap: [Int],
                                   destination: URL, originalTransition: String, includeNotes: Bool,
                                   restoreEditing: Bool, completion: @escaping (Result<Int, Error>) -> Void) {
        if index >= total {
            preview.evaluateJavaScript("Reveal.configure({transition:'\(originalTransition)'})", completionHandler: nil)
            if restoreEditing { preview.setEditingPreview(true) }
            do {
                let n = try writeExport(images: images, asPDF: true, to: destination,
                                        includeNotes: includeNotes, asPPTX: false, pageSlideMap: pageMap)
                completion(.success(n))
            } catch {
                completion(.failure(error))
            }
            return
        }
        preview.evaluateJavaScript("Reveal.slide(\(index), 0)") { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.30) {
                MainActor.assumeIsolated {
                    self.preview.evaluateJavaScript("(function(){var s=Reveal.getCurrentSlide();return JSON.stringify({hidden:!!(s&&s.getAttribute('data-visibility')==='hidden'),n:s?Array.prototype.slice.call(s.querySelectorAll('.fragment:not(.disabled)')).length:0});})()") { result, _ in
                        MainActor.assumeIsolated {
                            let str = (result as? String) ?? ""
                            if str.contains("\"hidden\":true") {
                                self.separateSlideStep(index + 1, total: total, images: images, pageMap: pageMap,
                                                       destination: destination, originalTransition: originalTransition,
                                                       includeNotes: includeNotes, restoreEditing: restoreEditing, completion: completion)
                                return
                            }
                            self.separateNativeFragmentStep(slideIndex: index, total: total, images: images, pageMap: pageMap,
                                                            destination: destination, originalTransition: originalTransition,
                                                            includeNotes: includeNotes, restoreEditing: restoreEditing,
                                                            completion: completion)
                        }
                    }
                }
            }
        }
    }

    private func separateNativeFragmentStep(slideIndex: Int, total: Int, images: [NSImage], pageMap: [Int],
                                            destination: URL, originalTransition: String, includeNotes: Bool,
                                            restoreEditing: Bool, completion: @escaping (Result<Int, Error>) -> Void) {
        let cfg = WKSnapshotConfiguration()
        let w = self.preview.bounds.width
        let h = w / max(0.25, self.currentPreviewAspect)
        let y = max(0, (self.preview.bounds.height - h) / 2)
        cfg.rect = NSRect(x: 0, y: y, width: w, height: h)
        cfg.snapshotWidth = NSNumber(value: 1280)
        self.preview.takeSnapshot(with: cfg) { image, _ in
            MainActor.assumeIsolated {
                var next = images
                if let image { next.append(image) }
                var map = pageMap
                map.append(slideIndex)
                self.preview.evaluateJavaScript("(function(){try{return !!(Reveal.availableFragments().next);}catch(e){return false;}})()") { result, _ in
                    MainActor.assumeIsolated {
                        let hasNext = (result as? Bool) ?? ((result as? NSNumber)?.boolValue ?? false)
                        if hasNext {
                            self.preview.evaluateJavaScript("Reveal.next()") { _, _ in
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                                    MainActor.assumeIsolated {
                                        self.separateNativeFragmentStep(slideIndex: slideIndex, total: total, images: next, pageMap: map,
                                                                        destination: destination, originalTransition: originalTransition,
                                                                        includeNotes: includeNotes, restoreEditing: restoreEditing,
                                                                        completion: completion)
                                    }
                                }
                            }
                        } else {
                            self.separateSlideStep(slideIndex + 1, total: total, images: next, pageMap: map,
                                                   destination: destination, originalTransition: originalTransition,
                                                   includeNotes: includeNotes, restoreEditing: restoreEditing,
                                                   completion: completion)
                        }
                    }
                }
            }
        }
    }

    private func separateFragmentStep(slideIndex: Int, fragmentStep: Int, fragmentTotal: Int, total: Int,
                                      images: [NSImage], pageMap: [Int], destination: URL,
                                      originalTransition: String, includeNotes: Bool, restoreEditing: Bool,
                                      completion: @escaping (Result<Int, Error>) -> Void) {
        if fragmentStep > fragmentTotal {
            separateSlideStep(slideIndex + 1, total: total, images: images, pageMap: pageMap,
                              destination: destination, originalTransition: originalTransition,
                              includeNotes: includeNotes, restoreEditing: restoreEditing, completion: completion)
            return
        }
        let js = """
        (function(){
          var s=Reveal.getCurrentSlide(); if(!s) return 0;
          var fs=Array.prototype.slice.call(s.querySelectorAll('.fragment:not(.disabled)'));
          var n=\(fragmentStep);
          fs.forEach(function(el,i){ el.classList.toggle('visible', i < n); el.classList.remove('current-fragment'); });
          return fs.length;
        })()
        """
        preview.evaluateJavaScript(js) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                MainActor.assumeIsolated {
                    let cfg = WKSnapshotConfiguration()
                    let w = self.preview.bounds.width
                    let h = w / max(0.25, self.currentPreviewAspect)
                    let y = max(0, (self.preview.bounds.height - h) / 2)
                    cfg.rect = NSRect(x: 0, y: y, width: w, height: h)
                    cfg.snapshotWidth = NSNumber(value: 1280)
                    self.preview.takeSnapshot(with: cfg) { image, _ in
                        MainActor.assumeIsolated {
                            var next = images
                            if let image { next.append(image) }
                            var map = pageMap
                            map.append(slideIndex)
                            self.separateFragmentStep(slideIndex: slideIndex, fragmentStep: fragmentStep + 1,
                                                      fragmentTotal: fragmentTotal, total: total,
                                                      images: next, pageMap: map, destination: destination,
                                                      originalTransition: originalTransition, includeNotes: includeNotes,
                                                      restoreEditing: restoreEditing, completion: completion)
                        }
                    }
                }
            }
        }
    }

    private func exportStep(_ index: Int, total: Int, asPDF: Bool, destination: URL,
                            originalTransition: String, includeNotes: Bool, asPPTX: Bool = false, images: [NSImage],
                            completion: @escaping (Result<Int, Error>) -> Void) {
        if index >= total {
            preview.evaluateJavaScript("Reveal.configure({transition:'\(originalTransition)'})", completionHandler: nil)
            do {
                let n = try writeExport(images: images, asPDF: asPDF, to: destination, includeNotes: includeNotes, asPPTX: asPPTX)
                completion(.success(n))
            } catch {
                completion(.failure(error))
            }
            return
        }
        preview.evaluateJavaScript("Reveal.slide(\(index), 0)") { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) {
                MainActor.assumeIsolated {
                    self.preview.evaluateJavaScript("(function(){var s=Reveal.getCurrentSlide();return !!(s && s.getAttribute('data-visibility')==='hidden');})()") { hiddenResult, _ in
                        MainActor.assumeIsolated {
                            if (hiddenResult as? Bool) == true {
                                self.exportStep(index + 1, total: total, asPDF: asPDF, destination: destination,
                                                originalTransition: originalTransition, includeNotes: includeNotes,
                                                asPPTX: asPPTX, images: images, completion: completion)
                                return
                            }
                            self.exportSnapshotStep(index, total: total, asPDF: asPDF, destination: destination,
                                                    originalTransition: originalTransition, includeNotes: includeNotes,
                                                    asPPTX: asPPTX, images: images, completion: completion)
                        }
                    }
                }
            }
        }
    }

    private func exportSnapshotStep(_ index: Int, total: Int, asPDF: Bool, destination: URL,
                                    originalTransition: String, includeNotes: Bool, asPPTX: Bool = false, images: [NSImage],
                                    completion: @escaping (Result<Int, Error>) -> Void) {
        let cfg = WKSnapshotConfiguration()
                    // The pane is taller than 16:9; Reveal fits the slide to
                    // the width and letterboxes. Crop the central 16:9 band.
                    let w = self.preview.bounds.width
                    let h = w / max(0.25, self.currentPreviewAspect)
                    let y = max(0, (self.preview.bounds.height - h) / 2)
                    cfg.rect = NSRect(x: 0, y: y, width: w, height: h)
                    cfg.snapshotWidth = NSNumber(value: 1280)
                    self.preview.takeSnapshot(with: cfg) { image, _ in
                        MainActor.assumeIsolated {
                            var next = images
                            if let image { next.append(image) }
                            self.exportStep(index + 1, total: total, asPDF: asPDF, destination: destination,
                                            originalTransition: originalTransition, includeNotes: includeNotes,
                                            asPPTX: asPPTX, images: next, completion: completion)
                        }
                    }
    }

    private static func pdfOutlineTitle(for index: Int, slides: [Slide]) -> String {
        guard index < slides.count else { return "Slide \(index + 1)" }
        let html = slides[index].html
        if let re = try? NSRegularExpression(pattern: "<h[1-6][^>]*>([\\s\\S]*?)</h[1-6]>", options: .caseInsensitive),
           let m = re.firstMatch(in: html, range: NSRange(location: 0, length: (html as NSString).length)) {
            let raw = (html as NSString).substring(with: m.range(at: 1))
            let text = raw.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { return text }
        }
        return "Slide \(index + 1)"
    }

    private func writeExport(images: [NSImage], asPDF: Bool, to destination: URL, includeNotes: Bool = false, asPPTX: Bool = false, pageSlideMap: [Int]? = nil) throws -> Int {
        guard !images.isEmpty else { throw ExportError.snapshotFailed }
        let fm = FileManager.default
        if asPPTX {
            let base = AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "Muyan"
            let notes = (AppModel.shared.document?.deck.slides ?? []).map { $0.notes.joined(separator: "\n") }
            return try PPTXExporter.write(images: images, to: destination, title: base, notes: notes)
        }
        if asPDF {
            let doc = PDFDocument()
            let slides = AppModel.shared.document?.deck.slides ?? []
            let map = pageSlideMap ?? []
            for (i, image) in images.enumerated() {
                guard let page = PDFPage(image: image) else { continue }
                let slideIdx = i < map.count ? map[i] : i
                if includeNotes, slideIdx < slides.count {
                    let noteText = slides[slideIdx].notes.joined(separator: "\n\n")
                    if !noteText.isEmpty {
                        let bounds = page.bounds(for: .mediaBox)
                        let ann = PDFAnnotation(bounds: NSRect(x: max(4, bounds.width - 34), y: max(4, bounds.height - 34), width: 24, height: 24),
                                                forType: .text, withProperties: nil)
                        ann.contents = noteText
                        ann.userName = "Speaker Notes"
                        page.addAnnotation(ann)
                    }
                }
                doc.insert(page, at: doc.pageCount)
            }
            let root = PDFOutline()
            for i in 0..<doc.pageCount {
                guard let page = doc.page(at: i) else { continue }
                let item = PDFOutline()
                let slideIdx = i < map.count ? map[i] : i
                item.label = Self.pdfOutlineTitle(for: slideIdx, slides: slides)
                let bounds = page.bounds(for: .mediaBox)
                item.destination = PDFDestination(page: page, at: CGPoint(x: 0, y: bounds.height))
                root.insertChild(item, at: i)
            }
            doc.outlineRoot = root
            guard doc.write(to: destination) else { throw ExportError.snapshotFailed }
            return doc.pageCount
        }
        try fm.createDirectory(at: destination, withIntermediateDirectories: true)
        let base = (AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent) ?? "slide"
        for (i, image) in images.enumerated() {
            guard let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else { continue }
            let name = String(format: "%@-%02d.png", base, i + 1)
            try png.write(to: destination.appendingPathComponent(name))
        }
        return images.count
    }

    /// Smoke hook: run the outline drag path (reorder + apply).
    func debugDragMove(from: Int, to: Int) {
        let moved = MarkdownPipeline.moveSlide(from: from, to: to, in: textView.string)
        applyTextReplacement(moved)
    }

    func debugEval(_ js: String, completion: @escaping (String?) -> Void) {
        preview.evaluateJavaScript(js) { result, error in
            completion(error == nil ? (result as? String ?? String(describing: result)) : "ERR: \(error!)")
        }
    }

    func debugSnapshot(_ to: URL, completion: @escaping (Bool) -> Void) {
        preview.takeSnapshot(with: nil) { image, _ in
            guard let image, let tiff = image.tiffRepresentation,
                  let rep = NSBitmapImageRep(data: tiff),
                  let png = rep.representation(using: .png, properties: [:]) else {
                completion(false); return
            }
            try? png.write(to: to)
            print("SHOT: bounds=\(self.preview.bounds) image=\(image.size)")
            completion(true)
        }
    }

    func debugSpellState() -> String {
        "spell=\(textView.isContinuousSpellCheckingEnabled) correction=\(textView.isAutomaticSpellingCorrectionEnabled)"
    }

    func debugOutlineTitles() -> String {
        outlineItems.map(\.title).joined(separator: ",")
    }

    func debugMermaidCount(_ completion: @escaping (Int) -> Void) {
        preview.evaluateJavaScript("document.querySelectorAll('.mermaid svg').length") { result, _ in
            completion((result as? NSNumber)?.intValue ?? 0)
        }
    }

    func debugOutlineInfo() -> String {
        "outline=\(outlineItems.count) first=\(outlineItems.first?.title ?? "—")"
    }

    // MARK: - status bar

    func updateStatusBar() {
        if isPDFMode {
            refreshDiagnostics()
            let total = max(1, lastSlideCount)
            let page = min(previewSlideIndex + 1, total)
            savedPillLabel?.stringValue = "PDF"
            statusLabel.stringValue = L10n.t("PDF · 第 \(page)/\(total) 页 · 只读源文件",
                                              "PDF · Page \(page)/\(total) · Read-only source")
            return
        }
        refreshDiagnostics()
        let total = max(1, lastSlideCount)
        let page = min(currentCursorSlideIndex() + 1, total)
        let state: String
        if !SettingsStore.autosave {
            state = L10n.t("自动保存关闭", "Autosave off")
        } else if isDirty {
            state = L10n.t("未保存…", "Unsaved…")
        } else {
            state = L10n.t("已保存", "Saved")
        }
        if !isDirty {
            let f = DateFormatter(); f.dateFormat = "HH:mm"
            savedPillLabel?.stringValue = L10n.t("已保存 \(f.string(from: Date()))", "Saved \(f.string(from: Date()))")
        } else {
            savedPillLabel?.stringValue = L10n.t("未保存", "Unsaved")
        }
        let meta = lastThemeLabel.isEmpty ? "—" : "\(lastThemeLabel) · \(lastTransitionLabel)"
        var status = L10n.t(
            "第 \(page)/\(total) 页 · \(cachedWordCount) 字 · \(state) · \(meta)",
            "Slide \(page)/\(total) · \(cachedWordCount) words · \(state) · \(meta)")
        let health = layoutHealthStatus(at: currentCursorSlideIndex())
        if !health.isEmpty { status += " · " + health }
        statusLabel.stringValue = status
    }

    // MARK: - editing commands (menu / shortcuts)

    @discardableResult
    private func insertAtCaret(_ text: String) -> Int {
        let range = textView.selectedRange()
        if textView.shouldChangeText(in: range, replacementString: text) {
            textView.textStorage?.replaceCharacters(in: range, with: text)
            textView.didChangeText()
        }
        let caret = range.location + (text as NSString).length
        textView.setSelectedRange(NSRange(location: caret, length: 0))
        return range.location
    }

    private func applyWrap(_ result: MarkdownEditing.WrapResult) {
        applyTextReplacement(result.text)
        textView.setSelectedRange(result.selection)
    }

    @objc func boldSelection() {
        applyWrap(MarkdownEditing.bold(textView.string, range: textView.selectedRange()))
    }

    @objc func italicSelection() {
        applyWrap(MarkdownEditing.italic(textView.string, range: textView.selectedRange()))
    }

    @objc func codeSelection() {
        applyWrap(MarkdownEditing.code(textView.string, range: textView.selectedRange()))
    }

    @objc func linkSelection() {
        applyWrap(MarkdownEditing.link(textView.string, range: textView.selectedRange()))
    }

    @objc func insertSlideBreak() {
        insertAtCaret(MarkdownEditing.slideBreak())
    }

    @objc func insertVerticalSlideBreak() {
        insertAtCaret(MarkdownEditing.verticalSlideBreak())
    }

    @objc func openPresentationSettingsFromSlash() {
        AppModel.shared.showPresentationSettings()
    }

    @objc func insertSpeakerNote() {
        let label = L10n.t("备注：", "Notes: ")
        let text = "\n<!-- \(label) -->\n"
        let start = insertAtCaret(text)
        let caret = start + 1 + 5 + (label as NSString).length
        textView.setSelectedRange(NSRange(location: caret, length: 0))
    }

    @objc func insertTable() {
        insertAtCaret(MarkdownEditing.table())
    }

    @objc func insertMathBlock() {
        let start = insertAtCaret(MarkdownEditing.mathBlock())
        textView.setSelectedRange(NSRange(location: start + 4, length: 0))
    }

    @objc func insertCodeBlock() {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = L10n.t("代码语言", "Code language")
        alert.informativeText = L10n.t("留空则不标注语言。", "Leave empty for a plain fence.")
        alert.addButton(withTitle: L10n.t("插入", "Insert"))
        alert.addButton(withTitle: L10n.t("取消", "Cancel"))
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 220, height: 24))
        field.placeholderString = "swift / python / …"
        alert.accessoryView = field
        alert.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .alertFirstButtonReturn, let self else { return }
            let lang = field.stringValue.trimmingCharacters(in: .whitespaces)
            let start = self.insertAtCaret(MarkdownEditing.codeBlock(language: lang))
            let fence = "```" + lang + "\n"
            self.textView.setSelectedRange(NSRange(location: start + (fence as NSString).length, length: 0))
        }
    }

    @objc func insertImage() {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = true
        panel.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .OK else { return }
            self?.importImages(panel.urls)
        }
    }

    /// Copy images into <deck>/assets and insert markdown links at the caret.
    func importImages(_ urls: [URL]) {
        guard let doc = AppModel.shared.document else { return }
        let fm = FileManager.default
        let assets = doc.folderURL.appendingPathComponent("assets", isDirectory: true)
        try? fm.createDirectory(at: assets, withIntermediateDirectories: true)
        var snippets: [String] = []
        for url in urls {
            let base = url.deletingPathExtension().lastPathComponent
            let ext = url.pathExtension
            var name = url.lastPathComponent
            var dest = assets.appendingPathComponent(name)
            var i = 1
            while fm.fileExists(atPath: dest.path) {
                name = "\(base)-\(i).\(ext)"
                dest = assets.appendingPathComponent(name)
                i += 1
            }
            if (try? fm.copyItem(at: url, to: dest)) != nil {
                snippets.append(MarkdownEditing.imageMarkdown(path: "assets/" + name))
            }
        }
        guard !snippets.isEmpty else { return }
        insertAtCaret("\n" + snippets.joined(separator: "\n\n") + "\n")
    }

    // MARK: - conflict banner

    func showConflictBanner(diskText: String) {
        hideConflictBanner()
        guard let doc = AppModel.shared.document else { return }
        let banner = ConflictBanner(text: L10n.t("外部已更新 \(doc.fileURL.lastPathComponent)", "Externally updated \(doc.fileURL.lastPathComponent)"), onApply: { [weak self] in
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

        let apply = NSButton(title: L10n.t("覆盖我的", "Use External"), target: nil, action: nil)
        apply.font = .systemFont(ofSize: 12)
        apply.bezelStyle = .rounded
        let keep = NSButton(title: L10n.t("保持我的", "Keep Mine"), target: nil, action: nil)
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
              hljsBlocks: document.querySelectorAll('pre code.hljs').length,
              mathEngine: (window.Reveal && Reveal.getConfig().katex) ? 'katex(local)' : 'unknown',
              hasKatex: typeof window.katex,
              hasRenderMath: typeof window.renderMathInElement,
              headLinks: document.head.querySelectorAll('link').length,
              katexCount: document.querySelectorAll('.katex').length,
              hljsClasses: (function(){var c=document.querySelector('pre code');return c?c.className:'none';})(),
              tableCount: document.querySelectorAll('table').length,
              ready: !!(window.Reveal && Reveal.isReady && Reveal.isReady()),
              slidesVis: (function(){var el=document.getElementById('slides');return el?getComputedStyle(el).visibility:'none';})(),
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


// MARK: - outline table

extension EditorWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int { outlineItems.count }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard outlineItems.indices.contains(row) else { return nil }
        let id = NSUserInterfaceItemIdentifier("slideThumbCell")
        let cell: SlideThumbCell
        if let reused = tableView.makeView(withIdentifier: id, owner: nil) as? SlideThumbCell {
            cell = reused
        } else {
            cell = SlideThumbCell()
            cell.identifier = id
        }
        if isPDFMode, let pdf = AppModel.shared.document?.pdfDeck, pdfOutlinePages.indices.contains(row) {
            let page = pdfOutlinePages[row]
            let note = (pdf.notesByPage["\(page)"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let embedded = pdf.embeddedNotes(at: page)
            cell.configurePDF(title: outlineItems[row].title.isEmpty ? L10n.t("第 \(page + 1) 页", "Page \(page + 1)") : outlineItems[row].title,
                              pageIndex: page, image: pdf.pageImage(at: page), hasNote: !note.isEmpty || !embedded.isEmpty)
            return cell
        }
        let hasNote = lastSlideNotes.indices.contains(row) && lastSlideNotes[row]
        var bgHex: String?
        var hasGradient = false
        var layout: String?
        if let slides = AppModel.shared.document?.deck.slides, slides.indices.contains(row) {
            let s = slides[row]
            if let c = s.meta["data-background-color"] ?? s.meta["data-background"], c.hasPrefix("#") {
                bgHex = c
            }
            hasGradient = s.html.contains("muyan-bg-gradient")
            let classes = (s.meta["class"] ?? "").split(separator: " ").map(String.init)
            if let tok = classes.first(where: { $0.hasPrefix("layout-") }) {
                layout = String(tok.dropFirst(7))
            }
        }
        cell.configure(index: row, title: outlineItems[row].title, hasNote: hasNote, light: thumbIsLight,
                       backgroundHex: bgHex, hasGradient: hasGradient, layout: layout,
                       thumbnail: slideThumbnails[row])
        return cell
    }

    func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
        if isPDFMode { return nil }
        let item = NSPasteboardItem()
        item.setString(String(row), forType: .init("muyan.slide.row"))
        return item
    }

    func tableView(_ tableView: NSTableView, validateDrop info: NSDraggingInfo,
                   proposedRow row: Int, proposedDropOperation dropOperation: NSTableView.DropOperation) -> NSDragOperation {
        if dropOperation == .on {
            tableView.setDropRow(row, dropOperation: .above)
        }
        return .move
    }

    func tableView(_ tableView: NSTableView, acceptDrop info: NSDraggingInfo,
                   row: Int, dropOperation: NSTableView.DropOperation) -> Bool {
        if isPDFMode { return false }
        guard let raw = info.draggingPasteboard.string(forType: .init("muyan.slide.row")),
              let from = Int(raw) else { return false }
        var target = row
        if from < target { target -= 1 }
        guard from != target, from >= 0, from < outlineItems.count else { return false }
        let moved = MarkdownPipeline.moveSlide(from: from, to: target, in: textView.string)
        guard moved != textView.string else { return false }
        applyTextReplacement(moved)
        selectOutlineRow(target)
        return true
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        guard !syncingOutline,
              let table = outlineTable,
              outlineItems.indices.contains(table.selectedRow) else { return }
        let item = outlineItems[table.selectedRow]
        if isPDFMode {
            if pdfOutlinePages.indices.contains(table.selectedRow) {
                jumpToSlide(pdfOutlinePages[table.selectedRow])
            }
            return
        }
        if editorMode == .preview {
            let slide = MarkdownPipeline.slideIndex(forUTF16Offset: item.offset, in: textView.string)
            jumpToSlide(slide)
            return
        }
        let slide = MarkdownPipeline.slideIndex(forUTF16Offset: item.offset, in: textView.string)
        textView.setSelectedRange(NSRange(location: item.offset, length: 0))
        textView.scrollRangeToVisible(NSRange(location: item.offset, length: 1))
        if !presentationMode {
            previewSlideIndex = slide
            preview.goToSlide(slide)
            updatePreviewInfo(page: slide + 1)
            updateStatusBar()
            refreshSlideSettingsBar()
        }
        window?.makeFirstResponder(textView)
    }
}


/// Sidebar row: a small slide card (theme-tinted) plus its title and note flag.
final class SlideThumbCell: NSTableCellView {
    private let thumb = NSView()
    private let thumbLabel = NSTextField(labelWithString: "")
    private let thumbImage = NSImageView()
    private let gradientLayer = CAGradientLayer()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        thumb.wantsLayer = true
        thumb.layer?.cornerRadius = 3
        thumb.layer?.borderWidth = 0.5
        thumb.layer?.borderColor = NSColor(calibratedWhite: 1, alpha: 0.18).cgColor
        thumb.layer?.masksToBounds = true
        gradientLayer.colors = [NSColor(calibratedRed: 0.06, green: 0.09, blue: 0.16, alpha: 1).cgColor,
                                NSColor(calibratedRed: 0.12, green: 0.23, blue: 0.54, alpha: 1).cgColor]
        gradientLayer.startPoint = CGPoint(x: 0, y: 1)
        gradientLayer.endPoint = CGPoint(x: 1, y: 0)
        gradientLayer.isHidden = true
        thumb.layer?.addSublayer(gradientLayer)
        thumb.translatesAutoresizingMaskIntoConstraints = false
        thumbLabel.font = .systemFont(ofSize: 5.5)
        thumbLabel.maximumNumberOfLines = 3
        thumbLabel.lineBreakMode = .byTruncatingTail
        thumbLabel.translatesAutoresizingMaskIntoConstraints = false
        thumb.addSubview(thumbLabel)
        thumbImage.imageScaling = .scaleProportionallyUpOrDown
        thumbImage.translatesAutoresizingMaskIntoConstraints = false
        thumbImage.isHidden = true
        thumb.addSubview(thumbImage)
        NSLayoutConstraint.activate([
            thumbImage.topAnchor.constraint(equalTo: thumb.topAnchor),
            thumbImage.bottomAnchor.constraint(equalTo: thumb.bottomAnchor),
            thumbImage.leadingAnchor.constraint(equalTo: thumb.leadingAnchor),
            thumbImage.trailingAnchor.constraint(equalTo: thumb.trailingAnchor),
        ])

        titleLabel.font = .systemFont(ofSize: 11.5)
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        subLabel.font = .systemFont(ofSize: 9.5)
        subLabel.translatesAutoresizingMaskIntoConstraints = false

        for v in [thumb, titleLabel, subLabel] { addSubview(v) }
        NSLayoutConstraint.activate([
            thumb.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            thumb.centerYAnchor.constraint(equalTo: centerYAnchor),
            thumb.widthAnchor.constraint(equalToConstant: 84),
            thumb.heightAnchor.constraint(equalToConstant: 47),
            thumbLabel.topAnchor.constraint(equalTo: thumb.topAnchor, constant: 6),
            thumbLabel.leadingAnchor.constraint(equalTo: thumb.leadingAnchor, constant: 6),
            thumbLabel.trailingAnchor.constraint(equalTo: thumb.trailingAnchor, constant: -5),
            titleLabel.leadingAnchor.constraint(equalTo: thumb.trailingAnchor, constant: 8),
            titleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            subLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 2),
            subLabel.trailingAnchor.constraint(equalTo: titleLabel.trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        gradientLayer.frame = thumb.bounds
    }

    func configurePDF(title: String, pageIndex: Int, image: NSImage?, hasNote: Bool) {
        thumb.layer?.backgroundColor = NSColor.black.cgColor
        thumbLabel.isHidden = true
        thumbImage.isHidden = false
        thumbImage.image = image
        titleLabel.stringValue = title
        titleLabel.textColor = .labelColor
        subLabel.stringValue = L10n.t("第 \(pageIndex + 1) 页", "Page \(pageIndex + 1)") + (hasNote ? "  ● " + L10n.t("有备注", "Has notes") : "")
        subLabel.textColor = hasNote ? .systemTeal : .tertiaryLabelColor
    }

    func configure(index: Int, title: String, hasNote: Bool, light: Bool,
                   backgroundHex: String? = nil, hasGradient: Bool = false, layout: String? = nil,
                   thumbnail: NSImage? = nil) {
        thumbLabel.isHidden = thumbnail != nil
        thumbImage.isHidden = thumbnail == nil
        thumbImage.image = thumbnail
        gradientLayer.isHidden = !hasGradient || thumbnail != nil
        let bgColor: NSColor
        if let hex = backgroundHex, let c = Self.color(fromHex: hex) {
            bgColor = c
        } else {
            bgColor = light ? NSColor(calibratedWhite: 0.97, alpha: 1) : NSColor(calibratedWhite: 0.10, alpha: 1)
        }
        thumb.layer?.backgroundColor = bgColor.cgColor
        let textLight: Bool
        if hasGradient { textLight = true }
        else {
            var brightness: CGFloat = 0
            bgColor.usingColorSpace(.deviceRGB)?.getHue(nil, saturation: nil, brightness: &brightness, alpha: nil)
            textLight = brightness < 0.55
        }
        thumbLabel.textColor = textLight ? NSColor(calibratedWhite: 0.94, alpha: 1) : NSColor(calibratedWhite: 0.14, alpha: 1)
        thumbLabel.alignment = (layout == "cover" || layout == "section" || layout == "center" || layout == "end") ? .center : .left
        thumbLabel.stringValue = title.isEmpty ? "\(index + 1)" : title
        titleLabel.stringValue = "\(index + 1)  \(title)"
        titleLabel.textColor = .labelColor
        let layoutTag = layout.map { " · \($0)" } ?? ""
        subLabel.stringValue = (hasNote ? "● " + L10n.t("有备注", "Has notes") : L10n.t("无备注", "No notes")) + layoutTag
        subLabel.textColor = hasNote ? .systemTeal : .tertiaryLabelColor
    }

    private static func color(fromHex hex: String) -> NSColor? {
        var h = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if h.hasPrefix("#") { h.removeFirst() }
        guard h.count == 6, let v = Int(h, radix: 16) else { return nil }
        return NSColor(calibratedRed: CGFloat((v >> 16) & 0xFF) / 255,
                       green: CGFloat((v >> 8) & 0xFF) / 255,
                       blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}


/// Empty chrome area of the top bars: double-click zooms / unzooms the window,
/// like a native macOS title bar.
final class ZoomHeaderView: NSView {
    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.zoom(nil)
            return
        }
        super.mouseDown(with: event)
    }
}
