import AppKit
import Foundation
import WebKit

/// Current project: folder + slide file.
@MainActor
final class Document {
    let folderURL: URL
    let fileURL: URL
    var text: String
    private(set) var bookmark: Data?
    var externalModified = 0   // epoch ms of last external change

    init(folderURL: URL, fileURL: URL, text: String, bookmark: Data? = nil) {
        self.folderURL = folderURL
        self.fileURL = fileURL
        self.text = text
        self.bookmark = bookmark
    }

    var deck: MarkdownDeck {
        MarkdownPipeline.render(text: text)
    }

    /// Persist the editor buffer. Returns false when nothing to write.
    @discardableResult
    func save() -> Bool {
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

/// App-wide state: current document + window controllers.
@MainActor
final class AppModel {
    static let shared = AppModel()
    private init() {}

    var document: Document?
    var editorWindow: EditorWindowController?
    private var newDeckSheet: NewDeckSheet?
    private var themeSheet: ThemeSheet?
    private var settingsWindow: SettingsWindowController?
    private var searchWindow: LibrarySearchWindowController?
    private var revealHelpWindow: RevealHelpWindowController?
    var audienceWindow: AudienceWindowController?
    var welcomeWindow: WelcomeWindowController?
    var presenterWindow: PresenterWindowController?

    // MARK: - open / save

    func openFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.title = L10n.t("打开幻灯片目录（含 .md 幻灯片文件）", "Open a folder containing .md slides")
        guard panel.runModal() == .OK, let url = panel.url else { return }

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
        let bookmark = try? url.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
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
        document = Document(folderURL: folderURL, fileURL: fileURL, text: text, bookmark: bookmark)
        editorWindow?.reloadDocument()
        audienceWindow?.reload(document: document!)
        presenterWindow?.reload(document: document!)
        editorWindow?.startWatching()
        NSApplication.shared.activate(ignoringOtherApps: true)
    }

    /// Open by filesystem path (CLI arg / `open -a Muyan`).
    func openPath(_ path: String) {
        let url = URL(fileURLWithPath: path)
        var isDir: ObjCBool = false
        FileManager.default.fileExists(atPath: path, isDirectory: &isDir)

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

    // MARK: - presentation mode (one action)

    private(set) var isPresenting = false
    private(set) var isBlackedOut = false
    private(set) var isLaserOn = false
    private(set) var isInkOn = false
    private(set) var inkColor = "#ff3b30"
    private(set) var inkWidth: Double = 4
    /// Called whenever presentation mode starts or ends (toolbar state).
    var onPresentationChange: ((Bool) -> Void)?
    private var escMonitor: Any?
    private var presenterScreen: NSScreen?
    private var lastPresentedIndex = 0
    private(set) var screenObserverInstalled = false

    /// One click: presenter window on this screen + fullscreen audience on
    /// another screen. Single-display machines get the presenter window only.
    func startPresentation() {
        guard document != nil else { return }
        guard !isPresenting else {
            if SettingsStore.presentationIntegrated {
                editorWindow?.showWindow(nil)
                editorWindow?.window?.makeKeyAndOrderFront(nil)
                if editorWindow?.isPresentationViewActive != true {
                    editorWindow?.enterPresentationMode()
                }
            } else {
                presenterWindow?.showWindow(nil)
            }
            return
        }
        isPresenting = true
        isBlackedOut = false
        isLaserOn = false
        isInkOn = false
        if let savedColor = UserDefaults.standard.string(forKey: "muyan.inkColor") { inkColor = savedColor }
        let savedWidth = UserDefaults.standard.double(forKey: "muyan.inkWidth")
        if savedWidth > 0 { inkWidth = savedWidth }
        editorWindow?.setLaser(false)
        editorWindow?.setInk(false)
        editorWindow?.clearInkAll()
        editorWindow?.setInkStyle(color: inkColor, width: inkWidth)
        presenterWindow?.setLaser(false)
        presenterWindow?.setInk(false)
        presenterWindow?.clearInk()
        presenterWindow?.setInkStyle(color: inkColor, width: inkWidth)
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
        let integrated = SettingsStore.presentationIntegrated

        if integrated {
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
            return
        }

        let pres = ensurePresenterWindow()
        pres.showWindow(nil)

        if screens.count >= 2, let audienceScreen = screens.first(where: { $0 !== editorScreen }) {
            if let p = pres.window, let s = editorScreen {
                p.setFrame(Self.centeredFrame(for: p, on: s), display: true)
            }
            ensureAudienceWindow().present(on: audienceScreen)
            // Keep the presenter window key so arrow keys keep driving the talk.
            pres.window?.makeKeyAndOrderFront(nil)
            presenterScreen = editorScreen
            if SettingsStore.presenterFill {
                pres.applyFill(true, screen: editorScreen)
                editorWindow?.window?.miniaturize(nil)
            }
        } else {
            if let s = NSScreen.main {
                if SettingsStore.presenterFill {
                    pres.applyFill(true, screen: s)
                    editorWindow?.window?.miniaturize(nil)
                } else if let p = pres.window {
                    p.setFrame(s.visibleFrame.insetBy(dx: 24, dy: 24), display: true)
                }
            }
            if ProcessInfo.processInfo.environment["SD_FORCE_SINGLE"] != "1",
               !UserDefaults.standard.bool(forKey: "muyan.singleScreenTip") {
                UserDefaults.standard.set(true, forKey: "muyan.singleScreenTip")
                let alert = NSAlert()
                alert.messageText = L10n.t("单屏模式：演讲者视图", "Single display: presenter view")
                alert.informativeText = L10n.t(
                    "已打开演讲者窗（幻灯片 + 备注 + 计时）。接上投影仪后按 ⇧⌘A 打开全屏观众窗；按 Esc 结束演讲。",
                    "Presenter view opened (slides + notes + timer). With a projector attached press ⇧⌘A for the fullscreen audience window; Esc ends the talk.")
                alert.runModal()
            }
        }
        installEscMonitor()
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
        let lastSlide = max(lastPresentedIndex, presenterWindow?.currentIndex ?? 0)
        isPresenting = false
        onPresentationChange?(false)
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        NotificationCenter.default.removeObserver(self, name: NSApplication.didChangeScreenParametersNotification, object: nil)
        screenObserverInstalled = false
        isBlackedOut = false
        isLaserOn = false
        isInkOn = false
        editorWindow?.setBlackout(false)
        editorWindow?.setLaser(false)
        editorWindow?.setInk(false)
        editorWindow?.clearInkAll()
        presenterWindow?.setBlackout(false)
        presenterWindow?.setLaser(false)
        presenterWindow?.setInk(false)
        presenterWindow?.clearInk()
        audienceWindow?.setBlackout(false)
        audienceWindow?.setLaser(false)
        audienceWindow?.clearInk()
        audienceWindow?.leavePresentationStyle()
        audienceWindow?.close()
        presenterWindow?.applyFill(false, screen: nil)
        presenterWindow?.close()
        if SettingsStore.presentationIntegrated {
            editorWindow?.exitPresentationMode(lastSlide: lastSlide)
        }
        // Resume editing exactly where the talk ended.
        editorWindow?.showWindow(nil)
        editorWindow?.jumpToSlide(lastSlide)
        if let ed = editorWindow?.window {
            if ed.isMiniaturized { ed.deminiaturize(nil) }
            ed.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func installEscMonitor() {
        guard escMonitor == nil else { return }
        escMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == 53 { // Esc
                if self.audienceWindow?.exitFillIfNeeded() == true {
                    return nil
                }
                self.endPresentation()
                return nil
            }
            if let chars = event.charactersIgnoringModifiers?.lowercased(),
               !event.modifierFlags.contains(.command),
               self.editorWindow?.isEditorFocused() != true,
               self.presenterWindow?.isTextEditing() != true,
               self.isPresenting {
                if chars == "b" { self.toggleBlackout(); return nil }
                if chars == "l" { self.toggleLaser(); return nil }
                if chars == "p" { self.toggleInk(); return nil }
                if chars == "z" { self.undoInk(); return nil }
            }
            return event
        }
    }

    // MARK: - independent window closes

    /// Each presentation window closes only itself. The presentation state
    /// ends on Esc / End Talk, or automatically once no presentation window
    /// is left open.
    func presenterWindowWillClose() {
        lastPresentedIndex = presenterWindow?.currentIndex ?? lastPresentedIndex
        presenterWindow?.applyFill(false, screen: nil)
        restoreEditorWindow()
        // The closing window still reports isVisible here — only the OTHER
        // presentation window decides whether the talk lives on.
        guard isPresenting else { return }
        if audienceWindow?.window?.isVisible != true { finishPresentation() }
    }

    func moveAudienceToCurrentSpace() {
        ensureAudienceWindow().moveToActiveSpace()
    }

    /// Toggle the local audience window between floating window and borderless fill.
    func toggleAudienceFill() {
        ensureAudienceWindow().toggleFill()
    }

    /// Move the audience window to a specific Mission Control desktop.
    func moveAudience(toSpaceID id: UInt64) {
        guard let space = DesktopSpaces.list().first(where: { $0.id == id }) else { return }
        let ac = ensureAudienceWindow()
        guard let w = ac.window else { return }
        // Cross-display desktop: first put the window on that display in the
        // right style (external → borderless fullscreen, editor display →
        // local floating window), then send it to the chosen desktop.
        if space.displayID != 0, let targetScreen = DesktopSpaces.screen(forDisplayID: space.displayID),
           targetScreen !== w.screen {
            let editorScreen = editorWindow?.window?.screen
            if targetScreen !== editorScreen {
                ac.present(on: targetScreen)
            } else {
                ac.leavePresentationStyle()
                ac.presentWindowed(on: targetScreen)
            }
            editorWindow?.refreshHUDMoveButton()
        }
        DesktopSpaces.move(w, toSpaceID: id)
        // If the target is the desktop we're on, make sure it is visible.
        if space.isCurrent {
            w.orderFrontRegardless()
        }
    }

    func audienceWindowWillClose() {
        audienceWindow?.leavePresentationStyle()
        // Integrated layout: the editor (with live preview + HUD) is still the
        // presenter view, so closing the audience window must not end the talk.
        if SettingsStore.presentationIntegrated, isPresenting {
            return
        }
        restoreEditorWindow()
        guard isPresenting else { return }
        if presenterWindow?.window?.isVisible != true { finishPresentation() }
    }

    /// Nothing left on screen: quietly restore the editor (no extra closes).
    private func finishPresentation() {
        NotificationCenter.default.removeObserver(self, name: NSApplication.didChangeScreenParametersNotification, object: nil)
        screenObserverInstalled = false
        isPresenting = false
        onPresentationChange?(false)
        if let monitor = escMonitor {
            NSEvent.removeMonitor(monitor)
            escMonitor = nil
        }
        editorWindow?.showWindow(nil)
        if SettingsStore.presentationIntegrated {
            editorWindow?.exitPresentationMode(lastSlide: lastPresentedIndex)
        }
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

    /// Editing during a talk: in the integrated layout the source editor is
    /// already live, so just put focus in it at the current slide.
    func editCurrentSlide() {
        if isPresenting, SettingsStore.presentationIntegrated {
            editorWindow?.focusEditorForLiveEdit()
            return
        }
        editorWindow?.showWindow(nil)
    }

    /// ⌘E: edit the deck from inside the talk.
    func quickEdit() {
        if isPresenting, SettingsStore.presentationIntegrated {
            editorWindow?.focusEditorForLiveEdit()
            return
        }
        let win = ensurePresenterWindow()
        win.showWindow(nil)
        win.toggleQuickEdit()
    }

    /// Menu toggle: switch the presenter between fill and windowed mid-talk.
    func presentAgain() {
        let pres = ensurePresenterWindow()
        pres.showWindow(nil)
        if isPresenting, SettingsStore.presenterFill {
            pres.applyFill(true, screen: presenterScreen ?? NSScreen.main)
        }
    }

    /// Presenter-side control: close the projector window, or bring it back
    /// on the other screen. Audience itself is click-through on purpose.
    func toggleAudienceWindow() {
        if audienceWindow?.window?.isVisible == true {
            audienceWindow?.close()
            return
        }
        let target = NSScreen.screens.first(where: { $0 !== presenterScreen }) ?? NSScreen.main
        ensureAudienceWindow().present(on: target ?? NSScreen.screens[0])
    }

    func applyPresenterFillNow() {
        guard isPresenting else { return }
        presenterWindow?.applyFill(SettingsStore.presenterFill, screen: presenterScreen)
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
            let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            SettingsStore.editorDark = dark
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

    /// Presenter deck moved: mirror the page in the audience window.
    func presenterMoved(to index: Int) {
        lastPresentedIndex = index
        audienceWindow?.goTo(index)
    }

    /// Black screen toggle (B): hides preview and audience until pressed again.
    func toggleBlackout() {
        guard isPresenting else { return }
        isBlackedOut.toggle()
        editorWindow?.setBlackout(isBlackedOut)
        presenterWindow?.setBlackout(isBlackedOut)
        audienceWindow?.setBlackout(isBlackedOut)
    }

    func toggleLaser() {
        guard isPresenting else { return }
        isLaserOn.toggle()
        editorWindow?.setLaser(isLaserOn)
        presenterWindow?.setLaser(isLaserOn)
        if !isLaserOn { audienceWindow?.laserAt(0, 0, false) }
    }

    func toggleInk() {
        guard isPresenting else { return }
        isInkOn.toggle()
        editorWindow?.setInk(isInkOn)
        presenterWindow?.setInk(isInkOn)
    }

    func clearInk() {
        editorWindow?.clearInkAll()
        presenterWindow?.clearInk()
        audienceWindow?.clearInk()
    }

    func presenterLaserMoved(x: Double, y: Double, on: Bool) {
        audienceWindow?.laserAt(x, y, on)
    }

    func presenterInkSegment(x0: Double, y0: Double, x1: Double, y1: Double, color: String, width: Double) {
        audienceWindow?.drawInk(x0: x0, y0: y0, x1: x1, y1: y1, color: color, width: width)
    }

    func presenterClearInk() {
        audienceWindow?.clearInk()
    }

    func presenterInkRedraw(json: String) {
        audienceWindow?.setInkStrokes(json)
    }

    func undoInk() {
        editorWindow?.undoInk()
    }

    func setInkColor(_ hex: String) {
        inkColor = hex
        UserDefaults.standard.set(hex, forKey: "muyan.inkColor")
        editorWindow?.setInkStyle(color: hex, width: nil)
        presenterWindow?.setInkStyle(color: hex, width: inkWidth)
    }

    func setInkWidth(_ width: Double) {
        inkWidth = width
        UserDefaults.standard.set(width, forKey: "muyan.inkWidth")
        editorWindow?.setInkStyle(color: nil, width: width)
        presenterWindow?.setInkStyle(color: inkColor, width: width)
    }

    /// Fragment-only step inside the current slide: mirror to the audience.
    func presenterFragmentMoved(slide: Int, fragment: Int) {
        audienceWindow?.goToSlide(slide, fragment: fragment)
    }

    /// A click inside the (local) audience window advances the talk just like
    /// clicking the presenter preview or the HUD Next button.
    func advancePresentation() {
        guard isPresenting else { return }
        if SettingsStore.presentationIntegrated {
            editorWindow?.advancePresentation()
        } else {
            presenterWindow?.advance()
        }
    }

    /// Notes pane edited in the presenter window: rewrite that slide's
    /// `<!-- ... -->` comment in the document (body untouched).
    func applyNote(slideIndex: Int, note: String) {
        guard let ed = editorWindow else { return }
        let current = ed.currentText()
        let updated = MarkdownPipeline.updateNote(in: current, slideIndex: slideIndex, note: note)
        guard updated != current else { return }
        ed.applyTextReplacementPreservingCaret(updated)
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
        audienceWindow?.pushDeck(deck)
        presenterWindow?.pushDeck(deck)
    }

    // MARK: - external changes (FSEvents)

    func externalFileChanged() {
        guard let doc = document else { return }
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
        presenterWindow?.reload(document: doc)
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
