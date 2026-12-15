import AppKit
import PDFKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var recentMenu: NSMenu?
    private var audienceSpaceMenu: NSMenu?
    private var presenterFillItem: NSMenuItem?
    /// Dock click / app reopen: bring the editor back even if every window
    /// was closed while a talk was ending.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if AppModel.shared.document == nil {
            AppModel.shared.showWelcomeIfNeeded()
        } else {
            AppModel.shared.showEditorWindow()
        }
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon
        }
        AppModel.shared.applyAppearance(SettingsStore.appearance, save: false)
        buildMenus()
        if AppModel.shared.editorWindow == nil {
            AppModel.shared.editorWindow = EditorWindowController()
        }
        NSApplication.shared.activate(ignoringOtherApps: true)

        // The file may have arrived via an open-document AppleEvent before
        // this window existed — reload so the UI reflects it.
        if AppModel.shared.document != nil {
            AppModel.shared.editorWindow?.reloadDocument()
        }

        // `Muyan path/to/file.md` or `open -a Muyan file.md`
        if let path = CommandLine.arguments.dropFirst().first, FileManager.default.fileExists(atPath: path) {
            AppModel.shared.openPath(path)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_WELCOME"] == "1" {
            UserDefaults.standard.removeObject(forKey: "muyan.didOnboard")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.showWelcomeIfNeeded() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
                MainActor.assumeIsolated {
                    print("WELCOME_WINDOWS: \(NSApp.windows.filter { $0.isVisible }.map { $0.title }) editorVisible=\(AppModel.shared.editorWindow?.window?.isVisible ?? false)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

                                if ProcessInfo.processInfo.environment["SD_SMOKE_SIDEBAR_PAUSE"] == "1" {
            UserDefaults.standard.set(URL(fileURLWithPath: "sample").path, forKey: "muyan.libraryRoot")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.debugShowLibraryTab() }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_NEWDECK_SELECT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.presentNewDeck() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated { AppModel.shared.newDeckDebugSelectTemplate(4) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    print("NEWDECK_SELECT: \(AppModel.shared.newDeckDebugSelected())")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_HOLD"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    print("HOLD: \(AppModel.shared.editorWindow?.debugTopBar() ?? "-")")
                    fflush(stdout)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SCREENPLUG"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    let ac = AppModel.shared.audienceWindow
                    print("PLUG_BEFORE: observer=\(AppModel.shared.screenObserverInstalled) \(ac?.debugFillState() ?? "-") screen=\(ac?.window?.screen?.localizedName ?? "-") frame=\(ac?.window?.frame ?? .zero)")
                    NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    let ac = AppModel.shared.audienceWindow
                    let scr = ac?.window?.screen
                    print("PLUG_AFTER: \(ac?.debugFillState() ?? "-") screen=\(scr?.localizedName ?? "-") frame=\(ac?.window?.frame ?? .zero) screenFrame=\(scr?.frame ?? .zero) match=\(ac?.window?.frame == scr?.frame)")
                    if let d = DesktopSpaces.displays(audienceScreen: nil, editorScreen: AppModel.shared.editorWindow?.window?.screen).first(where: { $0.isEditorScreen }) {
                        AppModel.shared.moveAudience(toDisplayID: d.id)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    let ac = AppModel.shared.audienceWindow
                    print("PLUG_BACK: \(ac?.debugFillState() ?? "-") screen=\(ac?.window?.screen?.localizedName ?? "-") frame=\(ac?.window?.frame ?? .zero)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_DISPLAYS"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                MainActor.assumeIsolated {
                    let ds = DesktopSpaces.displays(audienceScreen: AppModel.shared.audienceWindow?.window?.screen,
                                                    editorScreen: AppModel.shared.editorWindow?.window?.screen)
                    print("DISPLAYS: \(ds.map { "\($0.label)[id=\($0.id),aud=\($0.isCurrent),ed=\($0.isEditorScreen)]" }.joined(separator: " | ")) observer=\(AppModel.shared.screenObserverInstalled)")
                    if let d = ds.first {
                        AppModel.shared.moveAudience(toDisplayID: d.id)
                        print("DISPLAYS_MOVE: \(AppModel.shared.audienceWindow?.debugFillState() ?? "-") audScreen=\(AppModel.shared.audienceWindow?.window?.screen?.localizedName ?? "-")")
                    }
                    let spaces = DesktopSpaces.list()
                    print("DISPLAYS_SPACES: \(spaces.map { "\($0.label)" }.joined(separator: ","))")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_AUDFILL"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    let ac = AppModel.shared.audienceWindow
                    let w = ac?.window
                    let before = w?.frame ?? .zero
                    ac?.fillScreen()
                    let scr = w?.screen?.frame ?? .zero
                    print("AUD_FILL: \(ac?.debugFillState() ?? "-") style=\(Int(w?.styleMask.rawValue ?? 0)) frame=\(w?.frame ?? .zero) screen=\(scr) before=\(before)")
                    ac?.toggleFill()
                    print("AUD_UNFILL: \(ac?.debugFillState() ?? "-") style=\(Int(w?.styleMask.rawValue ?? 0)) frame=\(w?.frame ?? .zero) titled=\(w?.styleMask.contains(.titled) ?? false) frameRestored=\(w?.frame.origin == before.origin && w?.frame.size == before.size)")
                    NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil)
                    print("SCREENCHANGE: posted, presenting=\(AppModel.shared.isPresenting) audVisible=\(AppModel.shared.audienceWindow?.window?.isVisible ?? false)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SPACES"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    let spaces = DesktopSpaces.list()
                    print("SPACES: \(spaces.map { "\($0.label)[id=\($0.id)\($0.isCurrent ? ",current" : "")]" }.joined(separator: " | "))")
                    if let w = AppModel.shared.audienceWindow?.window {
                        print("SPACES_BEFORE: \(DesktopSpaces.spaces(for: w))")
                        if let other = spaces.first(where: { !$0.isCurrent }) {
                            AppModel.shared.moveAudience(toSpaceID: other.id)
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    if let w = AppModel.shared.audienceWindow?.window {
                        print("SPACES_AFTER_MOVE: windowSpaces=\(DesktopSpaces.spaces(for: w)) visibleOnCurrent=\(w.isVisible)")
                        if let cur = DesktopSpaces.list().first(where: { $0.isCurrent }) {
                            AppModel.shared.moveAudience(toSpaceID: cur.id)
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    if let w = AppModel.shared.audienceWindow?.window {
                        print("SPACES_BACK: windowSpaces=\(DesktopSpaces.spaces(for: w)) visible=\(w.isVisible) \(AppModel.shared.editorWindow?.debugMoveButton() ?? "-")")
                    }
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SINGLEAUD"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                MainActor.assumeIsolated {
                    let aw = AppModel.shared.audienceWindow?.window
                    print("SINGLEAUD: presenting=\(AppModel.shared.isPresenting) audVisible=\(aw?.isVisible ?? false) audKey=\(aw?.isKeyWindow ?? false) frame=\(aw?.frame ?? .zero) mask=\(aw?.styleMask.rawValue ?? 0) behavior=\(aw?.collectionBehavior.rawValue ?? 0) titleVis=\(aw?.titleVisibility.rawValue ?? -1) editorVisible=\(AppModel.shared.editorWindow?.window?.isVisible ?? false) hud=\(AppModel.shared.editorWindow?.debugHUDInfo() ?? "-")")
                    print("SINGLEAUD_MOVEUI: \(AppModel.shared.editorWindow?.debugMoveButton() ?? "-")")
                    AppModel.shared.moveAudienceToCurrentSpace()
                    let aw2 = AppModel.shared.audienceWindow?.window
                    print("SINGLEAUD_MOVED: visible=\(aw2?.isVisible ?? false) behavior=\(aw2?.collectionBehavior.rawValue ?? 0)")
                    AppModel.shared.editorWindow?.debugMovePreview(to: 2)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.audienceWindow?.debugIndex { idx in
                        print("SINGLEAUD_SYNC: audIndex=\(idx) hudPage=\(AppModel.shared.editorWindow?.debugHUDInfo() ?? "-")")
                        fflush(stdout)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_LIVEEDIT"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            let tmp = "/tmp/muyan_live_edit.md"
            if let src = try? Data(contentsOf: URL(fileURLWithPath: "sample/slides.md")) {
                try? src.write(to: URL(fileURLWithPath: tmp))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(tmp) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.debugMovePreview(to: 2) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.debugInsertAtCaret("\n\nLIVE-EDIT-OK") }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    let text = ed?.currentText() ?? ""
                    let disk = (try? String(contentsOfFile: tmp, encoding: .utf8)) ?? ""
                    print("LIVEEDIT: present=\(AppModel.shared.isPresenting) hud=\(ed?.debugHUDInfo() ?? "-") caret=\(ed?.debugCaretInfo() ?? "-") inMem=\(text.contains("LIVE-EDIT-OK")) onDisk=\(disk.contains("LIVE-EDIT-OK"))")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_CARET_SYNC"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    print("CARET_BEFORE: \(AppModel.shared.editorWindow?.debugCaretInfo() ?? "-")")
                    AppModel.shared.startPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.debugMovePreview(to: 3) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) {
                MainActor.assumeIsolated {
                    print("CARET_AFTER: \(AppModel.shared.editorWindow?.debugCaretInfo() ?? "-")")
                    AppModel.shared.editorWindow?.debugMovePreview(to: 1)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    print("CARET_BACK: \(AppModel.shared.editorWindow?.debugCaretInfo() ?? "-")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_APPEARANCE"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    print("APPEARANCE_INIT: mode=\(SettingsStore.appearance) darkPaper=\(EditorStyle.currentPalette.bg.brightnessComponent < 0.5)")
                    AppModel.shared.applyAppearance("light")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    print("APPEARANCE_LIGHT: mode=\(SettingsStore.appearance) darkPaper=\(EditorStyle.currentPalette.bg.brightnessComponent < 0.5) app=\(NSApp.appearance?.name.rawValue ?? "system")")
                    AppModel.shared.applyAppearance("dark")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    print("APPEARANCE_DARK: mode=\(SettingsStore.appearance) darkPaper=\(EditorStyle.currentPalette.bg.brightnessComponent < 0.5) app=\(NSApp.appearance?.name.rawValue ?? "system")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_P1"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    print("P1: \(AppModel.shared.editorWindow?.debugFrame() ?? "-") \(AppModel.shared.editorWindow?.debugP1Info() ?? "-")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MODES"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    print("MODES_SPLIT: \(ed?.debugModeInfo() ?? "-")")
                    ed?.setEditorMode(.edit)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    print("MODES_EDIT: \(ed?.debugModeInfo() ?? "-")")
                    ed?.setEditorMode(.preview)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    print("MODES_PREVIEW: \(ed?.debugModeInfo() ?? "-")")
                    ed?.setEditorMode(.split)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    print("MODES_BACK: \(AppModel.shared.editorWindow?.debugModeInfo() ?? "-")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_TEMPLATES"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                MainActor.assumeIsolated {
                    print("TEMPLATES: all=\(DeckTemplates.all.count) themes=\(DeckTemplates.themes().count) userDir=\(DeckTemplates.userTemplatesDir().path)")
                    for t in DeckTemplates.all {
                        let md = t.build("black", "slide")
                        let deck = MarkdownPipeline.render(text: md)
                        print("TPL \(t.id) slides=\(deck.slides.count) chars=\(md.count)")
                    }
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_NEWDECK_PAUSE"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.presentNewDeck() }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SETTINGS_LIB"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.showSettings() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.settingsDebugSelectLibraryTab()
                    print("SETTINGS_LIB: path=\(AppModel.shared.settingsDebugLibraryPath())")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SETTINGS_LIB_PAUSE"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated { AppModel.shared.showSettings() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated { AppModel.shared.settingsDebugSelectLibraryTab() }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_NEWDECKDIR"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                MainActor.assumeIsolated {
                    let dir = AppModel.shared.newDeckSaveDirectory()
                    let inside = AppModel.shared.isInLibrary(URL(fileURLWithPath: "sample/slides.md"))
                    let outside = AppModel.shared.isInLibrary(URL(fileURLWithPath: "/tmp/outside.md"))
                    print("NEWDECK_DIR: \(dir.path) inside=\(inside) outside=\(outside)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SIDEBAR"] == "1" {
            let sample = URL(fileURLWithPath: "sample").path
            UserDefaults.standard.set(sample, forKey: "muyan.libraryRoot")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    ed?.debugShowLibraryTab()
                    print("SIDEBAR: decks=\(ed?.debugDeckCount() ?? -1) sidebarVisible=\(ed?.debugSidebarVisible() ?? false)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_RECENTS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.window?.orderOut(nil)
                    AppModel.shared.showWelcome()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    print("RECENTS: count=\(AppModel.shared.welcomeWindow?.debugRecentCount() ?? -1)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_CLOSEPRESENTER"] == "1" {
            UserDefaults.standard.removeObject(forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.debugMovePreview(to: 3) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.window?.performClose(nil) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    print("AFTER_CLOSE_BTN: presenting=\(AppModel.shared.isPresenting) viewActive=\(ed?.isPresentationViewActive ?? false) editorVisible=\(ed?.window?.isVisible ?? false) audienceVisible=\(AppModel.shared.audienceWindow?.window?.isVisible ?? false) page=\(ed?.debugHUDInfo() ?? "-") toolbarLabel=\(ed?.presentToolbarItem?.label ?? "nil")")
                    AppModel.shared.startPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    print("RESUMED: presenting=\(AppModel.shared.isPresenting) viewActive=\(ed?.isPresentationViewActive ?? false) page=\(ed?.debugHUDInfo() ?? "-") audience=\(AppModel.shared.audienceIndex)")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.4) {
                MainActor.assumeIsolated {
                    print("ENDED: presenting=\(AppModel.shared.isPresenting)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_EDITORCLOSE"] == "1" {
            UserDefaults.standard.removeObject(forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.close() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    print("EDITOR_CLOSE: presenting=\(AppModel.shared.isPresenting) editorVisible=\(AppModel.shared.editorWindow?.window?.isVisible ?? false) audienceVisible=\(AppModel.shared.audienceWindow?.window?.isVisible ?? false)")
                    AppModel.shared.showEditorWindow()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.8) {
                MainActor.assumeIsolated {
                    print("EDITOR_REOPEN: editorVisible=\(AppModel.shared.editorWindow?.window?.isVisible ?? false) key=\(AppModel.shared.editorWindow?.window?.isKeyWindow ?? false)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_RESTART"] == "1" {
            UserDefaults.standard.removeObject(forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    print("CYCLE1_ON: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "-")")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    print("CYCLE1_OFF: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "-")")
                    AppModel.shared.startPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.6) {
                MainActor.assumeIsolated {
                    let toolbar = AppModel.shared.editorWindow?.window?.toolbar?.isVisible ?? true
                    print("CYCLE2_ON: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "-") toolbarVisible=\(toolbar)")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.0) {
                MainActor.assumeIsolated {
                    print("CYCLE2_OFF: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "-")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

                                if ProcessInfo.processInfo.environment["SD_SMOKE_INTEGRATED"] == "1" {
            UserDefaults.standard.removeObject(forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    let presenterVisible = AppModel.shared.presenterWindow?.window?.isVisible ?? false
                    let aud = AppModel.shared.audienceWindow?.window
                    print("INTEGRATED_ON: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "nil") presenterVisible=\(presenterVisible) audienceMask=\(Int(aud?.styleMask.rawValue ?? 0)) notes[\(AppModel.shared.editorWindow?.debugHUDNotes() ?? "-")]")
                    AppModel.shared.editorWindow?.debugMovePreview(to: 3)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.8) {
                MainActor.assumeIsolated {
                    print("INTEGRATED_NAV: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "nil") notes[\(AppModel.shared.editorWindow?.debugHUDNotes() ?? "-")]")
                    AppModel.shared.editorWindow?.debugSetHUDNote("HUD-NOTE 测试")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) {
                MainActor.assumeIsolated {
                    let text = AppModel.shared.editorWindow?.currentText() ?? ""
                    print("HUD_NOTE_WRITTEN: \(text.contains("HUD-NOTE 测试"))")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.6) {
                MainActor.assumeIsolated {
                    print("INTEGRATED_OFF: \(AppModel.shared.editorWindow?.debugHUDInfo() ?? "nil") presenting=\(AppModel.shared.isPresenting) caretSlide=\(AppModel.shared.editorWindow?.debugCaretSlide() ?? -1)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PRESENT5"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    print("TOOLBAR_START: label=\(AppModel.shared.editorWindow?.presentToolbarItem?.label ?? "nil") presenting=\(AppModel.shared.isPresenting)")
                    AppModel.shared.editorWindow?.toolbarPresent()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.8) {
                MainActor.assumeIsolated {
                    let titles = NSApp.windows.filter { $0.isVisible }.map(\.title)
                    print("TOOLBAR_END: label=\(AppModel.shared.editorWindow?.presentToolbarItem?.label ?? "nil") presenting=\(AppModel.shared.isPresenting) windows=\(titles)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PRESENT4"] == "1" {
            UserDefaults.standard.removeObject(forKey: "muyan.presenterFill")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    let pw = AppModel.shared.presenterWindow?.window
                    let ed = AppModel.shared.editorWindow?.window
                    let aud = AppModel.shared.audienceWindow?.window
                    print("WINDOWED: fill=\(SettingsStore.presenterFill) presenterMask=\(Int(pw?.styleMask.rawValue ?? 0)) resizable=\(pw?.styleMask.contains(.resizable) ?? false) audienceMask=\(Int(aud?.styleMask.rawValue ?? 0)) editorMini=\(ed?.isMiniaturized ?? true) editorVisible=\(ed?.isVisible ?? false)")
                    AppModel.shared.presenterWindow?.close()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow?.window
                    print("CLOSE_PRESENTER: presenting=\(AppModel.shared.isPresenting) audienceVisible=\(AppModel.shared.audienceWindow?.window?.isVisible ?? false) editorVisible=\(ed?.isVisible ?? false) editorMini=\(ed?.isMiniaturized ?? true)")
                    AppModel.shared.audienceWindow?.close()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow?.window
                    print("ALL_CLOSED: presenting=\(AppModel.shared.isPresenting) editorVisible=\(ed?.isVisible ?? false) editorMini=\(ed?.isMiniaturized ?? true)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_BUTTONS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    print("PRESENTER_BUTTONS: \(AppModel.shared.presenterWindow?.debugButtonTitles() ?? [])")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PRESENT3"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated { AppModel.shared.presenterWindow?.close() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    print("CLOSE_PRESENTER: presenting=\(AppModel.shared.isPresenting) audienceVisible=\(AppModel.shared.audienceWindow?.window?.isVisible ?? false)")
                    AppModel.shared.presentAgain()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    print("REOPEN_PRESENTER: presenting=\(AppModel.shared.isPresenting) presenterVisible=\(AppModel.shared.presenterWindow?.window?.isVisible ?? false)")
                    AppModel.shared.audienceWindow?.close()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                MainActor.assumeIsolated {
                    print("CLOSE_AUDIENCE: presenting=\(AppModel.shared.isPresenting) presenterVisible=\(AppModel.shared.presenterWindow?.window?.isVisible ?? false)")
                    AppModel.shared.presenterWindow?.close()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.0) {
                MainActor.assumeIsolated {
                    let mini = AppModel.shared.editorWindow?.window?.isMiniaturized ?? true
                    print("ALL_CLOSED: presenting=\(AppModel.shared.isPresenting) editorMini=\(mini) editorVisible=\(AppModel.shared.editorWindow?.window?.isVisible ?? false)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PRESENT2"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    let pw = AppModel.shared.presenterWindow?.window
                    let fill = pw?.styleMask.contains(.borderless) ?? false
                    let frame = pw?.frame ?? .zero
                    let screen = pw?.screen?.frame ?? .zero
                    let mini = AppModel.shared.editorWindow?.window?.isMiniaturized ?? false
                    print("FILL_ON: borderless=\(fill) frame=\(frame) screen=\(screen) editorMini=\(mini)")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                MainActor.assumeIsolated { AppModel.shared.audienceWindow?.close() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    print("AFTER_CLOSE_AUDIENCE: presenting=\(AppModel.shared.isPresenting) presenterVisible=\(AppModel.shared.presenterWindow?.window?.isVisible ?? false)")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) {
                MainActor.assumeIsolated {
                    let mini = AppModel.shared.editorWindow?.window?.isMiniaturized ?? true
                    let titles = NSApp.windows.filter { $0.isVisible }.map(\.title)
                    print("AFTER_END: presenting=\(AppModel.shared.isPresenting) editorMini=\(mini) windows=\(titles)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_FS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.window?.toggleFullScreen(nil)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                MainActor.assumeIsolated {
                    let pw = AppModel.shared.presenterWindow?.window
                    let aw = AppModel.shared.audienceWindow?.window
                    print("FS_TEST: presenterFS=\(pw?.styleMask.contains(.fullScreen) ?? false) presenterVisible=\(pw?.isVisible ?? false) audienceVisible=\(aw?.isVisible ?? false) audienceFrame=\(aw?.frame ?? .zero)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_NEXTPREVIEW"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated { AppModel.shared.ensurePresenterWindow().showWindow(nil) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugNextInfo { print("NEXT@0: \($0)") }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated { AppModel.shared.presenterWindow?.debugMove(to: 2) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugNextInfo { info in
                        print("NEXT@2: \(info)")
                        AppModel.shared.presenterWindow?.debugMove(to: 5)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugNextInfo { info in
                        print("NEXT@last: \(info)")
                        fflush(stdout)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PRESENT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    let titles = NSApp.windows.filter { $0.isVisible }.map(\.title)
                    let aud = AppModel.shared.audienceWindow?.window
                    let style = Int(aud?.styleMask.rawValue ?? 0) == 0 ? "borderless(mask=0)" : "titled(mask=\(Int(aud?.styleMask.rawValue ?? 0)))"
                    print("PRESENT_ON: presenting=\(AppModel.shared.isPresenting) windows=\(titles) page=\(AppModel.shared.presenterWindow?.debugInfo() ?? "nil")")
                    print("AUDIENCE_STYLE: \(style) ignoresMouse=\(aud?.ignoresMouseEvents ?? false) level=\(aud?.level.rawValue ?? -1) key=\(NSApp.keyWindow?.title ?? "nil")")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                MainActor.assumeIsolated { AppModel.shared.presenterWindow?.debugMove(to: 3) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.8) {
                MainActor.assumeIsolated {
                    AppModel.shared.endPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        MainActor.assumeIsolated {
                            let titles = NSApp.windows.filter { $0.isVisible }.map(\.title)
                            let slide = AppModel.shared.editorWindow?.debugCaretSlide() ?? -1
                            print("PRESENT_OFF: presenting=\(AppModel.shared.isPresenting) windows=\(titles) caretSlide=\(slide)")
                            fflush(stdout)
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_BACKLOG"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                MainActor.assumeIsolated {
                    let dir = DeckTemplates.userTemplatesDir()
                    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    let demo = dir.appendingPathComponent("demo-smoke.md")
                    try? "# 冒烟模板\n\n内容".write(to: demo, atomically: true, encoding: .utf8)
                    let ids = DeckTemplates.all.map(\.id)
                    print("TEMPLATES: count=\(ids.count) hasUser=\(ids.contains("user:demo-smoke"))")
                    print("RECENT: \(RecentFiles.paths().first ?? "-")")
                    try? FileManager.default.removeItem(at: demo)
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SHOT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.debugSnapshot(URL(fileURLWithPath: "/tmp/shot.png")) { ok in
                        print("SHOT_OK: \(ok)")
                        fflush(stdout)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_COLOR"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.debugEval("""
                    (function(){
                      var h1 = document.querySelector('.slides section h1');
                      var cs = h1 ? getComputedStyle(h1) : null;
                      var r = document.querySelector('.reveal');
                      return JSON.stringify({
                        h1: h1 ? h1.textContent : null,
                        color: cs ? cs.color : null,
                        fontSize: cs ? cs.fontSize : null,
                        h1Rect: h1 ? (function(){var b=h1.getBoundingClientRect();return {x:b.x,y:b.y,w:b.width,h:b.height};})() : null,
                        revealBg: r ? getComputedStyle(r).backgroundColor : null,
                        theme: (document.getElementById('sd-theme')||{}).href || null,
                        scale: (window.Reveal && Reveal.getScale) ? Reveal.getScale() : null,
                        visible: cs ? {op: cs.opacity, vis: cs.visibility, disp: cs.display, overflow: cs.overflow} : null,
                        secRect: (function(){var s=document.querySelector('section.present');if(!s)return null;var b=s.getBoundingClientRect();return {x:b.x,y:b.y,w:b.width,h:b.height};})(),
                        slidesTf: getComputedStyle(document.querySelector('.slides')).transform,
                        h1Parent: h1 ? h1.parentElement.className : null
                      });
                    })()
                    """) { out in
                        print("COLOR: \(out ?? "nil")")
                        fflush(stdout)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_EXPORT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    let dir = URL(fileURLWithPath: "/tmp/muyan_export")
                    try? FileManager.default.removeItem(at: dir)
                    AppModel.shared.editorWindow?.exportSlides(asPDF: false, to: dir) { result in
                        switch result {
                        case .success(let n):
                            let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
                            print("EXPORT_IMAGES: \(n) files=\(files.count) sample=\(files.sorted().first ?? "-")")
                        case .failure(let e):
                            print("EXPORT_IMAGES_FAIL: \(e)")
                        }
                        let pdfURL = URL(fileURLWithPath: "/tmp/muyan_export.pdf")
                        try? FileManager.default.removeItem(at: pdfURL)
                        AppModel.shared.editorWindow?.exportSlides(asPDF: true, to: pdfURL) { result in
                            if case .success(let n) = result, let doc = PDFDocument(url: pdfURL) {
                                let size = (try? FileManager.default.attributesOfItem(atPath: pdfURL.path)[.size] as? NSNumber)?.intValue ?? 0
                                print("EXPORT_PDF: pages=\(doc.pageCount) expected=\(n) bytes=\(size)")
                            } else {
                                print("EXPORT_PDF_FAIL")
                            }
                            fflush(stdout)
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_EDITORPLUS"] == "1" {
            SettingsStore.spellCheck = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.applyEditorSettings()
        // Belt and braces: if a previous run left the pointer hidden, make
        // sure every display shows it again on launch.
        for screen in NSScreen.screens {
            if let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value {
                CGDisplayShowCursor(id)
            }
        }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                MainActor.assumeIsolated {
                    print("SPELL: " + (AppModel.shared.editorWindow?.debugSpellState() ?? "nil"))
                    let before = AppModel.shared.editorWindow?.debugOutlineTitles() ?? ""
                    AppModel.shared.editorWindow?.debugDragMove(from: 0, to: 2)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            let after = AppModel.shared.editorWindow?.debugOutlineTitles() ?? ""
                            print("REORDER before=[\(before)] after=[\(after)]")
                            SettingsStore.spellCheck = false
                            fflush(stdout)
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_CLEAN"] == "1" {
            SettingsStore.cleanOnSave = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                MainActor.assumeIsolated { AppModel.shared.save() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    let path = AppModel.shared.document?.fileURL.path ?? ""
                    let body = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
                    print("CLEAN_SAVE: trailingSpace=\(body.contains("  \n")) blankRun=\(body.contains("\n\n\n")) endsNL=\(body.hasSuffix("\n")) path=\(path)")
                    SettingsStore.cleanOnSave = false
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_EXAMPLE"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.didOnboard")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated { AppModel.shared.openExampleDeck() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                MainActor.assumeIsolated {
                    let title = AppModel.shared.editorWindow?.window?.title ?? "nil"
                    let path = AppModel.shared.document?.fileURL.path ?? "nil"
                    print("EXAMPLE_OPEN: title=\(title) path=\(path)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        AppModel.shared.editorWindow?.applyEditorSettings()
        // Belt and braces: if a previous run left the pointer hidden, make
        // sure every display shows it again on launch.
        for screen in NSScreen.screens {
            if let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value {
                CGDisplayShowCursor(id)
            }
        }
        if AppModel.shared.document == nil {
            AppModel.shared.showWelcomeIfNeeded()
        } else {
            AppModel.shared.editorWindow?.showWindow(nil)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_LOOP"] == "1" {
            let box = TickBox()
            Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
                box.tick += 1
                let n = box.tick
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.smokeProbe { report in
                        print("SMOKE_LOOP \(n): \(report)")
                        fflush(stdout)
                        if n >= 8 { exit(0) }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SETTINGS"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.showSettings()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        MainActor.assumeIsolated {
                            let titles = NSApplication.shared.windows.compactMap(\.title).filter { !$0.isEmpty }
                            print("SETTINGS_WINDOWS: \(titles)")
                            if let win = NSApplication.shared.windows.first(where: { $0.title == L10n.t("设置", "Settings") }),
                               let tv = win.contentView as? NSTabView {
                                print("SETTINGS_TABS: " + tv.tabViewItems.map(\.label).joined(separator: ","))
                                if let first = tv.tabViewItems.first?.view {
                                    let labels = first.subviews.compactMap { v -> String? in
                                        guard let t = v as? NSTextField else { return nil }
                                        return "\(t.stringValue)@y\(Int(t.frame.origin.y))"
                                    }
                                    print("GENERAL_LABELS: " + labels.joined(separator: " | "))
                                    let popups = first.subviews.compactMap { ($0 as? NSPopUpButton)?.itemTitles.joined(separator: "/") }
                                    print("GENERAL_POPUPS: " + popups.joined(separator: "  ||  "))
                                }
                            }
                            fflush(stdout)
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MERMAID"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.debugMermaidCount { n in
                        print("MERMAID_SVG: \(n)")
                        fflush(stdout)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_OUTLINE"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                MainActor.assumeIsolated {
                    print("OUTLINE: " + (AppModel.shared.editorWindow?.debugOutlineInfo() ?? "nil"))
                    // exercise focus mode toggling (layout sanity, no crash)
                    AppModel.shared.editorWindow?.toggleFocusMode()
                    AppModel.shared.editorWindow?.toggleFocusMode()
                    print("FOCUS_TOGGLED: ok")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SOURCECLICK"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.debugClickFirstSource() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    let line = AppModel.shared.editorWindow?.debugCaretLine() ?? -1
                    print("SOURCE_CLICK_LINE: \(line)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PRESENTER"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.ensurePresenterWindow().showWindow(nil)
                    AppModel.shared.ensureAudienceWindow().showWindow(nil)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugMove(to: 2)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugMove(to: 1)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.8) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugSetNotes("SYNC-TEST 备注")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.2) {
                MainActor.assumeIsolated {
                    let p = AppModel.shared.presenterWindow?.debugInfo() ?? "nil"
                    let text = AppModel.shared.editorWindow?.currentText() ?? ""
                    print("PRESENTER: " + p)
                    print("NOTE_WRITTEN_BACK: \(text.contains("SYNC-TEST 备注"))")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    AppModel.shared.presenterWindow?.debugQuickTest()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.2) {
                MainActor.assumeIsolated {
                    let text = AppModel.shared.editorWindow?.currentText() ?? ""
                    print("QUICK_WRITTEN_BACK: \(text.contains("QUICK-TEST 面板"))")
                    AppModel.shared.audienceWindow?.debugIndex { idx in
                        print("AUDIENCE: " + idx)
                        fflush(stdout)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_EDIT"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    // bold the first line's content, then insert a table
                    let ns = ed.currentText() as NSString
                    let target = ns.range(of: "热更新")
                    if target.location != NSNotFound {
                        ed.textView.setSelectedRange(target)
                        ed.boldSelection()
                    }
                    let boldOK = ed.currentText().contains("**热更新")
                    ed.insertTable()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        MainActor.assumeIsolated {
                            let text = ed.currentText()
                            print("EDIT_TABLE: \(text.contains("| 列 1 |"))")
                            print("EDIT_BOLD: \(boldOK)")
                            print("STATUS: " + ed.debugStatus())
                            fflush(stdout)
                        }
                    }
                }
            }
        }

        if let idxStr = ProcessInfo.processInfo.environment["SD_SMOKE_TRANSITION"], let idx = Int(idxStr) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    let popup = EditorWindowController.toolbarTransitionPopup
                    popup.selectItem(at: idx)
                    AppModel.shared.editorWindow?.toolbarTransitionChanged()
                }
            }
        }

        if let idxStr = ProcessInfo.processInfo.environment["SD_SMOKE_TOOLBAR"], let idx = Int(idxStr) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    let popup = EditorWindowController.toolbarThemePopup
                    popup.selectItem(at: idx)
                    AppModel.shared.editorWindow?.toolbarThemeChanged()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            let t = AppModel.shared.editorWindow?.currentText() ?? ""
                            print("TOOLBAR_THEME: " + t.components(separatedBy: "\n").prefix(3).joined(separator: " ⏎ "))
                            fflush(stdout)
                        }
                    }
                }
            }
        }

        if let theme = ProcessInfo.processInfo.environment["SD_SMOKE_THEME"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.applyTheme(theme: theme, transition: "fade")
                    let t = AppModel.shared.editorWindow?.currentText() ?? ""
                    let head = t.components(separatedBy: "\n").prefix(6).joined(separator: " ⏎ ")
                    print("THEME_APPLIED: \(head)")
                    fflush(stdout)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_NEWDECK"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.presentNewDeck()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                        MainActor.assumeIsolated {
                            let sheetAttached = AppModel.shared.editorWindow?.window?.attachedSheet != nil
                            print("NEWDECK_SHEET: attached=\(sheetAttached) windows=\(NSApplication.shared.windows.map(\.title))")
                            fflush(stdout)
                            exit(0)
                        }
                    }
                }
            }
        }

        if let needle = ProcessInfo.processInfo.environment["SD_SMOKE_CURSOR"] {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.smokePlaceCursor(matching: needle)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                AppModel.shared.editorWindow?.smokeProbe { report in
                    if let tv = AppModel.shared.editorWindow?.textView, let ts = tv.textStorage {
                        var fonts: [String] = []
                        for idx in [10, 40, 90] where idx < ts.length {
                            let f = ts.attribute(.font, at: idx, effectiveRange: nil) as? NSFont
                            fonts.append("\(f?.fontName ?? "nil")@\(Int(f?.pointSize ?? 0))")
                        }
                        print("EDITOR_LAYOUT: " + (AppModel.shared.editorWindow?.debugLayoutInfo() ?? "nil"))
                    print("EDITOR_FONTS: \(fonts) default=\(tv.font?.fontName ?? "nil")@\(Int(tv.font?.pointSize ?? 0))")
                        if let bg = tv.backgroundColor.usingColorSpace(.deviceRGB) {
                            print("EDITOR_BG: \(String(format: "%.2f", bg.redComponent)),\(String(format: "%.2f", bg.greenComponent)),\(String(format: "%.2f", bg.blueComponent))")
                        }
                        if ts.length > 40, let ps = ts.attribute(.paragraphStyle, at: 40, effectiveRange: nil) as? NSParagraphStyle {
                            print("EDITOR_LINEHEIGHT: \(String(format: "%.2f", ps.lineHeightMultiple))")
                        }
                        if ts.length > 40, let c = ts.attribute(.foregroundColor, at: 40, effectiveRange: nil) as? NSColor,
                           let rgb = c.usingColorSpace(.deviceRGB) {
                            print("EDITOR_TEXT_COLOR@40: \(String(format: "%.2f", rgb.redComponent)),\(String(format: "%.2f", rgb.greenComponent)),\(String(format: "%.2f", rgb.blueComponent))")
                        }
                    }
                    let menuTitles = NSApplication.shared.mainMenu?.items.map(\.title) ?? []
                    print("MENUS: " + menuTitles.joined(separator: "|"))
                    print("THEMES: " + DeckTemplates.themes().map(\.id).joined(separator: ","))
                    let items = AppModel.shared.editorWindow?.window?.toolbar?.items.map(\.itemIdentifier.rawValue) ?? []
                    print("TOOLBAR: \(items)")
                    print("SMOKE_RESULT: \(report)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        AppModel.shared.openPath(url.path)
        // If the window already exists, refresh it (openPath may run before
        // didFinishLaunching on cold start).
        if AppModel.shared.editorWindow != nil, AppModel.shared.document != nil {
            AppModel.shared.editorWindow?.reloadDocument()
        }
    }

    // MARK: - menus

    private func buildMenus() {
        let mainMenu = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        appItem.submenu = appMenu
        let aboutItem = appMenu.addItem(withTitle: L10n.t("关于幕演", "About Muyan"), action: #selector(aboutAction), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(.separator())
        let settingsItem = appMenu.addItem(withTitle: L10n.t("设置…", "Settings…"), action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        let updateItem = appMenu.addItem(withTitle: L10n.t("检查更新…", "Check for Updates…"), action: #selector(checkUpdates), keyEquivalent: "")
        updateItem.target = self
        let welcomeItem = appMenu.addItem(withTitle: L10n.t("欢迎页", "Welcome"), action: #selector(showWelcomeAction), keyEquivalent: "")
        welcomeItem.target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: L10n.t("退出幕演", "Quit Muyan"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        // File
        let fileItem = NSMenuItem()
        mainMenu.addItem(fileItem)
        let fileMenu = NSMenu(title: L10n.t("文件", "File"))
        fileItem.submenu = fileMenu
        let newItem = fileMenu.addItem(withTitle: L10n.t("新建幻灯片…", "New Presentation…"), action: #selector(newDeck), keyEquivalent: "n")
        newItem.target = self
        fileMenu.addItem(.separator())
        let openItem = fileMenu.addItem(withTitle: L10n.t("打开目录…", "Open Folder…"), action: #selector(openFolder), keyEquivalent: "o")
        openItem.target = self
        let recentItem = fileMenu.addItem(withTitle: L10n.t("打开最近", "Open Recent"), action: nil, keyEquivalent: "")
        let recent = NSMenu(title: L10n.t("打开最近", "Open Recent"))
        recent.delegate = self
        recentItem.submenu = recent
        recentMenu = recent
        let templatesItem = fileMenu.addItem(withTitle: L10n.t("用户模板目录…", "User Templates Folder…"), action: #selector(openTemplatesFolder), keyEquivalent: "")
        templatesItem.target = self
        fileMenu.addItem(.separator())
        let saveItem = fileMenu.addItem(withTitle: L10n.t("保存", "Save"), action: #selector(save), keyEquivalent: "s")
        saveItem.target = self
        let exportPDFItem = fileMenu.addItem(withTitle: L10n.t("导出 PDF…", "Export PDF…"), action: #selector(exportPDFAction), keyEquivalent: "")
        exportPDFItem.target = self
        let exportImagesItem = fileMenu.addItem(withTitle: L10n.t("导出图片序列…", "Export Image Sequence…"), action: #selector(exportImagesAction), keyEquivalent: "")
        exportImagesItem.target = self
        saveItem.target = self

        // View
        let viewItem = NSMenuItem()
        mainMenu.addItem(viewItem)
        let viewMenu = NSMenu(title: L10n.t("显示", "View"))
        viewItem.submenu = viewMenu
        let splitItem = viewMenu.addItem(withTitle: L10n.t("切换分栏 (编辑 | 预览)", "Toggle Split (Editor | Preview)"), action: #selector(toggleSplit), keyEquivalent: "\\")
        splitItem.target = self
        let focusItem = viewMenu.addItem(withTitle: L10n.t("焦点到预览（翻页键）", "Focus Preview (Arrow Keys)"), action: #selector(focusPreview), keyEquivalent: ".")
        let outlineItem = viewMenu.addItem(withTitle: L10n.t("页面大纲", "Outline"), action: #selector(toggleOutlineAction), keyEquivalent: "O")
        outlineItem.target = self
        let zenItem = viewMenu.addItem(withTitle: L10n.t("专注模式", "Focus Mode"), action: #selector(toggleFocusAction), keyEquivalent: "D")
        zenItem.target = self
        focusItem.target = self
        viewMenu.addItem(.separator())
        let startItem = viewMenu.addItem(withTitle: L10n.t("开始演讲（⌘⏎）", "Start Presenting (⌘⏎)"), action: #selector(startPresentationAction), keyEquivalent: "\r")
        startItem.keyEquivalentModifierMask = [.command]
        startItem.target = self
        let endItem = viewMenu.addItem(withTitle: L10n.t("结束演讲（Esc）", "End Talk (Esc)"), action: #selector(endPresentationAction), keyEquivalent: "")
        endItem.target = self
        let audienceItem = viewMenu.addItem(withTitle: L10n.t("观众窗（全屏放映）", "Audience Window (Fullscreen)"), action: #selector(openAudienceWindow), keyEquivalent: "f")
        audienceItem.target = self
        let moveAudienceItem = viewMenu.addItem(withTitle: L10n.t("将观众窗移到", "Move Audience Window to"), action: nil, keyEquivalent: "")
        let spaceMenu = NSMenu(title: L10n.t("将观众窗移到", "Move Audience Window to"))
        spaceMenu.delegate = self
        audienceSpaceMenu = spaceMenu
        moveAudienceItem.submenu = spaceMenu
        let audFillItem = viewMenu.addItem(withTitle: L10n.t("切换观众窗全屏", "Toggle Audience Fullscreen"), action: #selector(toggleAudienceFullscreen), keyEquivalent: "")
        audFillItem.target = self
        let editorItem = viewMenu.addItem(withTitle: L10n.t("编辑器窗口", "Editor Window"), action: #selector(showEditorAction), keyEquivalent: "0")
        editorItem.target = self
        let closePresenterItem = viewMenu.addItem(withTitle: L10n.t("关闭演讲者窗", "Close Presenter Window"), action: #selector(closePresenterAction), keyEquivalent: "")
        closePresenterItem.target = self
        let toggleAudienceItem = viewMenu.addItem(withTitle: L10n.t("打开 / 关闭观众窗", "Toggle Audience Window"), action: #selector(toggleAudienceAction), keyEquivalent: "")
        toggleAudienceItem.target = self
        let presenterItem = viewMenu.addItem(withTitle: L10n.t("演讲者窗", "Presenter Window"), action: #selector(openPresenterWindow), keyEquivalent: "p")
        presenterItem.target = self
        let independentItem = viewMenu.addItem(withTitle: L10n.t("使用独立演讲者窗", "Use Separate Presenter Window"), action: #selector(toggleIndependentPresenterAction), keyEquivalent: "")
        independentItem.target = self
        independentItem.state = SettingsStore.presentationIntegrated ? .off : .on
        let fillItem = viewMenu.addItem(withTitle: L10n.t("演讲者窗铺满本机屏", "Fill Screen with Presenter"), action: #selector(togglePresenterFillAction), keyEquivalent: "")
        fillItem.target = self
        fillItem.state = SettingsStore.presenterFill ? .on : .off
        presenterFillItem = fillItem
        presenterItem.target = self
        let slideEditItem = viewMenu.addItem(withTitle: L10n.t("编辑当前页（⇧⌘E）", "Edit Current Slide (⇧⌘E)"), action: #selector(editSlideAction), keyEquivalent: "E")
        slideEditItem.target = self
        let quickItem = viewMenu.addItem(withTitle: L10n.t("演讲中编辑内容（⌘E）", "Edit Content While Presenting (⌘E)"), action: #selector(quickEditAction), keyEquivalent: "e")
        quickItem.target = self
        let themeItem = viewMenu.addItem(withTitle: L10n.t("主题与动画…", "Theme & Transition…"), action: #selector(themeSheetAction), keyEquivalent: "T")
        themeItem.target = self
        viewMenu.addItem(.separator())
        let reloadItem = viewMenu.addItem(withTitle: L10n.t("重新渲染", "Re-render"), action: #selector(reload), keyEquivalent: "r")
        reloadItem.target = self

        // Edit
        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L10n.t("编辑", "Edit"))
        editItem.submenu = editMenu
        editMenu.addItem(withTitle: L10n.t("撤销", "Undo"), action: Selector("undo:"), keyEquivalent: "z")
        editMenu.addItem(withTitle: L10n.t("重做", "Redo"), action: Selector("redo:"), keyEquivalent: "Z")
        editMenu.addItem(.separator())
        editMenu.addItem(withTitle: L10n.t("剪切", "Cut"), action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: L10n.t("拷贝", "Copy"), action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: L10n.t("粘贴", "Paste"), action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: L10n.t("全选", "Select All"), action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")

        editMenu.addItem(.separator())
        let completeItem = editMenu.addItem(withTitle: L10n.t("补全 frontmatter（⌥Esc）", "Complete Frontmatter (⌥Esc)"), action: #selector(completeAction), keyEquivalent: "\u{1b}")
        completeItem.keyEquivalentModifierMask = [.option]
        completeItem.target = self
        let spellItem = editMenu.addItem(withTitle: L10n.t("拼写检查", "Spell Checking"), action: #selector(toggleSpellAction), keyEquivalent: "")
        spellItem.target = self
        let boldItem = editMenu.addItem(withTitle: L10n.t("加粗", "Bold"), action: #selector(boldAction), keyEquivalent: "b")
        boldItem.target = self
        let italicItem = editMenu.addItem(withTitle: L10n.t("斜体", "Italic"), action: #selector(italicAction), keyEquivalent: "i")
        italicItem.target = self
        let codeItem = editMenu.addItem(withTitle: L10n.t("行内代码", "Inline Code"), action: #selector(codeAction), keyEquivalent: "/")
        codeItem.target = self
        let linkItem = editMenu.addItem(withTitle: L10n.t("链接…", "Link…"), action: #selector(linkAction), keyEquivalent: "k")
        linkItem.target = self

        editMenu.addItem(.separator())
        let findItem = editMenu.addItem(withTitle: L10n.t("查找…", "Find…"),
                                        action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "f")
        findItem.target = nil
        findItem.tag = Int(NSFindPanelAction.showFindPanel.rawValue)
        let findNext = editMenu.addItem(withTitle: L10n.t("查找下一个", "Find Next"),
                                        action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "g")
        findNext.target = nil
        findNext.tag = Int(NSFindPanelAction.next.rawValue)
        let findPrev = editMenu.addItem(withTitle: L10n.t("查找上一个", "Find Previous"),
                                        action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "G")
        findPrev.target = nil
        findPrev.tag = Int(NSFindPanelAction.previous.rawValue)

        // Insert
        let insertItem = NSMenuItem()
        mainMenu.addItem(insertItem)
        let insertMenu = NSMenu(title: L10n.t("插入", "Insert"))
        insertItem.submenu = insertMenu
        for (title, sel, key) in [
            (L10n.t("分页 ---", "Slide Break ---"), #selector(insertSlideBreakAction), ""),
            (L10n.t("演讲者备注", "Speaker Note"), #selector(insertSpeakerNoteAction), ""),
            ("-", Selector(("noop")), ""),
            (L10n.t("图片…", "Image…"), #selector(insertImageAction), ""),
            (L10n.t("表格", "Table"), #selector(insertTableAction), ""),
            (L10n.t("公式块", "Math Block"), #selector(insertMathBlockAction), ""),
            (L10n.t("代码块…", "Code Block…"), #selector(insertCodeBlockAction), ""),
        ] {
            if title == "-" { insertMenu.addItem(.separator()); continue }
            let it = insertMenu.addItem(withTitle: title, action: sel, keyEquivalent: key)
            it.target = self
        }

        NSApplication.shared.mainMenu = mainMenu
    }

    // MARK: - actions

    @objc func newDeck() { AppModel.shared.presentNewDeck() }
    @objc func themeSheetAction() { AppModel.shared.presentThemeSheet() }
    /// Lightweight update check: no Sparkle yet (needs a Developer ID and a
    /// hosted appcast), so this points at the release page.
    @objc func checkUpdates() {
        guard let url = URL(string: "https://github.com/zlizpro/muyan/releases") else { return }
        NSWorkspace.shared.open(url)
    }

    @objc func showWelcomeAction() { AppModel.shared.showWelcome() }

    @objc func aboutAction() {
        let credits = NSMutableAttributedString(string: L10n.t(
            "纯本地 Markdown 演示工具。\n\n内置：Reveal.js 4.3.1 · KaTeX 0.16 · Mermaid 10.9 · cmark-gfm · Yams\n第三方许可见应用内 THIRD_PARTY_NOTICES.md",
            "Local-first Markdown presentations.\n\nBundled: Reveal.js 4.3.1 · KaTeX 0.16 · Mermaid 10.9 · cmark-gfm · Yams\nSee THIRD_PARTY_NOTICES.md for licenses"))
        credits.addAttributes([
            .font: NSFont.systemFont(ofSize: 11),
            .foregroundColor: NSColor.secondaryLabelColor,
            .paragraphStyle: { let p = NSMutableParagraphStyle(); p.alignment = .center; return p }(),
        ], range: NSRange(location: 0, length: credits.length))
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    @objc func toggleOutlineAction() { AppModel.shared.editorWindow?.toggleOutline() }
    @objc func toggleFocusAction() { AppModel.shared.editorWindow?.toggleFocusMode() }
    @objc func editSlideAction() { AppModel.shared.editCurrentSlide() }

    @objc func quickEditAction() {
        AppModel.shared.quickEdit()
    }

    // Editing forwards (menu → editor window)
    // MARK: - recent files menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === audienceSpaceMenu {
            fillAudienceSpaceMenu(menu)
            return
        }
        guard menu === recentMenu else { return }
        menu.removeAllItems()
        let paths = RecentFiles.paths().filter { FileManager.default.fileExists(atPath: $0) }
        if paths.isEmpty {
            let empty = menu.addItem(withTitle: L10n.t("（暂无记录）", "(No recent items)"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            return
        }
        for path in paths {
            let item = menu.addItem(withTitle: (path as NSString).abbreviatingWithTildeInPath,
                                    action: #selector(openRecent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = path
        }
        menu.addItem(.separator())
        let clear = menu.addItem(withTitle: L10n.t("清除菜单", "Clear Menu"), action: #selector(clearRecent), keyEquivalent: "")
        clear.target = self
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        AppModel.shared.openPath(path)
    }

    @objc private func clearRecent() { RecentFiles.clear() }

    @objc func openTemplatesFolder() {
        let dir = DeckTemplates.userTemplatesDir()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dir)
    }

    @objc func exportPDFAction() { AppModel.shared.editorWindow?.presentExport(asPDF: true) }
    @objc func exportImagesAction() { AppModel.shared.editorWindow?.presentExport(asPDF: false) }
    @objc func completeAction() { AppModel.shared.editorWindow?.startCompletion() }
    @objc func toggleSpellAction() {
        SettingsStore.spellCheck.toggle()
        AppModel.shared.editorWindow?.applyEditorSettings()
        // Belt and braces: if a previous run left the pointer hidden, make
        // sure every display shows it again on launch.
        for screen in NSScreen.screens {
            if let id = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value {
                CGDisplayShowCursor(id)
            }
        }
    }
    @objc func boldAction() { AppModel.shared.editorWindow?.boldSelection() }
    @objc func italicAction() { AppModel.shared.editorWindow?.italicSelection() }
    @objc func codeAction() { AppModel.shared.editorWindow?.codeSelection() }
    @objc func linkAction() { AppModel.shared.editorWindow?.linkSelection() }
    @objc func insertSlideBreakAction() { AppModel.shared.editorWindow?.insertSlideBreak() }
    @objc func insertSpeakerNoteAction() { AppModel.shared.editorWindow?.insertSpeakerNote() }
    @objc func insertImageAction() { AppModel.shared.editorWindow?.insertImage() }
    @objc func insertTableAction() { AppModel.shared.editorWindow?.insertTable() }
    @objc func insertMathBlockAction() { AppModel.shared.editorWindow?.insertMathBlock() }
    @objc func insertCodeBlockAction() { AppModel.shared.editorWindow?.insertCodeBlock() }
    @objc func openSettings() { AppModel.shared.showSettings() }
    @objc func openFolder() { AppModel.shared.openFolder() }
    @objc func save() { AppModel.shared.save() }
    @objc func reload() { AppModel.shared.reloadAll() }
    @objc func toggleSplit() { AppModel.shared.editorWindow?.toggleSplit() }
    @objc func focusPreview() { AppModel.shared.editorWindow?.focusPreview() }
    @objc func toggleIndependentPresenterAction(_ sender: NSMenuItem) {
        SettingsStore.presentationIntegrated.toggle()
        sender.state = SettingsStore.presentationIntegrated ? .off : .on
    }

    @objc func togglePresenterFillAction(_ sender: NSMenuItem) {
        SettingsStore.presenterFill.toggle()
        sender.state = SettingsStore.presenterFill ? .on : .off
        AppModel.shared.applyPresenterFillNow()
    }

    @objc func startPresentationAction() { AppModel.shared.startPresentation() }
    @objc func endPresentationAction() { AppModel.shared.endPresentation() }
    @objc func openAudienceWindow() { AppModel.shared.ensureAudienceWindow().showWindow(nil) }

    @objc func moveAudienceToCurrentSpace() { AppModel.shared.moveAudienceToCurrentSpace() }

    @objc func toggleAudienceFullscreen() { AppModel.shared.toggleAudienceFill() }

    @objc func moveAudienceToSpace(_ item: NSMenuItem) {
        guard let n = item.representedObject as? NSNumber else { return }
        AppModel.shared.moveAudience(toSpaceID: n.uint64Value)
    }

    @objc func moveAudienceToDisplay(_ item: NSMenuItem) {
        guard let n = item.representedObject as? NSNumber else { return }
        AppModel.shared.moveAudience(toDisplayID: n.uint32Value)
    }

    private func fillAudienceSpaceMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        let displays = DesktopSpaces.displays(audienceScreen: AppModel.shared.audienceWindow?.window?.screen,
                                              editorScreen: AppModel.shared.editorWindow?.window?.screen)
        if !displays.isEmpty {
            let header = NSMenuItem(title: L10n.t("显示器", "Displays"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for d in displays {
                var title = d.label
                if d.isCurrent { title += L10n.t("（观众窗在此）", " (audience)") }
                else if d.isEditorScreen { title += L10n.t("（主窗口）", " (presenter)") }
                let item = menu.addItem(withTitle: title, action: #selector(moveAudienceToDisplay(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: d.id)
            }
            menu.addItem(.separator())
        }
        let spaces = DesktopSpaces.list()
        if !spaces.isEmpty {
            let header = NSMenuItem(title: L10n.t("当前显示的桌面", "Desktops on This Display"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
        }
        if spaces.isEmpty {
            let empty = menu.addItem(withTitle: L10n.t("（没有可用桌面）", "(No desktops)"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            return
        }
        for space in spaces {
            let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
            let item = menu.addItem(withTitle: space.label + suffix, action: #selector(moveAudienceToSpace(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = NSNumber(value: space.id)
        }
    }
    @objc func showEditorAction() { AppModel.shared.showEditorWindow() }
    @objc func closePresenterAction() { AppModel.shared.presenterWindow?.close() }
    @objc func toggleAudienceAction() { AppModel.shared.toggleAudienceWindow() }
    @objc func openPresenterWindow() {
        if AppModel.shared.isPresenting { AppModel.shared.presentAgain() }
        else { AppModel.shared.ensurePresenterWindow().showWindow(nil) }
    }
}

extension AppModel {
    func ensureAudienceWindow() -> AudienceWindowController {
        if audienceWindow == nil {
            let win = AudienceWindowController()
            audienceWindow = win
            if let doc = document { win.reload(document: doc) }
        }
        return audienceWindow!
    }

    func ensurePresenterWindow() -> PresenterWindowController {
        if presenterWindow == nil {
            let win = PresenterWindowController()
            presenterWindow = win
            if let doc = document { win.reload(document: doc) }
        }
        return presenterWindow!
    }
}


final class TickBox: @unchecked Sendable {
    var tick = 0
}
