import AppKit
import CoreImage
import Foundation
import IOKit.pwr_mgt
import MuyanCore
import UniformTypeIdentifiers
import WebKit

/// Current project: folder + slide file.
@MainActor
final class Document {
    let folderURL: URL
    let fileURL: URL
    var text: String
    private(set) var bookmark: Data?
    var externalModified = 0   // epoch ms of last external change
    /// Non-nil when this document is a PDF presentation (read-only source).
    var pdfDeck: PDFDeck?
    var pdfModDate: Date?
    var pdfFileSize: Int64?

    init(folderURL: URL, fileURL: URL, text: String, bookmark: Data? = nil, pdfDeck: PDFDeck? = nil) {
        self.folderURL = folderURL
        self.fileURL = fileURL
        self.text = text
        self.bookmark = bookmark
        self.pdfDeck = pdfDeck
        if pdfDeck != nil,
           let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) {
            self.pdfModDate = attrs[.modificationDate] as? Date
            self.pdfFileSize = (attrs[.size] as? NSNumber)?.int64Value
        }
    }

    var isPDF: Bool { pdfDeck != nil }

    var deck: MarkdownDeck {
        if let pdfDeck { return pdfDeck.deck }
        return MarkdownPipeline.render(text: text, baseURL: fileURL)
    }

    /// Persist the editor buffer. Returns false when nothing to write.
    @discardableResult
    func save() -> Bool {
        guard !isPDF else { return false }
        guard fileURL.lastPathComponent != ".DS_Store" else { return false }
        do {
            try text.write(to: fileURL, atomically: true, encoding: .utf8)
            return true
        } catch {
            print("Muyan: save failed: \(error)")
            return false
        }
    }

}

enum StageState: String, Equatable {
    case normal, black, white, frozen, `break`

    /// Precedence: break > black > white > frozen > normal.
    static func resolve(breakActive: Bool, blackedOut: Bool, whitedOut: Bool, frozen: Bool) -> StageState {
        if breakActive { return .break }
        if blackedOut { return .black }
        if whitedOut { return .white }
        if frozen { return .frozen }
        return .normal
    }
}

/// App-wide state: current document + window controllers.
@MainActor
final class AppModel {
    static let shared = AppModel()
    private var systemThemeObserver: NSObjectProtocol?
    private var effectiveAppearanceObservation: NSKeyValueObservation?

    private init() {
        // macOS posts this distributed notification when System Settings
        // switches Light/Dark while the app is running.
        systemThemeObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"),
            object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncSystemEditorDarkIfChanged()
            }
        }
        effectiveAppearanceObservation = NSApp.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.syncSystemEditorDarkIfChanged()
            }
        }
    }

    /// Re-derive the editor palette when macOS changes appearance while the
    /// app is set to "follow system". Native AppKit controls switch on their
    /// own (NSApp.appearance == nil), so custom-painted surfaces must follow
    /// the same effectiveAppearance instead of a stale cached flag.
    func currentSystemIsDark() -> Bool {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    func syncSystemEditorDarkIfChanged(forceNotify: Bool = false) {
        guard SettingsStore.appearance == "system" else { return }
        let dark = currentSystemIsDark()
        if SettingsStore.editorDark == dark && !forceNotify { return }
        SettingsStore.editorDark = dark
        NotificationCenter.default.post(name: .muyanEditorStyleChanged, object: nil)
        NotificationCenter.default.post(name: Notification.Name("MuyanAppearanceChanged"), object: nil)
    }

    var document: Document?
    var editorWindow: EditorWindowController?
    private var newDeckSheet: NewDeckSheet?
    private var themeSheet: ThemeSheet?
    private var settingsWindow: SettingsWindowController?
    private var searchWindow: LibrarySearchWindowController?
    private var revealHelpWindow: RevealHelpWindowController?
    var audienceWindow: AudienceWindowController?
    var welcomeWindow: WelcomeWindowController?
    var editingGuide: EditingGuidePanel?

    // MARK: - open / save

    func openFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.title = L10n.t("打开幻灯片（.md 或 .pdf）", "Open slides (.md or .pdf)")
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let bookmark = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
        if url.pathExtension.lowercased() == "pdf" {
            openPDF(url: url, bookmark: bookmark)
            return
        }
        let fileURL = url.pathExtension == "md"
            ? url
            : slideFile(in: url)
        guard let fileURL else {
            NSAlert(error: L10n.t("该目录下没有找到 .md 幻灯片文件", "No .md presentation found in this folder.")).runModal()
            return
        }
        guard let data = try? Data(contentsOf: fileURL) else {
            NSAlert(error: L10n.t("无法读取 \(fileURL.path)", "Can't read \(fileURL.path)")).runModal()
            return
        }
        let text = String(decoding: data, as: UTF8.self)
        open(fileURL: fileURL, folderURL: url, text: text, bookmark: bookmark)
    }

    private func slideFile(in folder: URL) -> URL? {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil) else {
            return nil
        }
        let mdFiles = entries.filter { $0.pathExtension == "md" }
        if let slides = mdFiles.first(where: { $0.lastPathComponent == "slides.md" }) {
            return slides
        }
        return mdFiles.sorted { $0.path < $1.path }.first
    }

    func open(fileURL: URL, folderURL: URL, text: String, bookmark: Data?) {
        RecentFiles.add(folderURL.path)
        welcomeWindow?.close()
        welcomeWindow = nil
        editorWindow?.showWindow(nil)
        PDFSchemeHandler.setAllowedPDF(nil)
        document = Document(folderURL: folderURL, fileURL: fileURL, text: text, bookmark: bookmark)
        editorWindow?.reloadDocument()
        audienceWindow?.reload(document: document!)
        editorWindow?.startWatching()
        NSApplication.shared.activate(ignoringOtherApps: true)
        showEditingGuideIfNeeded()
    }

    /// First-run, non-modal 3-step guide. Skipped during automated probes.
    func showEditingGuideIfNeeded(force: Bool = false) {
        guard ProcessInfo.processInfo.environment["SD_FORCE_SINGLE"] == nil else { return }
        guard force || !UserDefaults.standard.bool(forKey: EditingGuidePanel.seenKey) else { return }
        guard let host = editorWindow?.window else { return }
        let guide = EditingGuidePanel(onExample: { [weak self] in
            self?.editingGuide = nil
            self?.openExampleDeck()
        })
        editingGuide = guide
        guide.present(on: host)
    }

    /// Open a PDF presentation (read-only source, presented with the same
    /// integrated console + audience window as Markdown decks).
    static let splitNotesDefaultsKey = "muyan.splitNotesByPath"

    func splitNotesMode(for url: URL) -> PDFSplitNotesMode {
        let dict = (UserDefaults.standard.dictionary(forKey: AppModel.splitNotesDefaultsKey) as? [String: String]) ?? [:]
        return PDFSplitNotesMode(rawValue: dict[url.path] ?? "off") ?? .off
    }

    var currentSplitNotesMode: PDFSplitNotesMode {
        guard let doc = document, doc.isPDF else { return .off }
        return splitNotesMode(for: doc.fileURL)
    }

    func setSplitNotesMode(_ mode: PDFSplitNotesMode) {
        guard let doc = document, doc.isPDF, let old = doc.pdfDeck else { return }
        var dict = (UserDefaults.standard.dictionary(forKey: AppModel.splitNotesDefaultsKey) as? [String: String]) ?? [:]
        dict[doc.fileURL.path] = mode.rawValue
        UserDefaults.standard.set(dict, forKey: AppModel.splitNotesDefaultsKey)
        guard let fresh = PDFDeck(url: doc.fileURL, splitMode: mode) else { return }
        fresh.notesByPage = old.notesByPage
        fresh.ocrTextsByPage = old.ocrTextsByPage
        let page = editorWindow?.currentPreviewSlideIndex ?? 0
        doc.pdfDeck = fresh
        editorWindow?.reloadPDFDeck(keeping: page)
        NotificationCenter.default.post(name: PDFOCRService.updatedNotification, object: nil)
        editorWindow?.refreshPDFOCRStatus()
    }

    func openPDF(url: URL, bookmark: Data? = nil) {
        guard let pdf = PDFDeck(url: url, splitMode: splitNotesMode(for: url)) else {
            NSAlert(error: L10n.t("无法打开 PDF（可能已加密、损坏或为空）",
                                  "Can't open PDF (encrypted, damaged, or empty).")).runModal()
            return
        }
        pdf.notesByPage = loadPDFNotes(for: url)
        pdf.ocrTextsByPage = PDFOCRService.load(for: url)
        RecentFiles.add(url.deletingLastPathComponent().path)
        welcomeWindow?.close()
        welcomeWindow = nil
        editorWindow?.showWindow(nil)
        PDFSchemeHandler.setAllowedPDF(url)
        document = Document(folderURL: url.deletingLastPathComponent(),
                            fileURL: url, text: "", bookmark: bookmark, pdfDeck: pdf)
        editorWindow?.reloadDocument()
        audienceWindow?.reload(document: document!)
        editorWindow?.startWatching()
        startPDFOCRIfNeeded(url: url)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    /// Open by filesystem path (CLI arg / `open -a Muyan`).
    func openPath(_ path: String) {
        let url = URL(fileURLWithPath: path)
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDir)
        if !isDir.boolValue && url.pathExtension.lowercased() == "pdf" {
            openPDF(url: url)
            return
        }

        let folder = isDir.boolValue ? url : url.deletingLastPathComponent()
        let file: URL?
        if isDir.boolValue {
            file = slideFile(in: folder)
        } else {
            file = url
        }
        guard let file, let data = try? Data(contentsOf: file) else { return }
        open(fileURL: file, folderURL: folder,
             text: String(decoding: data, as: UTF8.self), bookmark: nil)
    }

    func save() {
        // PDF sources are read-only: never let a text save touch the PDF.
        if document?.isPDF == true { return }
        // Always go through the editor: it owns the live buffer and applies
        // settings such as save-time cleanup before writing.
        if let ed = editorWindow {
            ed.save()
        } else {
            document?.save()
        }
    }

    // MARK: - new deck

    func presentNewDeck() {
        // With the welcome screen up there is no visible editor yet; attach
        // the sheet to whichever window the user is actually looking at.
        guard let host = welcomeWindow?.window ?? editorWindow?.window else { return }
        let sheet = NewDeckSheet()
        newDeckSheet = sheet
        sheet.present(from: host) { [weak self] url in
            self?.newDeckSheet = nil
            self?.openPath(url.path)
            self?.offerAdoptFolderIfNeeded(for: url)
        }
    }

    func presentThemeSheet() {
        guard let host = editorWindow?.window, let text = editorWindow?.currentText() else { return }
        let sheet = ThemeSheet(currentText: text)
        themeSheet = sheet
        sheet.present(from: host) { [weak self] theme, transition in
            self?.themeSheet = nil
            self?.editorWindow?.applyTheme(theme: theme, transition: transition)
        }
    }

    /// Apply a language change immediately: rebuild menus and chrome, and
    /// reopen Settings so its own labels switch language right away.
    func languageDidChange() {
        NotificationCenter.default.post(name: L10n.changedNotification, object: nil)
        let reopenSettings = settingsWindow?.window?.isVisible == true
        settingsWindow?.close()
        settingsWindow = nil
        if reopenSettings { showSettings() }
    }

    func debugSearchWindowVisible() -> Bool { searchWindow?.window?.isVisible ?? false }

    func showRevealHelp() {
        if revealHelpWindow == nil { revealHelpWindow = RevealHelpWindowController() }
        revealHelpWindow?.showWindow(nil)
    }

    func debugRevealHelpVisible() -> Bool { revealHelpWindow?.window?.isVisible ?? false }

    var unifiedSearchWindow: UnifiedSearchWindowController?

    func showUnifiedSearch(scope: Int = 0) {
        if unifiedSearchWindow == nil { unifiedSearchWindow = UnifiedSearchWindowController() }
        unifiedSearchWindow?.configure(editor: editorWindow, scope: scope)
        unifiedSearchWindow?.showWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func showLibrarySearch() {
        if searchWindow == nil { searchWindow = LibrarySearchWindowController() }
        searchWindow?.showWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func showSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController()
        }
        settingsWindow?.showWindow(nil)
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func showThemeCenter() {
        if settingsWindow == nil { settingsWindow = SettingsWindowController() }
        settingsWindow?.showWindow(nil)
        settingsWindow?.selectThemeTab()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    func showPresentationSettings() {
        if settingsWindow == nil {
            settingsWindow = SettingsWindowController()
        }
        settingsWindow?.showWindow(nil)
        settingsWindow?.selectPresentationTab()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    // MARK: - presentation mode (one action)

    private(set) var isPresenting = false
    private(set) var isBlackedOut = false
    private(set) var isWhitedOut = false
    private(set) var isWhiteCanvasOn = false
    var stageState: StageState {
        StageState.resolve(breakActive: breakActive, blackedOut: isBlackedOut, whitedOut: isWhitedOut, frozen: isAudienceFrozen)
    }
    /// White canvas is a tool layer and is only usable in the normal stage.
    var isToolLayerAvailable: Bool { stageState == .normal }
    private func clearWhiteCanvasIfNeeded() {
        guard isWhiteCanvasOn else { return }
        isWhiteCanvasOn = false
        editorWindow?.setWhiteCanvas(false)
        audienceWindow?.setWhiteCanvas(false)
    }
    private(set) var laserStyle = "laser"
    private(set) var laserCustomConfig: [String: Any] = [
        "shape": "ring", "color": "#ff3b30", "size": 30,
        "borderWidth": 4, "borderColor": "#ff3b30", "shadow": false,
    ]
    private(set) var isRemoteControlOn = false
    // P9: audience freeze / break countdown / display awake
    private(set) var isAudienceFrozen = false
    private(set) var isAudienceFrozenAuto = false
    private var pendingDeckWhileFrozen: MarkdownDeck?
    var hasPendingDeckWhileFrozen: Bool { pendingDeckWhileFrozen != nil }
    /// When the audience window is parked fullscreen on another Mission
    /// Control desktop, remember that Space so hide/show keeps it there.
    private var audienceDedicatedSpaceID: UInt64?
    private(set) var breakActive = false
    private(set) var breakRemaining: Int?
    private var breakEndDate: Date?
    private var breakTimer: Timer?
    private var displayAssertionID: IOPMAssertionID = 0
    private(set) var pdfZoomScale: CGFloat = 1
    private(set) var pdfZoomPanX: CGFloat = 0
    private(set) var pdfZoomPanY: CGFloat = 0
    private var remoteServer: RemoteControlServer?
    private var pointerSettingsWindow: PointerSettingsWindowController?
    private var storedDataWindow: StoredDataWindowController?
    private var remotePort: UInt16 = 8765
    private(set) var remoteAccessCode = ""
    private(set) var remoteTrustedTokens: [String] = []
    private(set) var isLaserOn = false
    private(set) var isInkOn = false
    private(set) var inkColor = "#ff3b30"
    private(set) var inkWidth: Double = 4
    private(set) var inkBrush = "pen"
    /// Called whenever presentation mode starts or ends (toolbar state).
    var onPresentationChange: ((Bool) -> Void)?
    private var escMonitor: Any?
    private var lastPresentedIndex = 0
    private var previousPresentedIndex: Int?
    private var suppressInkPersistence = false
    private(set) var screenObserverInstalled = false

    /// One click: presenter window on this screen + fullscreen audience on
    /// another screen. Single-display machines get the presenter window only.
    func startPresentation() {
        guard document != nil else { return }
        guard !isPresenting else {
            editorWindow?.showWindow(nil)
            editorWindow?.window?.makeKeyAndOrderFront(nil)
            if editorWindow?.isPresentationViewActive != true {
                editorWindow?.enterPresentationMode()
            }
            return
        }
        isPresenting = true
        previousPresentedIndex = nil
        isBlackedOut = false
        isWhitedOut = false
        isWhiteCanvasOn = false
        isLaserOn = false
        isInkOn = false
        isAudienceFrozen = false
        editorWindow?.setFreezeUI(false)
        editorWindow?.updateBreakUI(active: false, remaining: nil)
        if let savedColor = UserDefaults.standard.string(forKey: "muyan.inkColor") { inkColor = savedColor }
        let savedWidth = UserDefaults.standard.double(forKey: "muyan.inkWidth")
        if savedWidth > 0 { inkWidth = savedWidth }
        if let savedBrush = UserDefaults.standard.string(forKey: "muyan.inkBrush") { inkBrush = savedBrush }
        let savedLaser = UserDefaults.standard.string(forKey: "muyan.laserStyle") ?? "laser"
        laserStyle = ["laser", "dot", "ring", "custom"].contains(savedLaser) ? savedLaser : "laser"
        if let data = UserDefaults.standard.data(forKey: "muyan.pointerCustom"),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            laserCustomConfig = obj
        }
        applyLaserStyleToWindows()
        editorWindow?.setLaser(false)
        editorWindow?.setInk(false)
        editorWindow?.resetInkSilently()
        editorWindow?.setInkStyle(color: inkColor, width: inkWidth, brush: inkBrush)
        editorWindow?.setBlackout(false)
        onPresentationChange?(true)
        NotificationCenter.default.addObserver(self, selector: #selector(screenParametersChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        screenObserverInstalled = true

        var screens = NSScreen.screens
        // Test hook: force the single-display path on a multi-monitor Mac.
        if ProcessInfo.processInfo.environment["SD_FORCE_SINGLE"] == "1", let first = screens.first {
            screens = [first]
        }
        let editorScreen = editorWindow?.window?.screen ?? screens.first
        if screens.count >= 2, let audienceScreen = screens.first(where: { $0 !== editorScreen }) {
            ensureAudienceWindow().present(on: audienceScreen)
            // The projector must open on the page being shown, not page 1.
            if let index = editorWindow?.presentationIndex {
                lastPresentedIndex = index
                ensureAudienceWindow().goTo(index)
            }
        } else if let sameScreen = editorScreen ?? NSScreen.main {
            // Single display: keep the audience view visible locally as a
            // normal 16:9 window instead of leaving it off-screen.
            ensureAudienceWindow().presentWindowed(on: sameScreen)
            if let index = editorWindow?.presentationIndex {
                lastPresentedIndex = index
                ensureAudienceWindow().goTo(index)
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        editorWindow?.showWindow(nil)
        editorWindow?.window?.makeKeyAndOrderFront(nil)
        editorWindow?.enterPresentationMode()
        installEscMonitor()
        updateDisplayAwake()
        if let savedInk = loadSavedInkJSON() {
            editorWindow?.applyInkMap(savedInk)
            audienceWindow?.applyInkMap(savedInk)
        }
    }

    /// Move the audience window to a specific physical display: external
    /// displays get borderless fullscreen, the editor's own display gets the
    /// local floating window.
    func moveAudience(toDisplayID id: UInt32) {
        guard let screen = DesktopSpaces.screen(forDisplayID: id) else { return }
        let ac = ensureAudienceWindow()
        let editorScreen = editorWindow?.window?.screen
        let page = max(lastPresentedIndex, editorWindow?.presentationIndex ?? ac.currentPageIndex)
        if screen !== editorScreen {
            ac.present(on: screen)
        } else {
            ac.leavePresentationStyle()
            ac.presentWindowed(on: screen)
        }
        ac.goTo(page)
        editorWindow?.refreshHUDMoveButton()
    }

    /// Displays hot-plug: move the audience to an attached external screen
    /// (edge-to-edge borderless fullscreen) and back to a local window when
    /// that screen disappears.
    @objc private func screenParametersChanged() {
        guard isPresenting else { return }
        let screens = NSScreen.screens
        let editorScreen = editorWindow?.window?.screen ?? screens.first
        if screens.count >= 2, let external = screens.first(where: { $0 !== editorScreen }) {
            let ac = ensureAudienceWindow()
            if let w = ac.window, ac.isExternalFullscreen,
               abs(w.frame.minX - external.frame.minX) < 1, abs(w.frame.minY - external.frame.minY) < 1,
               abs(w.frame.width - external.frame.width) < 1, abs(w.frame.height - external.frame.height) < 1 {
                return
            }
            let page = max(lastPresentedIndex, editorWindow?.presentationIndex ?? 0)
            ac.present(on: external)
            ac.goTo(page)
            editorWindow?.refreshHUDMoveButton()
        } else if let ac = audienceWindow, ac.isExternalFullscreen {
            // External screen unplugged: fall back to the local floating window.
            ac.leavePresentationStyle()
            if let main = NSScreen.main ?? screens.first {
                ac.presentWindowed(on: main)
                ac.goTo(max(lastPresentedIndex, editorWindow?.presentationIndex ?? 0))
            }
            editorWindow?.refreshHUDMoveButton()
        }
    }

    func endPresentation() {
        guard isPresenting else { return }
        let lastSlide = max(lastPresentedIndex, editorWindow?.presentationIndex ?? 0)
        endBreak()
        isAudienceFrozen = false
        isAudienceFrozenAuto = false
        pendingDeckWhileFrozen = nil
        editorWindow?.setFreezeUI(false)
        isPresenting = false
        onPresentationChange?(false)
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        NotificationCenter.default.removeObserver(self, name: NSApplication.didChangeScreenParametersNotification, object: nil)
        screenObserverInstalled = false
        isBlackedOut = false
        isWhitedOut = false
        isWhiteCanvasOn = false
        isLaserOn = false
        isInkOn = false
        editorWindow?.setBlackout(false)
        editorWindow?.setWhiteout(false)
        editorWindow?.setLaser(false)
        editorWindow?.setInk(false)
        editorWindow?.resetInkSilently()
        audienceWindow?.setBlackout(false)
        audienceWindow?.setWhiteout(false)
        audienceWindow?.setWhiteCanvas(false)
        audienceWindow?.setLaser(false)
        audienceWindow?.clearInk()
        audienceWindow?.leavePresentationStyle()
        audienceWindow?.close()
        editorWindow?.exitPresentationMode(lastSlide: lastSlide)
        updateDisplayAwake()
        // Resume editing exactly where the talk ended.
        editorWindow?.showWindow(nil)
        editorWindow?.jumpToSlide(lastSlide)
        if let ed = editorWindow?.window {
            if ed.isMiniaturized { ed.deminiaturize(nil) }
            ed.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Frame-by-frame stepping is PDF-only; in Markdown decks Shift+Arrow
    /// must fall through to Reveal (jump to first/last slide).
    nonisolated static func shouldInterceptFrameShift(isPDF: Bool, keyCode: UInt16) -> Bool {
        isPDF && (keyCode == 123 || keyCode == 124)
    }

    private func installEscMonitor() {
        guard escMonitor == nil else { return }
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let textInput = self.editorWindow?.isTextInputActive() ?? false
            if event.keyCode == 53 { // Esc: end break, leave text fields, exit audience fill, else end talk
                if self.breakActive && !textInput {
                    self.endBreak(); return nil
                }
                if textInput && !self.breakActive {
                    if self.isPresenting, let ed = self.editorWindow, ed.isHUDNotesEditing {
                        ed.commitHUDNotesAndReturnToPreview()
                        return nil
                    }
                    return event
                }
                if self.audienceWindow?.exitFillIfNeeded() == true {
                    return nil
                }
                self.endPresentation()
                return nil
            }
            if self.breakActive && !textInput && (event.keyCode == 49 || event.keyCode == 36) {
                self.endBreak(); return nil
            }
            if let chars = event.charactersIgnoringModifiers?.lowercased(),
               !event.modifierFlags.contains(.command),
               !textInput,
               self.isPresenting {
                if event.modifierFlags.contains([.control, .shift]), chars == "k" {
                    self.toggleWhiteCanvas(); return nil
                }
                if chars == "b" { self.toggleBlackout(); return nil }
                if chars == "w" { self.toggleWhiteout(); return nil }
                if event.modifierFlags.contains(.shift), event.keyCode == 124,
                   Self.shouldInterceptFrameShift(isPDF: self.document?.isPDF == true, keyCode: 124) {
                    self.nextFramePresentation(); return nil
                }
                if event.modifierFlags.contains(.shift), event.keyCode == 123,
                   Self.shouldInterceptFrameShift(isPDF: self.document?.isPDF == true, keyCode: 123) {
                    self.previousFramePresentation(); return nil
                }
                if chars == "f" { self.toggleFreezeAudience(); return nil }
                if chars == "l" { self.toggleLaser(); return nil }
                if chars == "p" { self.toggleInk(); return nil }
                if chars == "z" {
                    if event.modifierFlags.contains(.shift) { self.redoInk() } else { self.undoInk() }
                    return nil
                }
            }
            return event
        }
    }

    // MARK: - independent window closes

    /// Each presentation window closes only itself. The presentation state
    /// ends on Esc / End Talk, or automatically once no presentation window
    /// is left open.
    func moveAudienceToCurrentSpace() {
        ensureAudienceWindow().moveToActiveSpace()
    }

    /// Toggle the local audience window between floating window and borderless fill.
    func toggleAudienceFill() {
        ensureAudienceWindow().toggleFill()
    }

    /// Move the audience window to a specific Mission Control desktop.
    /// Moving to a NON-current desktop on the editor's display auto-fills
    /// that desktop (borderless fullscreen, like a dedicated projector
    /// desktop); moving to the current desktop keeps/restores the 16:9 window.
    func moveAudience(toSpaceID id: UInt64) {
        guard let space = DesktopSpaces.list().first(where: { $0.id == id }) else { return }
        let ac = ensureAudienceWindow()
        guard let w = ac.window else { return }
        let editorScreen = editorWindow?.window?.screen
        let targetScreen = (space.displayID != 0 ? DesktopSpaces.screen(forDisplayID: space.displayID) : nil) ?? w.screen ?? NSScreen.main
        guard let targetScreen else { return }
        // Cross-display desktop: switch the window onto that display first.
        if space.displayID != 0, targetScreen !== w.screen {
            if targetScreen !== editorScreen {
                ac.present(on: targetScreen)
            } else {
                ac.leavePresentationStyle()
                ac.presentWindowed(on: targetScreen)
            }
        }
        DesktopSpaces.move(w, toSpaceID: id)
        if space.isCurrent {
            audienceDedicatedSpaceID = nil
            // Back on the desktop the presenter is looking at: restore the
            // normal 16:9 window if it was a dedicated-desktop fullscreen.
            if targetScreen === editorScreen, ac.isFullScreenFilled || !ac.isWindowedDisplay {
                ac.leavePresentationStyle()
                ac.presentWindowed(on: targetScreen)
            }
            w.orderFrontRegardless()
        } else if targetScreen === editorScreen {
            audienceDedicatedSpaceID = id
            // Another desktop on the same display: fill it edge-to-edge.
            ac.enterDedicatedDesktopFullscreen(on: targetScreen)
        } else {
            audienceDedicatedSpaceID = nil
            ac.present(on: targetScreen)
        }
        editorWindow?.refreshHUDMoveButton()
    }

    func audienceWindowWillClose() {
        audienceWindow?.leavePresentationStyle()
        DispatchQueue.main.async { [weak self] in self?.updateDisplayAwake() }
    }

    /// Nothing left on screen: quietly restore the editor (no extra closes).
    private func finishPresentation() {
        audienceDedicatedSpaceID = nil
        NotificationCenter.default.removeObserver(self, name: NSApplication.didChangeScreenParametersNotification, object: nil)
        screenObserverInstalled = false
        isPresenting = false
        onPresentationChange?(false)
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        editorWindow?.showWindow(nil)
        editorWindow?.exitPresentationMode(lastSlide: lastPresentedIndex)
        editorWindow?.jumpToSlide(lastPresentedIndex)
        if let ed = editorWindow?.window {
            if ed.isMiniaturized { ed.deminiaturize(nil) }
            ed.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Bring the editor back without ending the talk (closing one window
    /// should never leave the user with no editor).
    func restoreEditorWindow() {
        editorWindow?.showWindow(nil)
        if let ed = editorWindow?.window {
            if ed.isMiniaturized { ed.deminiaturize(nil) }
            ed.orderFront(nil)
        }
    }

    func showEditorWindow() {
        restoreEditorWindow()
        editorWindow?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Editing during a talk: the source editor is already live, so just put
    /// focus in it at the current slide.
    func editCurrentSlide() {
        if isPresenting {
            editorWindow?.focusEditorForLiveEdit()
        } else {
            editorWindow?.showWindow(nil)
        }
    }

    /// ⌘E: edit the deck from inside the talk.
    func quickEdit() {
        editCurrentSlide()
    }

    /// Toggle the projector window; Audience is click-through on purpose.
    /// Closing it never ends the talk; reopening during a talk restores the
    /// live page and visual state (single display -> local 16:9 window,
    /// external display -> borderless fullscreen).
    func toggleAudienceWindow() {
        if audienceWindow?.window?.isVisible == true {
            // Hide without destroying the window: orderOut keeps its Space
            // assignment and fullscreen style for the next show.
            audienceWindow?.window?.orderOut(nil)
            updateDisplayAwake()
            return
        }
        let ac = ensureAudienceWindow()
        let editorScreen = editorWindow?.window?.screen ?? NSScreen.main
        if isPresenting {
            if let dedicatedSpace = audienceDedicatedSpaceID, let screen = editorScreen ?? NSScreen.main {
                // Restore the dedicated-desktop fullscreen window on the
                // desktop it was moved to (e.g. 桌面 2), not on desktop 1.
                if !ac.isFullScreenFilled {
                    ac.leavePresentationStyle()
                    ac.enterDedicatedDesktopFullscreen(on: screen)
                }
                if let w = ac.window {
                    DesktopSpaces.move(w, toSpaceID: dedicatedSpace)
                    w.orderFrontRegardless()
                }
            } else {
                var screens = NSScreen.screens
                if ProcessInfo.processInfo.environment["SD_FORCE_SINGLE"] == "1", let first = screens.first {
                    screens = [first]
                }
                if screens.count >= 2, let audienceScreen = screens.first(where: { $0 !== editorScreen }) {
                    ac.present(on: audienceScreen)
                } else if let sameScreen = editorScreen ?? NSScreen.main {
                    ac.leavePresentationStyle()
                    ac.presentWindowed(on: sameScreen)
                }
            }
            let page = max(lastPresentedIndex, editorWindow?.presentationIndex ?? ac.currentPageIndex)
            ac.goTo(max(0, page))
            ac.setBlackout(isBlackedOut)
            ac.setWhiteout(isWhitedOut)
            ac.setWhiteCanvas(isWhiteCanvasOn)
            if !isLaserOn { ac.laserAt(0, 0, false) }
            if let savedInk = loadSavedInkJSON() { ac.applyInkMap(savedInk) }
            if let doc = document { ac.pushDeck(doc.deck) }
            if breakActive { ac.setBreakOverlay(seconds: breakRemaining ?? 0) }
        } else {
            let target = NSScreen.screens.first(where: { $0 !== editorScreen }) ?? NSScreen.main
            if let target { ac.present(on: target) }
        }
        updateDisplayAwake()
        NSApp.activate(ignoringOtherApps: true)
    }

    private static func centeredFrame(for window: NSWindow, on screen: NSScreen) -> NSRect {
        let size = window.frame.size
        let vf = screen.visibleFrame
        return NSRect(x: vf.midX - size.width / 2, y: vf.midY - size.height / 2,
                      width: size.width, height: size.height)
    }

    // MARK: - welcome / onboarding

    /// Cold start with no document always offers a choice instead of an
    /// empty editor.
    func showWelcomeIfNeeded() {
        guard document == nil else { return }
        showWelcome()
    }

    // MARK: - library root

    /// Root folder of the deck tree (sidebar + library window + new decks).
    func libraryRootURL() -> URL {
        var url: URL
        if let saved = UserDefaults.standard.string(forKey: "muyan.libraryRoot") {
            url = URL(fileURLWithPath: saved)
        } else if let doc = document {
            url = doc.fileURL.deletingLastPathComponent()
        } else {
            url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents/幕演")
        }
        var isDir: ObjCBool = false
        if !FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) || !isDir.boolValue {
            // Default library is a real folder so new decks have a home.
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: url.path) {
                url = URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents")
            }
        }
        return url
    }

    func resetLibraryRoot() {
        UserDefaults.standard.removeObject(forKey: "muyan.libraryRoot")
        NotificationCenter.default.post(name: Notification.Name("MuyanLibraryChanged"), object: nil)
    }

    func setLibraryRoot(_ url: URL) {
        UserDefaults.standard.set(url.path, forKey: "muyan.libraryRoot")
        NotificationCenter.default.post(name: Notification.Name("MuyanLibraryChanged"), object: nil)
    }

    func isInLibrary(_ url: URL) -> Bool {
        let root = libraryRootURL().standardizedFileURL.path
        let path = url.standardizedFileURL.path
        return path == root || path.hasPrefix(root + "/")
    }

    func newDeckDebugSelectTemplate(_ index: Int) { newDeckSheet?.debugSelectTemplate(index) }
    func newDeckDebugSelected() -> String { newDeckSheet?.debugSelectedTemplate() ?? "nil" }

    func settingsDebugSelectLibraryTab() { settingsWindow?.debugSelectLibraryTab() }
    func settingsDebugLibraryPath() -> String { settingsWindow?.debugLibraryPath() ?? "nil" }

    func chooseLibraryRoot() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = L10n.t("设为演示库", "Use as Library")
        panel.directoryURL = libraryRootURL()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        setLibraryRoot(url)
    }

    /// Where a newly created deck should be saved by default.
    func newDeckSaveDirectory() -> URL { libraryRootURL() }

    /// Offer to adopt the folder a deck was saved into as the library root.
    func offerAdoptFolderIfNeeded(for url: URL) {
        guard !isInLibrary(url) else { return }
        let alert = NSAlert()
        alert.messageText = L10n.t("这份演示不在演示库里", "This deck is outside the library")
        alert.informativeText = L10n.t(
            "它保存在 \(url.deletingLastPathComponent().path)。要把该文件夹设为演示库吗？这样侧边栏就能看到它。",
            "It was saved in \(url.deletingLastPathComponent().path). Use that folder as the library so it shows in the sidebar?")
        alert.addButton(withTitle: L10n.t("设为演示库", "Use as Library"))
        alert.addButton(withTitle: L10n.t("保持现状", "Keep As Is"))
        if alert.runModal() == .alertFirstButtonReturn {
            setLibraryRoot(url.deletingLastPathComponent())
        }
    }

    // MARK: - appearance (day / night)

    var appearanceMode: String { SettingsStore.appearance }

    func applyAppearance(_ mode: String, save: Bool = true) {
        if save { SettingsStore.appearance = mode }
        let name: NSAppearance.Name? = mode == "light" ? .aqua : (mode == "dark" ? .darkAqua : nil)
        if let name { NSApp.appearance = NSAppearance(named: name) } else { NSApp.appearance = nil }
        if mode == "system" {
            SettingsStore.editorDark = currentSystemIsDark()
            // Setting NSApp.appearance = nil can settle on the next runloop tick.
            DispatchQueue.main.async { [weak self] in
                self?.syncSystemEditorDarkIfChanged()
            }
        } else {
            SettingsStore.editorDark = (mode == "dark")
        }
        NotificationCenter.default.post(name: .muyanEditorStyleChanged, object: nil)
        NotificationCenter.default.post(name: Notification.Name("MuyanAppearanceChanged"), object: nil)
    }

    func toggleAppearance() {
        applyAppearance(SettingsStore.appearance == "light" ? "dark" : "light")
    }

    func showWelcome() {
        if let existing = welcomeWindow {
            existing.showWindow(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let wc = WelcomeWindowController()
        wc.onNew = { [weak self] in self?.presentNewDeck() }
        wc.onOpen = { [weak self] in self?.openFolder() }
        wc.onExample = { [weak self] in self?.openExampleDeck() }
        welcomeWindow = wc
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func welcomeClosed() {
        welcomeWindow = nil
    }

    /// Open the shipped sample deck (staged into Application Support once).
    func openExampleDeck() {
        guard let src = Bundle.main.url(forResource: "ExampleSlides", withExtension: "md") else { return }
        let fm = FileManager.default
        let dir = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Muyan/示例", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let dest = dir.appendingPathComponent(L10n.t("示例演示.md", "Example Deck.md"))
        if !fm.fileExists(atPath: dest.path) {
            try? fm.copyItem(at: src, to: dest)
        }
        openPath(dest.path)
    }

    // MARK: - three-window sync

    /// Debug/read access to the audience's current page.
    var audienceIndex: Int { audienceWindow?.currentPageIndex ?? -1 }
    var presentedIndex: Int { lastPresentedIndex }

    // MARK: - P9 freeze / break / display awake

    /// Freeze audience view while the presenter keeps working.
    func toggleFreezeAudience() {
        setAudienceFrozen(!isAudienceFrozen, automatic: false)
    }

    /// Explicit freeze state. `automatic` marks freezes engaged by live
    /// editing during a talk so they can be released after autosave without
    /// ever overriding a manual freeze.
    func setAudienceFrozen(_ frozen: Bool, automatic: Bool = false) {
        guard isPresenting, !breakActive else { return }
        guard isAudienceFrozen != frozen else {
            if !frozen { isAudienceFrozenAuto = false }
            return
        }
        isAudienceFrozen = frozen
        isAudienceFrozenAuto = frozen && automatic
        if isAudienceFrozen {
            clearWhiteCanvasIfNeeded()
            if isBlackedOut {
                isBlackedOut = false
                editorWindow?.setBlackout(false)
                audienceWindow?.setBlackout(false)
            }
            if isWhitedOut {
                isWhitedOut = false
                editorWindow?.setWhiteout(false)
                audienceWindow?.setWhiteout(false)
            }
            if isLaserOn {
                isLaserOn = false
                editorWindow?.setLaser(false)
                audienceWindow?.laserAt(0, 0, false)
            }
            if isInkOn {
                isInkOn = false
                editorWindow?.setInk(false)
            }
        } else {
            isAudienceFrozenAuto = false
            syncAudienceAfterFreeze()
        }
        editorWindow?.setFreezeUI(isAudienceFrozen)
    }

    /// Release a freeze that was engaged automatically by editing.
    func releaseEditingFreezeIfAuto() {
        guard isPresenting, isAudienceFrozen, isAudienceFrozenAuto else { return }
        setAudienceFrozen(false, automatic: false)
    }

    private func syncAudienceAfterFreeze() {
        guard isPresenting else { return }
        if let deck = pendingDeckWhileFrozen {
            pendingDeckWhileFrozen = nil
            audienceWindow?.pushDeck(deck)
        }
        audienceWindow?.setBlackout(isBlackedOut)
        audienceWindow?.setWhiteout(isWhitedOut)
        audienceWindow?.setWhiteCanvas(isWhiteCanvasOn)
        audienceWindow?.goTo(max(0, lastPresentedIndex))
        if let ink = editorWindow?.inkMapJSONSync() {
            audienceWindow?.applyInkMap(ink)
        }
    }

    /// Start a break countdown on the audience screen (5/10/15/30 or custom minutes).
    func startBreak(minutes: Int) {
        guard isPresenting else { return }
        let m = min(180, max(1, minutes))
        if isAudienceFrozen {
            isAudienceFrozen = false
            isAudienceFrozenAuto = false
            editorWindow?.setFreezeUI(false)
        }
        if isBlackedOut {
            isBlackedOut = false
            editorWindow?.setBlackout(false)
            audienceWindow?.setBlackout(false)
        }
        if isWhitedOut {
            isWhitedOut = false
            editorWindow?.setWhiteout(false)
            audienceWindow?.setWhiteout(false)
        }
        clearWhiteCanvasIfNeeded()
        breakActive = true
        breakEndDate = Date().addingTimeInterval(Double(m * 60))
        breakRemaining = m * 60
        breakTimer?.invalidate()
        updateBreakTick()
        breakTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.updateBreakTick() }
        }
    }

    private func updateBreakTick() {
        guard breakActive, let end = breakEndDate else { return }
        let rem = max(0, Int(ceil(end.timeIntervalSinceNow)))
        breakRemaining = rem
        audienceWindow?.setBreakOverlay(seconds: rem)
        editorWindow?.updateBreakUI(active: true, remaining: rem)
        if rem <= 0 {
            breakTimer?.invalidate()
            breakTimer = nil
        }
    }

    func endBreak() {
        guard breakActive else { return }
        breakActive = false
        breakRemaining = nil
        breakEndDate = nil
        breakTimer?.invalidate()
        breakTimer = nil
        audienceWindow?.setBreakOverlay(seconds: nil)
        editorWindow?.updateBreakUI(active: false, remaining: nil)
    }

    var breakRemainingSeconds: Int { breakRemaining ?? 0 }

    private func updateDisplayAwake() {
        let need = isPresenting || (audienceWindow?.window?.isVisible == true)
        if need {
            if displayAssertionID == 0 {
                IOPMAssertionCreateWithName(kIOPMAssertionTypeNoDisplaySleep as CFString,
                                            IOPMAssertionLevel(kIOPMAssertionLevelOn),
                                            "Muyan presentation" as CFString,
                                            &displayAssertionID)
            }
        } else if displayAssertionID != 0 {
            IOPMAssertionRelease(displayAssertionID)
            displayAssertionID = 0
        }
    }

    var isDisplayAwakeHeld: Bool { displayAssertionID != 0 }

    /// Presenter deck moved: mirror the page in the audience window.
    func presenterMoved(to index: Int) {
        if isPresenting && index != lastPresentedIndex {
            previousPresentedIndex = lastPresentedIndex
        }
        lastPresentedIndex = index
        if !isAudienceFrozen { audienceWindow?.goTo(index) }
        audienceWindow?.laserAt(0, 0, false)
        editorWindow?.laserAt(0, 0, false)
    }

    /// SlidePilot-style Go Back (⌃G): toggle between current and previously shown page.
    func goBackPresentation() {
        guard isPresenting, let prev = previousPresentedIndex, prev != lastPresentedIndex else { return }
        editorWindow?.goToPresentationIndex(prev)
    }

    /// Beamer frame navigation: jump over build steps of the current frame.
    func nextFramePresentation() {
        guard isPresenting, let doc = document, doc.isPDF, let pdf = doc.pdfDeck else { return }
        let cur = editorWindow?.presentationIndex ?? lastPresentedIndex
        if let target = pdf.nextFramePage(after: cur) { editorWindow?.jumpPresentationToPage(target) }
    }

    func previousFramePresentation() {
        guard isPresenting, let doc = document, doc.isPDF, let pdf = doc.pdfDeck else { return }
        let cur = editorWindow?.presentationIndex ?? lastPresentedIndex
        if let target = pdf.previousFramePage(before: cur) { editorWindow?.jumpPresentationToPage(target) }
    }

    /// Black screen toggle (B): hides preview and audience until pressed again.
    func toggleBlackout() {
        guard isPresenting else { return }
        if !isBlackedOut {
            if breakActive { endBreak() }
            if isAudienceFrozen {
                isAudienceFrozen = false
                editorWindow?.setFreezeUI(false)
                syncAudienceAfterFreeze()
            }
        }
        isBlackedOut.toggle()
        if isBlackedOut {
            clearWhiteCanvasIfNeeded()
            if isWhitedOut {
                isWhitedOut = false
                editorWindow?.setWhiteout(false)
                audienceWindow?.setWhiteout(false)
            }
            // Entering blackout: release active annotation tools so the
            // presenter can't draw/laser blind on the hidden slide.
            if isLaserOn {
                isLaserOn = false
                editorWindow?.setLaser(false)
                audienceWindow?.laserAt(0, 0, false)
            }
            if isInkOn {
                isInkOn = false
                editorWindow?.setInk(false)
            }
        }
        // ONLY the audience screen goes black. The presenter preview +
        // HUD notes/timer/next thumb stay visible; preview navigation locks.
        editorWindow?.setBlackout(isBlackedOut)
        audienceWindow?.setBlackout(isBlackedOut)
    }

    /// White screen toggle (W): SlidePilot-style white curtain for the audience.
    func toggleWhiteout() {
        guard isPresenting else { return }
        if !isWhitedOut {
            if breakActive { endBreak() }
            if isAudienceFrozen {
                isAudienceFrozen = false
                editorWindow?.setFreezeUI(false)
                syncAudienceAfterFreeze()
            }
        }
        isWhitedOut.toggle()
        if isWhitedOut {
            clearWhiteCanvasIfNeeded()
            if isBlackedOut {
                isBlackedOut = false
                editorWindow?.setBlackout(false)
                audienceWindow?.setBlackout(false)
            }
            if isLaserOn {
                isLaserOn = false
                editorWindow?.setLaser(false)
                audienceWindow?.laserAt(0, 0, false)
            }
            if isInkOn {
                isInkOn = false
                editorWindow?.setInk(false)
            }
        }
        editorWindow?.setWhiteout(isWhitedOut)
        audienceWindow?.setWhiteout(isWhitedOut)
    }

    /// Per-slide white canvas (⌃⇧K): blank white page with its own ink strokes.
    func toggleWhiteCanvas() {
        guard isPresenting, !isBlackedOut, !isWhitedOut, !isAudienceFrozen, !breakActive else { return }
        isWhiteCanvasOn.toggle()
        editorWindow?.setWhiteCanvas(isWhiteCanvasOn)
        audienceWindow?.setWhiteCanvas(isWhiteCanvasOn)
    }

    private func laserCustomJSONString() -> String {
        if let data = try? JSONSerialization.data(withJSONObject: laserCustomConfig),
           let s = String(data: data, encoding: .utf8) { return s }
        return "{}"
    }

    private func applyLaserStyleToWindows() {
        let json = laserCustomJSONString()
        editorWindow?.setLaserStyle(laserStyle, customJSON: json)
        audienceWindow?.setLaserStyle(laserStyle, customJSON: json)
    }

    func setLaserStyle(_ id: String) {
        let valid = ["laser", "dot", "ring", "custom"].contains(id) ? id : "laser"
        laserStyle = valid
        UserDefaults.standard.set(valid, forKey: "muyan.laserStyle")
        applyLaserStyleToWindows()
    }

    func debugPointerPanelVisible() -> Bool { pointerSettingsWindow?.window?.isVisible ?? false }

    func exportPointerConfig(to url: URL) -> Bool {
        guard JSONSerialization.isValidJSONObject(laserCustomConfig),
              let data = try? JSONSerialization.data(withJSONObject: laserCustomConfig, options: [.prettyPrinted, .sortedKeys]) else { return false }
        do { try data.write(to: url, options: .atomic); return true } catch { return false }
    }

    func importPointerConfig(from url: URL) -> Bool {
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        let allowedShapes = ["dot", "ring", "target", "square"]
        guard let shape = obj["shape"] as? String, allowedShapes.contains(shape) else { return false }
        guard let color = obj["color"] as? String, let size = obj["size"] as? NSNumber,
              let bw = obj["borderWidth"] as? NSNumber, let bc = obj["borderColor"] as? String else { return false }
        let hexColor = #"^#[0-9A-Fa-f]{6}([0-9A-Fa-f]{2})?$"#
        guard color.range(of: hexColor, options: .regularExpression) != nil,
              bc.range(of: hexColor, options: .regularExpression) != nil else { return false }
        let config: [String: Any] = [
            "shape": shape, "color": color, "size": max(4, min(120, size.doubleValue)),
            "borderWidth": max(0, min(20, bw.doubleValue)), "borderColor": bc,
            "shadow": (obj["shadow"] as? Bool) ?? false,
        ]
        setCustomLaserStyle(config)
        pointerSettingsWindow?.refreshFromModel()
        return true
    }

    func showPointerSettings() {
        if pointerSettingsWindow == nil { pointerSettingsWindow = PointerSettingsWindowController() }
        pointerSettingsWindow?.show()
    }

    func setCustomLaserStyle(_ config: [String: Any]) {
        laserCustomConfig = config
        if let data = try? JSONSerialization.data(withJSONObject: config) {
            UserDefaults.standard.set(data, forKey: "muyan.pointerCustom")
        }
        laserStyle = "custom"
        UserDefaults.standard.set("custom", forKey: "muyan.laserStyle")
        applyLaserStyleToWindows()
    }

    func toggleCrossfadeSetting() {
        editorWindow?.toggleCrossfadeSetting()
    }

    // MARK: - phone remote (local HTTP control page)

    func remoteStateJSON() -> String {
        let total = max(1, editorWindow?.presentationTotal ?? document?.deck.slides.count ?? 0)
        let sideNote = editorWindow?.currentHUDNotes ?? ""
        let embNote = editorWindow?.currentHUDEmbeddedNotes ?? ""
        let combinedNotes = [sideNote, embNote.isEmpty ? "" : "[PDF] " + embNote]
            .filter { !$0.isEmpty }.joined(separator: "\n")
        let payload: [String: Any] = [
            "presenting": isPresenting,
            "hasDocument": document != nil,
            "docTitle": document?.fileURL.deletingPathExtension().lastPathComponent ?? "",
            "slide": min(lastPresentedIndex + 1, total),
            "total": total,
            "fragment": editorWindow?.currentHUDFragmentVisible ?? 0,
            "black": isBlackedOut,
            "white": isWhitedOut,
            "whiteCanvas": isWhiteCanvasOn,
            "frozen": isAudienceFrozen,
            "stage": stageState.rawValue,
            "breakRemaining": breakRemainingSeconds,
            "zoom": Double(pdfZoomScale),
            "timerMode": editorWindow?.currentTimerMode ?? "stopwatch",
            "timerTarget": editorWindow?.currentTimerTarget ?? 0,
            "notes": combinedNotes,
            "elapsed": editorWindow?.currentTimerElapsed ?? 0,
            "timerRunning": editorWindow?.currentTimerRunning ?? false,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload),
           let s = String(data: data, encoding: .utf8) { return s }
        return "{}"
    }

    func handleRemoteAction(_ action: String, params: [String: String] = [:]) {
        switch action {
        case "start": if !isPresenting { startPresentation() }
        case "next":
            if !isPresenting { startPresentation() } else { advancePresentation() }
        case "prev": if isPresenting { editorWindow?.retreatPresentation() }
        case "back": goBackPresentation()
        case "black": toggleBlackout()
        case "white": toggleWhiteout()
        case "whitecanvas": toggleWhiteCanvas()
        case "freeze": toggleFreezeAudience()
        case "timer": editorWindow?.toggleTimerPauseFromRemote()
        case "zoomin": if document?.isPDF == true { zoomPDF(by: 0.25) }
        case "zoomout": if document?.isPDF == true { zoomPDF(by: -0.25) }
        case "zoomreset": if document?.isPDF == true { setPDFZoom(scale: 1, panX: 0, panY: 0) }
        case "pointer":
            if let xs = params["x"], let ys = params["y"], let x = Double(xs), let y = Double(ys) {
                let on = params["on"] != "0"
                showRemotePointer(x: x, y: y, on: on)
            }
        case "settimer":
            if let ms = params["minutes"], let m = Int(ms), m > 0 { editorWindow?.configureTimerFromRemote(minutes: min(180, m)) }
        case "end": endPresentation()
        default: break
        }
    }

    private func lanIPv4() -> String? {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0 else { return nil }
        defer { freeifaddrs(ifaddr) }
        var ptr = ifaddr
        while let cur = ptr {
            let flags = Int32(cur.pointee.ifa_flags)
            if let addr = cur.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET),
               (flags & IFF_LOOPBACK) == 0 {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                    let ip = String(cString: host)
                    if !ip.isEmpty { return ip }
                }
            }
            ptr = cur.pointee.ifa_next
        }
        return nil
    }

    private func makeQRImage(from text: String) -> NSImage? {
        guard let filter = CIFilter(name: "CIQRCodeGenerator") else { return nil }
        filter.setValue(text.data(using: .utf8), forKey: "inputMessage")
        filter.setValue("M", forKey: "inputCorrectionLevel")
        guard let out = filter.outputImage else { return nil }
        let scaled = out.transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        let rep = NSCIImageRep(ciImage: scaled)
        let img = NSImage(size: rep.size)
        img.addRepresentation(rep)
        return img
    }

    func startRemoteControl(showAlert: Bool = true, port: UInt16 = 8765, accessCode: String? = nil, pairingTTL: TimeInterval = RemotePairingPolicy.defaultTTL) -> Bool {
        remotePort = port
        if remoteServer == nil {
            let server = RemoteControlServer(port: port)
            server.stateProvider = { [weak self] in
                DispatchQueue.main.sync {
                    MainActor.assumeIsolated { self?.remoteStateJSON() ?? "{}" }
                }
            }
            server.actionHandler = { [weak self] action, params in
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.handleRemoteAction(action, params: params) }
                }
            }
            server.onTokensChanged = { [weak self] tokens in
                RemotePairingStore.saveTokens(tokens)
                DispatchQueue.main.async {
                    MainActor.assumeIsolated { self?.remoteTrustedTokens = tokens }
                }
            }
            remoteServer = server
        }
        let code: String
        if let accessCode, !accessCode.isEmpty {
            code = accessCode
        } else if !remoteAccessCode.isEmpty {
            code = remoteAccessCode
        } else {
            code = RemotePairingPolicy.generateCode()
        }
        remoteAccessCode = code
        let tokens = RemotePairingStore.loadTokens()
        remoteTrustedTokens = tokens
        remoteServer?.pairingCode = code
        remoteServer?.pairingCodeExpiresAt = Date().addingTimeInterval(pairingTTL)
        remoteServer?.trustedTokens = Set(tokens)
        do {
            try remoteServer?.start()
            isRemoteControlOn = true
        } catch {
            isRemoteControlOn = false
            return false
        }
        if showAlert { showRemoteInfoAlert(port: port) }
        return true
    }

    func removeRemoteTrustedToken(_ token: String) {
        let tokens = RemotePairingStore.removeToken(token, from: RemotePairingStore.loadTokens())
        remoteTrustedTokens = tokens
        remoteServer?.trustedTokens = Set(tokens)
    }

    func showPairedRemoteDevices() {
        let tokens = RemotePairingStore.loadTokens()
        remoteTrustedTokens = tokens
        if tokens.isEmpty {
            let a = NSAlert()
            a.messageText = L10n.t("已配对遥控设备", "Paired Remote Devices")
            a.informativeText = L10n.t("暂无已配对设备。开启手机遥控后，手机通过 6 位配对码连接。", "No paired devices yet. Start Phone Remote and pair a phone with the 6-digit code.")
            a.runModal()
            return
        }
        let popup = NSPopUpButton(frame: NSRect(x: 0, y: 4, width: 320, height: 28), pullsDown: false)
        for t in tokens {
            popup.addItem(withTitle: L10n.t("设备 …\(String(t.suffix(6)))", "Device …\(String(t.suffix(6)))"))
            popup.lastItem?.representedObject = t
        }
        let acc = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 64))
        let label = NSTextField(labelWithString: L10n.t("选择要移除的设备：", "Select a device to remove:"))
        label.frame = NSRect(x: 0, y: 38, width: 320, height: 18)
        acc.addSubview(label)
        acc.addSubview(popup)
        let a = NSAlert()
        a.messageText = L10n.t("已配对遥控设备", "Paired Remote Devices")
        a.informativeText = L10n.t("共 \(tokens.count) 台设备已配对。移除后该设备需要重新输入 6 位配对码。", "\(tokens.count) paired device(s). Removing a device forces it to pair again with the 6-digit code.")
        a.accessoryView = acc
        a.addButton(withTitle: L10n.t("移除所选", "Remove Selected"))
        a.addButton(withTitle: L10n.t("关闭", "Close"))
        if a.runModal() == .alertFirstButtonReturn,
           let t = popup.selectedItem?.representedObject as? String {
            removeRemoteTrustedToken(t)
        }
    }

    private func showRemoteInfoAlert(port: UInt16) {
        let ip = lanIPv4() ?? "127.0.0.1"
        let code = remoteAccessCode
        let url = "http://\(ip):\(port)/?k=\(code)"
        let pairedCount = RemotePairingStore.loadTokens().count
        let a = NSAlert()
        a.messageText = L10n.t("手机遥控已开启", "Phone Remote On")
        let waitingHint = isPresenting ? "" : L10n.t("\n（可提前连接好手机，演讲开始时自动进入控制界面）", "\n(You can connect your phone before starting; controls unlock automatically when the talk starts)")
        a.informativeText = L10n.t("在同一 Wi-Fi 下的手机浏览器打开（或扫描二维码）：\n\(url)\n\n6 位配对码：\(code)（10 分钟内有效；首次打开链接自动配对，或打开 http://\(ip):\(port) 手动输入）\n已配对设备：\(pairedCount) 台 · 仅用于可信局域网。", "Open on a phone browser on the same Wi-Fi (or scan the QR code):\n\(url)\n\n6-digit pairing code: \(code) (valid for 10 minutes; first open auto-pairs, or open http://\(ip):\(port) and enter it)\nPaired devices: \(pairedCount) · Trusted local network only.") + waitingHint
        if let qr = makeQRImage(from: url) {
            let iv = NSImageView(image: qr)
            iv.frame = NSRect(x: 0, y: 0, width: 150, height: 150)
            a.accessoryView = iv
        }
        a.addButton(withTitle: L10n.t("好", "OK"))
        a.addButton(withTitle: L10n.t("复制链接", "Copy Link"))
        if a.runModal() == .alertSecondButtonReturn {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(url, forType: .string)
        }
    }

    /// Generate a fresh 6-digit pairing code (invalidates the previous one).
    func refreshRemotePairingCode(showAlert: Bool = true, accessCode: String? = nil, pairingTTL: TimeInterval = RemotePairingPolicy.defaultTTL, port: UInt16? = nil) -> Bool {
        if !isRemoteControlOn {
            return startRemoteControl(showAlert: showAlert, port: port ?? remotePort, accessCode: accessCode, pairingTTL: pairingTTL)
        }
        let code: String
        if let accessCode, !accessCode.isEmpty { code = accessCode }
        else { code = RemotePairingPolicy.generateCode() }
        remoteAccessCode = code
        remoteServer?.pairingCode = code
        remoteServer?.pairingCodeExpiresAt = Date().addingTimeInterval(pairingTTL)
        if showAlert { showRemoteInfoAlert(port: remotePort) }
        return true
    }

    func stopRemoteControl(showAlert: Bool = true) {
        remoteServer?.stop()
        isRemoteControlOn = false
        remoteAccessCode = ""
        remoteServer?.pairingCodeExpiresAt = nil
        if showAlert {
            let a = NSAlert()
            a.messageText = L10n.t("手机遥控已停止", "Phone Remote Off")
            a.runModal()
        }
    }

    func toggleRemoteControl() {
        if isRemoteControlOn { stopRemoteControl() } else { _ = startRemoteControl() }
    }

    func toggleLaser() {
        guard isPresenting, !isBlackedOut, !isWhitedOut, !isAudienceFrozen, !breakActive else { return }
        isLaserOn.toggle()
        applyLaserStyleToWindows()
        editorWindow?.setLaser(isLaserOn)
        if !isLaserOn { audienceWindow?.laserAt(0, 0, false) }
    }

    func toggleInk() {
        guard isPresenting, !isBlackedOut, !isWhitedOut, !isAudienceFrozen, !breakActive else { return }
        isInkOn.toggle()
        editorWindow?.setInk(isInkOn)
    }

    func clearInk() {
        editorWindow?.clearInkAll()
        if !isAudienceFrozen { audienceWindow?.clearInk() }
    }

    func clearPageInk() {
        editorWindow?.clearPageInk()
    }

    func presenterLaserMoved(x: Double, y: Double, on: Bool) {
        guard !isAudienceFrozen else { return }
        audienceWindow?.laserAt(x, y, on)
    }

    func presenterInkSegment(x0: Double, y0: Double, x1: Double, y1: Double, color: String, width: Double, brush: String) {
        guard !isAudienceFrozen else { return }
        audienceWindow?.drawInk(x0: x0, y0: y0, x1: x1, y1: y1, color: color, width: width, brush: brush)
    }

    func presenterClearInk() {
        guard !isAudienceFrozen else { return }
        audienceWindow?.clearInk()
    }

    func presenterInkRedraw(slide: Int, json: String, white: Bool = false) {
        guard !isAudienceFrozen else { return }
        audienceWindow?.setInkStrokes(json, slide: slide, white: white)
    }

    func undoInk() {
        editorWindow?.undoInk()
    }

    func redoInk() {
        editorWindow?.redoInk()
    }

    func setInkColor(_ hex: String) {
        inkColor = hex
        UserDefaults.standard.set(hex, forKey: "muyan.inkColor")
        editorWindow?.setInkStyle(color: hex, width: nil, brush: nil)
    }

    func setInkWidth(_ width: Double) {
        inkWidth = width
        UserDefaults.standard.set(width, forKey: "muyan.inkWidth")
        editorWindow?.setInkStyle(color: nil, width: width, brush: nil)
    }

    func setInkBrush(_ brush: String) {
        inkBrush = brush
        UserDefaults.standard.set(brush, forKey: "muyan.inkBrush")
        editorWindow?.setInkStyle(color: nil, width: nil, brush: brush)
    }

    // MARK: - P10 data package (.muyan) & stored document data

    func exportDataPackage(to url: URL) -> Bool {
        guard let doc = document else { return false }
        let ink = loadSavedInkJSON() ?? editorWindow?.inkMapJSONSync()
        let data: Data?
        if doc.isPDF, let pdf = doc.pdfDeck {
            data = try? MuyanDataPackageStore.encode(pdfURL: doc.fileURL, pageCount: pdf.pageCount,
                                                      notes: pdf.notesByPage, inkJSON: ink,
                                                      ocr: pdf.ocrTextsByPage,
                                                      splitNotesMode: splitNotesMode(for: doc.fileURL).rawValue,
                                                      kind: "pdf")
        } else {
            let deck = doc.deck
            var notes: [String: String] = [:]
            for (i, slide) in deck.slides.enumerated() {
                let text = slide.notes.joined(separator: "\n")
                if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { notes["\(i)"] = text }
            }
            data = try? MuyanDataPackageStore.encode(pdfURL: doc.fileURL, pageCount: max(1, deck.slides.count),
                                                      notes: notes, inkJSON: ink, ocr: [:],
                                                      splitNotesMode: "off", kind: "markdown")
        }
        guard let data else { return false }
        do {
            try data.write(to: url, options: .atomic)
            return true
        } catch { return false }
    }

    @discardableResult
    func importDataPackage(from url: URL, interactive: Bool = true) -> MuyanDataPackageImportSummary? {
        guard let doc = document, let data = try? Data(contentsOf: url) else { return nil }
        if !doc.isPDF {
            return importMarkdownDataPackage(pkgData: data, doc: doc, interactive: interactive)
        }
        guard let pdf = doc.pdfDeck else { return nil }
        let pkg: MuyanDataPackage
        do { pkg = try MuyanDataPackageStore.decode(data: data) }
        catch {
            if interactive {
                let a = NSAlert(); a.messageText = L10n.t("无法导入数据包", "Cannot Import Data Package")
                a.informativeText = error.localizedDescription; a.runModal()
            }
            return nil
        }
        if interactive && (pkg.sourceFileName != doc.fileURL.lastPathComponent || pkg.pageCount != pdf.pageCount) {
            let a = NSAlert()
            a.messageText = L10n.t("数据包与当前文档不一致", "Package Does Not Match This Document")
            a.informativeText = L10n.t("数据包来自 \(pkg.sourceFileName)（\(pkg.pageCount) 页），当前文档是 \(doc.fileURL.lastPathComponent)（\(pdf.pageCount) 页）。仍要导入并替换现有备注/笔迹/OCR 吗？",
                                       "Package is from \(pkg.sourceFileName) (\(pkg.pageCount) pages), current document is \(doc.fileURL.lastPathComponent) (\(pdf.pageCount) pages). Import and replace notes/ink/OCR anyway?")
            a.addButton(withTitle: L10n.t("仍要导入", "Import Anyway"))
            a.addButton(withTitle: L10n.t("取消", "Cancel"))
            if a.runModal() != .alertFirstButtonReturn { return nil }
        }
        var warnings: [String] = []
        let page = editorWindow?.currentPreviewSlideIndex ?? 0
        pdf.notesByPage = pkg.notes
        savePDFNotes()
        if let ink = pkg.inkJSON, !ink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let d = ink.data(using: .utf8), let obj = try? JSONSerialization.jsonObject(with: d), obj is [String: Any] {
                editorWindow?.applyInkMap(ink)
                audienceWindow?.applyInkMap(ink)
                if let side = inkSidecarURL { try? ink.write(to: side, atomically: true, encoding: .utf8) }
            } else {
                warnings.append(L10n.t("笔迹数据无效，已跳过", "Invalid ink data skipped"))
            }
        } else {
            editorWindow?.applyInkMap("{}")
            audienceWindow?.applyInkMap("{}")
            if let side = inkSidecarURL { try? FileManager.default.removeItem(at: side) }
        }
        pdf.ocrTextsByPage = pkg.ocr
        if pkg.ocr.isEmpty {
            try? FileManager.default.removeItem(at: PDFOCRService.sidecarURL(for: doc.fileURL))
        } else {
            PDFOCRService.save(pages: pkg.ocr, for: doc.fileURL)
        }
        if let cf = pkg.settings["crossfade"] {
            let want = (cf == "1"), cur = SettingsStore.crossfade
            if want != cur { editorWindow?.toggleCrossfadeSetting() }
        }
        if let tm = pkg.settings["timerMode"] { UserDefaults.standard.set(tm, forKey: "muyan.timerMode") }
        if let tt = pkg.settings["timerTarget"], let v = Int(tt) { UserDefaults.standard.set(v, forKey: "muyan.timerTarget") }
        if let sp = pkg.settings["splitNotesMode"], let mode = PDFSplitNotesMode(rawValue: sp), mode != splitNotesMode(for: doc.fileURL) {
            setSplitNotesMode(mode)
        }
        editorWindow?.reloadPDFDeck(keeping: page)
        NotificationCenter.default.post(name: PDFOCRService.updatedNotification, object: nil)
        editorWindow?.refreshPDFOCRStatus()
        return MuyanDataPackageImportSummary(notes: pkg.notes.count, ink: pkg.inkJSON?.isEmpty == false, ocr: pkg.ocr.count, warnings: warnings)
    }

    private func importMarkdownDataPackage(pkgData: Data, doc: Document, interactive: Bool) -> MuyanDataPackageImportSummary? {
        let pkg: MuyanDataPackage
        do { pkg = try MuyanDataPackageStore.decode(data: pkgData) }
        catch {
            if interactive {
                let a = NSAlert(); a.messageText = L10n.t("无法导入数据包", "Cannot Import Data Package")
                a.informativeText = error.localizedDescription; a.runModal()
            }
            return nil
        }
        let slides = doc.deck.slides
        if interactive && (pkg.kind ?? "pdf") == "pdf" {
            let a = NSAlert()
            a.messageText = L10n.t("这是 PDF 文档的数据包", "This is a PDF data package")
            a.informativeText = L10n.t("当前打开的是 Markdown 文档，仅会导入可用的笔迹/设置，跳过 PDF 专属数据。", "The current document is Markdown; only compatible ink/settings will be imported.")
            a.addButton(withTitle: L10n.t("继续", "Continue"))
            a.addButton(withTitle: L10n.t("取消", "Cancel"))
            if a.runModal() != .alertFirstButtonReturn { return nil }
        }
        if interactive && (pkg.sourceFileName != doc.fileURL.lastPathComponent || pkg.pageCount != max(1, slides.count)) {
            let a = NSAlert()
            a.messageText = L10n.t("数据包与当前文档不一致", "Package Does Not Match This Document")
            a.informativeText = L10n.t("数据包来自 \(pkg.sourceFileName)（\(pkg.pageCount) 页），当前文档是 \(doc.fileURL.lastPathComponent)（\(max(1, slides.count)) 页）。仍要导入并替换现有备注/笔迹吗？", "Package is from \(pkg.sourceFileName) (\(pkg.pageCount) pages), current document is \(doc.fileURL.lastPathComponent) (\(max(1, slides.count)) pages). Import and replace existing notes/ink?")
            a.addButton(withTitle: L10n.t("仍要导入", "Import Anyway"))
            a.addButton(withTitle: L10n.t("取消", "Cancel"))
            if a.runModal() != .alertFirstButtonReturn { return nil }
        }
        var warnings: [String] = []
        var inkImported = false
        if let ink = pkg.inkJSON, !ink.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if let d = ink.data(using: .utf8), let obj = try? JSONSerialization.jsonObject(with: d), obj is [String: Any] {
                editorWindow?.applyInkMap(ink)
                audienceWindow?.applyInkMap(ink)
                if let side = inkSidecarURL { try? ink.write(to: side, atomically: true, encoding: .utf8) }
                inkImported = true
            } else {
                warnings.append(L10n.t("笔迹数据无效，已跳过", "Invalid ink data skipped"))
            }
        } else {
            editorWindow?.applyInkMap("{}")
            audienceWindow?.applyInkMap("{}")
            if let side = inkSidecarURL { try? FileManager.default.removeItem(at: side) }
        }
        var notesApplied = 0
        for (key, note) in pkg.notes {
            guard let idx = Int(key), idx >= 0, idx < slides.count else { continue }
            applyNote(slideIndex: idx, note: note)
            notesApplied += 1
        }
        if let cf = pkg.settings["crossfade"] {
            let want = (cf == "1"), cur = SettingsStore.crossfade
            if want != cur { editorWindow?.toggleCrossfadeSetting() }
        }
        if let tm = pkg.settings["timerMode"] { UserDefaults.standard.set(tm, forKey: "muyan.timerMode") }
        if let tt = pkg.settings["timerTarget"], let v = Int(tt) { UserDefaults.standard.set(v, forKey: "muyan.timerTarget") }
        editorWindow?.save()
        editorWindow?.renderToPreview()
        return MuyanDataPackageImportSummary(notes: notesApplied, ink: inkImported, ocr: 0, warnings: warnings)
    }

    func showExportDataPackagePanel() {
        guard let doc = document else { return }
        let panel = NSSavePanel()
        panel.title = L10n.t("导出文档数据包", "Export Data Package")
        panel.nameFieldStringValue = doc.fileURL.deletingPathExtension().lastPathComponent + ".muyan"
        panel.allowedContentTypes = [UTType(filenameExtension: "muyan") ?? .json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if exportDataPackage(to: url) {
            let a = NSAlert(); a.messageText = L10n.t("数据包已导出", "Data Package Exported")
            a.informativeText = url.path; a.runModal()
        }
    }

    func showImportDataPackagePanel() {
        guard let doc = document else { return }
        let panel = NSOpenPanel()
        panel.title = L10n.t("导入文档数据包", "Import Data Package")
        panel.allowedContentTypes = [UTType(filenameExtension: "muyan") ?? .json, .json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if let s = importDataPackage(from: url, interactive: true) {
            let a = NSAlert(); a.messageText = L10n.t("数据包已导入", "Data Package Imported")
            var msg = L10n.t("备注 \(s.notes) 页 · OCR \(s.ocr) 页 · 笔迹：\(s.ink ? "已导入" : "无")",
                             "Notes \(s.notes) pages · OCR \(s.ocr) pages · Ink: \(s.ink ? "imported" : "none")")
            if !s.warnings.isEmpty { msg += "\n" + s.warnings.joined(separator: "\n") }
            a.informativeText = msg; a.runModal()
        }
    }

    private(set) var debugLastRemotePointer = ""

    private func showRemotePointer(x: Double, y: Double, on: Bool) {
        debugLastRemotePointer = "\(x),\(y),\(on)"
        guard isPresenting, !isAudienceFrozen, !breakActive else { return }
        audienceWindow?.laserAt(x, y, on)
        editorWindow?.laserAt(x, y, on)
    }

    func debugStoredDataWindowVisible() -> Bool { storedDataWindow?.window?.isVisible ?? false }

    func showStoredDataManager() {
        if storedDataWindow == nil { storedDataWindow = StoredDataWindowController() }
        storedDataWindow?.show(folder: document?.fileURL.deletingLastPathComponent()
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first)
    }

    // MARK: - PDF notes sidecar (JSON beside the PDF)

    var notesSidecarURL: URL? {
        document?.fileURL.deletingPathExtension().appendingPathExtension("muyan-notes.json")
    }

    func loadPDFNotes(for url: URL) -> [String: String] {
        let side = url.deletingPathExtension().appendingPathExtension("muyan-notes.json")
        guard let data = try? Data(contentsOf: side),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: String] else { return [:] }
        return obj.filter { !$0.value.isEmpty }
    }

    func savePDFNotes() {
        guard let doc = document, doc.isPDF, let side = notesSidecarURL else { return }
        let notes = doc.pdfDeck?.notesByPage ?? [:]
        if notes.isEmpty {
            try? FileManager.default.removeItem(at: side)
            return
        }
        if let data = try? JSONSerialization.data(withJSONObject: notes, options: [.prettyPrinted, .sortedKeys]) {
            try? data.write(to: side, options: .atomic)
        }
    }

    /// Entries for the HUD page/bookmark jump menu (PDF bookmarks first, then pages).
    func pdfJumpMenuItems() -> [(title: String, index: Int)] {
        guard let doc = document, let pdf = doc.pdfDeck else { return [] }
        var items: [(title: String, index: Int)] = []
        for entry in pdf.outlineEntries {
            let indent = String(repeating: "  ", count: max(0, entry.level))
            items.append((indent + entry.title + "  ·  \(entry.pageIndex + 1)", entry.pageIndex))
        }
        if !items.isEmpty {
            items.append(("————", -1))
        }
        for i in 0..<pdf.pageCount {
            items.append((L10n.t("第 \(i + 1) 页", "Page \(i + 1)"), i))
        }
        return items
    }

    // MARK: - annotations sidecar (JSON beside the deck)

    /// `deck.muyan-ink.json` next to the Markdown file. The .md itself is
    /// never modified with annotations.
    var inkSidecarURL: URL? {
        document?.fileURL.deletingPathExtension().appendingPathExtension("muyan-ink.json")
    }

    func loadSavedInkJSON() -> String? {
        guard let url = inkSidecarURL,
              let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data),
              obj is [String: Any] else { return nil }
        return text
    }

    /// Called whenever strokes change (draw end / undo / clear): write the
    /// sidecar JSON, or remove it when empty. Skipped during presentation
    /// start/end cleanup so exiting does not erase saved annotations.
    func persistAnnotations() {
        guard !suppressInkPersistence, let url = inkSidecarURL else { return }
        editorWindow?.inkMapJSON { [weak self] json in
            guard let self, !self.suppressInkPersistence else { return }
            if json.isEmpty || json == "{}" {
                try? FileManager.default.removeItem(at: url)
            } else {
                try? json.write(to: url, atomically: true, encoding: .utf8)
            }
        }
    }

    func handlePDFLink(kind: String, target: String) {
        if kind == "page", let idx = Int(target), idx >= 0 {
            if isPresenting { editorWindow?.jumpPresentationToPage(idx) }
            else { editorWindow?.jumpToSlide(idx) }
        } else if kind == "url", let url = URL(string: target) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - PDF zoom & pan

    func setPDFZoom(scale: CGFloat, panX: CGFloat, panY: CGFloat) {
        let s = min(4, max(1, scale))
        let px = s == 1 ? 0 : panX
        let py = s == 1 ? 0 : panY
        pdfZoomScale = s
        pdfZoomPanX = px
        pdfZoomPanY = py
        editorWindow?.setPDFZoom(s, panX: px, panY: py)
        audienceWindow?.setPDFZoom(s, panX: px, panY: py)
        editorWindow?.updatePDFZoomUI(s)
    }

    func previewPDFZoomChanged(scale: CGFloat, panX: CGFloat, panY: CGFloat) {
        let s = min(4, max(1, scale))
        pdfZoomScale = s
        pdfZoomPanX = s == 1 ? 0 : panX
        pdfZoomPanY = s == 1 ? 0 : panY
        audienceWindow?.setPDFZoom(s, panX: pdfZoomPanX, panY: pdfZoomPanY)
        editorWindow?.updatePDFZoomUI(s)
    }

    func zoomPDF(by delta: CGFloat) {
        let next = min(4, max(1, pdfZoomScale + delta))
        if next == 1 { setPDFZoom(scale: 1, panX: 0, panY: 0) }
        else { setPDFZoom(scale: next, panX: pdfZoomPanX, panY: pdfZoomPanY) }
    }

    func resetPDFZoomIfNeeded() {
        guard pdfZoomScale != 1 || pdfZoomPanX != 0 || pdfZoomPanY != 0 else { return }
        setPDFZoom(scale: 1, panX: 0, panY: 0)
    }

    func broadcastSearchHighlights(_ rects: [CGRect]) {
        editorWindow?.setSearchHighlights(rects)
        audienceWindow?.setSearchHighlights(rects)
    }

    func clearPDFSearchHighlights() {
        editorWindow?.clearSearchHighlights()
        audienceWindow?.clearSearchHighlights()
    }

    // MARK: - OCR (scanned PDFs, Vision framework)

    private var ocrGeneration = 0
    private(set) var ocrProgress: (done: Int, total: Int)?

    var ocrStatusText: String {
        guard let p = ocrProgress else { return "" }
        return "OCR \(p.done)/\(p.total)"
    }

    /// Kick off background OCR for pages without a text layer (cache first).
    func startPDFOCRIfNeeded(url: URL) {
        ocrGeneration += 1
        let gen = ocrGeneration
        guard let doc = document, doc.isPDF, let pdf = doc.pdfDeck else {
            ocrProgress = nil
            return
        }
        if pdf.ocrTextsByPage.isEmpty {
            pdf.ocrTextsByPage = PDFOCRService.load(for: url)
        }
        let missing = pdf.pagesNeedingOCR().filter {
            (pdf.ocrTextsByPage["\($0)"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !missing.isEmpty else {
            ocrProgress = nil
            return
        }
        ocrProgress = (0, missing.count)
        editorWindow?.refreshPDFOCRStatus()
        DispatchQueue.global(qos: .utility).async {
            var done = 0
            for page in missing {
                let text = PDFOCRService.recognize(url: url, pageIndex: page)
                done += 1
                let stepDone = done
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.ocrGeneration == gen else { return }
                    if let text { self.document?.pdfDeck?.setOCRText(text, pageIndex: page) }
                    self.ocrProgress = stepDone >= missing.count ? nil : (stepDone, missing.count)
                    if let pages = self.document?.pdfDeck?.ocrTextsByPage {
                        PDFOCRService.save(pages: pages, for: url)
                    }
                    NotificationCenter.default.post(name: PDFOCRService.updatedNotification, object: nil)
                    self.editorWindow?.refreshPDFOCRStatus()
                }
            }
        }
    }

    func rerunPDFOCR() {
        guard let doc = document, doc.isPDF, let pdf = doc.pdfDeck else { return }
        pdf.ocrTextsByPage = [:]
        try? FileManager.default.removeItem(at: PDFOCRService.sidecarURL(for: doc.fileURL))
        startPDFOCRIfNeeded(url: doc.fileURL)
    }

    func togglePDFThumbnails() {
        guard document?.isPDF == true else { return }
        editorWindow?.togglePDFThumbnails()
    }

    func showPDFSearch() {
        guard document?.isPDF == true else { return }
        editorWindow?.showPDFSearch()
    }

    /// Export the current PDF with the saved per-page ink strokes flattened on top.
    func exportAnnotatedPDFWithInkAnnotations(to url: URL, includeWhiteCanvas: Bool = true) -> Bool {
        guard let doc = document, doc.isPDF else { return false }
        let side = doc.fileURL.deletingPathExtension().appendingPathExtension("muyan-ink.json")
        let ink = (try? String(contentsOf: side, encoding: .utf8)) ?? (editorWindow?.inkMapJSONSync())
        return PDFInkExporter.exportWithAnnotations(pdfURL: doc.fileURL, inkJSON: ink, to: url, includeWhiteCanvas: includeWhiteCanvas)
    }

    func exportAnnotatedPDF(to url: URL, includeWhiteCanvas: Bool = false) -> Bool {
        guard let doc = document, doc.isPDF else { return false }
        let side = doc.fileURL.deletingPathExtension().appendingPathExtension("muyan-ink.json")
        let ink = (try? String(contentsOf: side, encoding: .utf8))
            ?? (editorWindow?.inkMapJSONSync())
        return PDFInkExporter.export(pdfURL: doc.fileURL, inkJSON: ink, to: url, includeWhiteCanvas: includeWhiteCanvas)
    }

    func exportAnnotations(to url: URL, completion: @escaping (Bool) -> Void) {
        editorWindow?.inkMapJSON { json in
            if json.isEmpty || json == "{}" {
                completion(false)
                return
            }
            do {
                try json.write(to: url, atomically: true, encoding: .utf8)
                completion(true)
            } catch { completion(false) }
        }
    }

    func importAnnotations(from url: URL, completion: @escaping (Bool) -> Void) {
        guard let data = try? Data(contentsOf: url),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              JSONSerialization.isValidJSONObject(obj),
              let text = String(data: data, encoding: .utf8) else {
            completion(false)
            return
        }
        editorWindow?.applyInkMap(text)
        audienceWindow?.applyInkMap(text)
        if let sidecar = inkSidecarURL {
            try? text.write(to: sidecar, atomically: true, encoding: .utf8)
        }
        completion(true)
    }

    func exportAnnotatedPNG(to url: URL, completion: @escaping (Bool) -> Void) {
        let snap = { [weak self] in
            self?.editorWindow?.snapshotPNG(to: url, completion: completion)
        }
        editorWindow?.inkMapJSON { [weak self] current in
            guard let self else { return }
            if (current.isEmpty || current == "{}"), let saved = self.loadSavedInkJSON() {
                self.editorWindow?.applyInkMap(saved)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { MainActor.assumeIsolated { snap() } }
            } else {
                snap()
            }
        }
    }

    /// Fragment-only step inside the current slide: mirror to the audience.
    func presenterFragmentMoved(slide: Int, fragment: Int) {
        audienceWindow?.goToSlide(slide, fragment: fragment)
    }

    /// A click inside the (local) audience window advances the talk just like
    /// clicking the presenter preview or the HUD Next button.
    func advancePresentation() {
        guard isPresenting, !isBlackedOut else { return }
        editorWindow?.advancePresentation()
    }

    /// Navigation coming from the audience window itself (keyboard, click,
    /// right-click): drive the master presenter editor so every window syncs.
    func audienceNav(_ action: String) {
        guard isPresenting, !isBlackedOut else { return }
        switch action {
        case "next": editorWindow?.advancePresentation()
        case "prev": editorWindow?.retreatPresentation()
        case "first": editorWindow?.presentationJump(first: true)
        case "last": editorWindow?.presentationJump(first: false)
        default: break
        }
    }

    /// Notes pane edited in the presenter window: rewrite that slide's
    /// `<!-- ... -->` comment in the document (body untouched).
    func applyNote(slideIndex: Int, note: String) {
        if let doc = document, doc.isPDF {
            guard let pdf = doc.pdfDeck, slideIndex >= 0, slideIndex < pdf.pageCount else { return }
            let trimmed = note
            // Beamer build steps share one note across the whole frame.
            let frame = pdf.frame(forPage: slideIndex)
            for p in frame.start...frame.end {
                if trimmed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    pdf.notesByPage.removeValue(forKey: "\(p)")
                } else {
                    pdf.notesByPage["\(p)"] = trimmed
                }
            }
            savePDFNotes()
            return
        }
        guard let ed = editorWindow else { return }
        let current = ed.currentText()
        let updated = MarkdownPipeline.updateNote(in: current, slideIndex: slideIndex, note: note)
        guard updated != current else { return }
        ed.applyTextReplacementPreservingCaret(updated, quiet: true)
    }

    /// Quick-edit panel (presenter window) committed new text: push it into
    /// the shared editor buffer so every window follows.
    func updateTextFromPresenter(_ text: String) {
        guard let ed = editorWindow else { return }
        guard text != ed.currentText() else { return }
        ed.applyTextReplacement(text)
    }

    /// Newly rendered deck: hand it to the other windows (they keep their
    /// own current page; Reveal reload preserves it).
    func publish(deck: MarkdownDeck) {
        if isAudienceFrozen {
            pendingDeckWhileFrozen = deck
            return
        }
        audienceWindow?.pushDeck(deck)
    }

    // MARK: - external changes (FSEvents)

    /// PDF recompiled on disk (LaTeX/XeLaTeX etc.): rebuild the image deck and
    /// keep the current page, like SlidePilot's auto-reload.
    private func reloadPDFIfChanged(_ doc: Document) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: doc.fileURL.path),
              let mtime = attrs[.modificationDate] as? Date,
              let size = (attrs[.size] as? NSNumber)?.int64Value else { return }
        if mtime == doc.pdfModDate && size == doc.pdfFileSize { return }
        guard let fresh = PDFDeck(url: doc.fileURL, splitMode: splitNotesMode(for: doc.fileURL)) else { return }
        fresh.notesByPage = doc.pdfDeck?.notesByPage ?? [:]
        fresh.ocrTextsByPage = PDFOCRService.load(for: doc.fileURL)
        let page = isPresenting ? lastPresentedIndex : (editorWindow?.currentPreviewSlideIndex ?? 0)
        doc.pdfDeck = fresh
        doc.pdfModDate = mtime
        doc.pdfFileSize = size
        editorWindow?.reloadPDFDeck(keeping: page)
        startPDFOCRIfNeeded(url: doc.fileURL)
    }

    func externalFileChanged() {
        guard let doc = document else { return }
        if doc.isPDF {
            reloadPDFIfChanged(doc)
            return
        }
        guard let data = try? Data(contentsOf: doc.fileURL) else { return }
        let diskText = String(decoding: data, as: UTF8.self)
        guard diskText != doc.text else { return }  // our own save

        doc.externalModified = Int(Date().timeIntervalSince1970 * 1000)
        if editorWindow?.isBufferClean() ?? true {
            // clean buffer: silent reload of both text and decks
            editorWindow?.loadText(diskText)
            reloadAll()
        } else {
            // unsaved edits: ask the user
            editorWindow?.showConflictBanner(diskText: diskText)
        }
    }

    func resolveConflict(overwriteMe: Bool, diskText: String) {
        guard let doc = document else { return }
        if overwriteMe {
            editorWindow?.loadText(diskText)
        } else {
            doc.save()   // keep mine: write buffer to disk
            doc.externalModified = 0
        }
        editorWindow?.hideConflictBanner()
        reloadAll()
    }

    func reloadAll() {
        guard let doc = document else { return }
        audienceWindow?.reload(document: doc)
        editorWindow?.renderToPreview()
    }
}

extension NSAlert {
    convenience init(error message: String) {
        self.init()
        messageText = message
        addButton(withTitle: L10n.t("好", "OK"))
        addButton(withTitle: L10n.t("取消", "Cancel"))
    }
}
