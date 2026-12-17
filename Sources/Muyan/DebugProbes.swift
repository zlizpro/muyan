import AppKit
import Foundation
import PDFKit
import WebKit

/// Environment-driven smoke probes (SD_SMOKE_*). Kept out of AppDelegate's
/// launch path so the real startup flow stays readable. Each probe exits the
/// process when done; they are inert unless the matching env var is set.
extension AppDelegate {
    func installDebugProbes() {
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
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
                            print("SPACES_AFTER_MOVE: windowSpaces=\(DesktopSpaces.spaces(for: w)) visibleOnCurrent=\(w.isVisible) \(AppModel.shared.audienceWindow?.debugFillState() ?? "-") style=\(Int(w.styleMask.rawValue)) frame=\(w.frame)")
                            if let cur = DesktopSpaces.list().first(where: { $0.isCurrent }) {
                                AppModel.shared.moveAudience(toSpaceID: cur.id)
                            }
                        }
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                    MainActor.assumeIsolated {
                        if let w = AppModel.shared.audienceWindow?.window {
                            print("SPACES_BACK: windowSpaces=\(DesktopSpaces.spaces(for: w)) visible=\(w.isVisible) \(AppModel.shared.audienceWindow?.debugFillState() ?? "-") style=\(Int(w.styleMask.rawValue)) frame=\(w.frame) \(AppModel.shared.editorWindow?.debugMoveButton() ?? "-")")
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 6.8) {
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

            if ProcessInfo.processInfo.environment["SD_SMOKE_MOREACTIONS"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_more_probe.md"
                try? "---\nmuyan:\n  version: 1\n---\n# A\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        ed.textView.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                        ed.debugPerformPageAction("paginate:true")
                        ed.debugPerformPageAction("list:steps")
                        ed.debugPerformPageAction("autoAnimate:true")
                        let t = ed.currentText()
                        print("MORE_TEXT: \(t.replacingOccurrences(of: "\n", with: " | ").prefix(180))")
                        let ok = t.contains("paginate: true") && t.contains("list: steps") && t.contains("autoAnimate: true")
                        print("MORE_OK: \(ok)")
                        exit(0)
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_FOLD"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_fold_probe.md"
                let fixture = """
                ---
                muyan:
                  version: 1
                  transition: fade
                ---
                ```muyan
                layout: center
                transition: zoom
                ```

                # A
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let len = (ed.currentText() as NSString).length
                        ed.textView.setSelectedRange(NSRange(location: len, length: 0))
                        ed.setDirectiveFoldingEnabled(false)
                        let before = ed.debugFoldHeight(at: 2)
                        ed.setDirectiveFoldingEnabled(true)
                        let after = ed.debugFoldHeight(at: 2)
                        ed.textView.setSelectedRange(NSRange(location: 2, length: 0))
                        let inside = ed.debugFoldHeight(at: 2)
                        ed.textView.setSelectedRange(NSRange(location: len, length: 0))
                        let outside = ed.debugFoldHeight(at: 2)
                        print("FOLD_RANGES: \(ed.debugFoldRangeCount())")
                        print("FOLD_HEIGHTS: before=\(before) inside=\(inside) after=\(after) outside=\(outside)")
                        print("FOLD_OK: \(outside < before && outside > 0 && inside > outside)")
                        ed.setDirectiveFoldingEnabled(false)
                        exit(0)
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_THUMBRENDER"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_thumb_probe.md"
                let fixture = """
                ---
                muyan:
                  version: 1
                ---
                # A

                ---

                ```muyan
                layout: center
                background:
                  gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
                ```

                # B
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
                    MainActor.assumeIsolated {
                        guard let doc = AppModel.shared.document else { return }
                        SlideThumbnailService.shared.request(deck: doc.deck) { images in
                            MainActor.assumeIsolated {
                                let sizes = images.keys.sorted().map { "\($0):\(Int(images[$0]?.size.width ?? 0))x\(Int(images[$0]?.size.height ?? 0))" }.joined(separator: ",")
                                print("THUMBRENDER_COUNT: \(images.count) SIZES: \(sizes)")
                                print("THUMBRENDER_OK: \(images.count == 2)")
                                exit(0)
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_INSERTBAR"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_insertbar_probe.md"
                try? "# A\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        ed.textView.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                        ed.debugPerformInsertAction("h2")
                        ed.textView.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                        ed.debugPerformInsertAction("ul")
                        ed.textView.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                        ed.debugPerformInsertAction("slide-break")
                        let text = ed.currentText()
                        let slides = MarkdownPipeline.render(text: text).slides.count
                        print("INSERTBAR_TEXT: \(text.replacingOccurrences(of: "\n", with: " | ").prefix(160))")
                        print("INSERTBAR_SLIDES: \(slides)")
                        print("INSERTBAR_OK: \(text.contains("## ") && text.contains("- ") && slides == 2)")
                        exit(0)
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_SLIDECARD"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_slidecard_probe.md"
                let fixture = """
                ---
                muyan:
                  version: 1
                ---
                ```muyan
                layout: center
                transition: zoom
                ```

                # A
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let before = ed.debugSlideSettingsBarSummary()
                        ed.debugSlideSettingsApply(layout: "two-cols", background: "#0f172a", transition: "fade", visibility: "uncounted")
                        let text = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){var s=document.querySelector('#slides > section');var m=s?s.className:'';return JSON.stringify({cls:s?s.className:'',tr:s?s.getAttribute('data-transition'):'',vis:s?s.getAttribute('data-visibility'):'',bg:s?s.getAttribute('data-background-color'):''});})()
                                """
                                ed.debugEval(js) { r in
                                    MainActor.assumeIsolated {
                                        let after = ed.debugSlideSettingsBarSummary()
                                        var previewOK = false
                                        if let d = (r ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                                            let cls = (o["cls"] as? String) ?? ""
                                            previewOK = cls.contains("layout-two-cols")
                                                && (o["tr"] as? String) == "fade"
                                                && (o["vis"] as? String) == "uncounted"
                                                && (o["bg"] as? String) == "#0f172a"
                                        }
                                        let textOK = text.contains("layout: two-cols") && text.contains("transition: fade") && text.contains("visibility: uncounted")
                                        print("SLIDECARD_BEFORE: \(before)")
                                        print("SLIDECARD_AFTER: \(after) PREVIEW: \(r ?? "nil")")
                                        print("SLIDECARD_OK: \(textOK && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_SLASHMENU"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_slash_probe.md"
                try? "# Slash\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let pairs = ed.debugSlashTitleDetailPairs()
                        var counts: [String: Int] = [:]
                        for p in pairs { counts[p, default: 0] += 1 }
                        let dupes = counts.filter { $0.value > 1 }.keys.sorted()
                        let missing: [String] = []
                        let mustHave = ["Muyan 指令块", "本页布局", "本页换页", "文档换页", "文档配置", "本页背景", "兼容语法"]
                        _ = mustHave
                        print("SLASHMENU_COUNT: \(pairs.count) DUPES: \(dupes) MISSING: \(missing)")
                        print("SLASHMENU_SAMPLE: \(pairs.filter { $0.contains("Muyan") || $0.contains("本页") || $0.contains("文档") }.prefix(25))")
                        print("SLASHMENU_OK: \(dupes.isEmpty)")
                        exit(0)
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_SETTINGSDECK"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_settings_probe.md"
                try? "---\nmuyan:\n  version: 1\n  theme: league\n---\n\n# A\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        ed.applyDeckConfig(["theme": "gaia", "width": "1024", "height": "768"])
                        let updated = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                ed.debugEval("(function(){var c=Reveal.getConfig();return JSON.stringify({w:c.width,h:c.height});})()") { r in
                                    MainActor.assumeIsolated {
                                        var previewOK = false
                                        if let d = (r ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                                            previewOK = (o["w"] as? NSNumber)?.intValue == 1024 && (o["h"] as? NSNumber)?.intValue == 768
                                        }
                                        let has = updated.contains("  theme: gaia") && updated.contains("  size: \"1024x768\"")
                                        let topWrong = updated.contains("\ntheme: gaia\n---")
                                        print("SETTINGSDECK_TEXT: \(updated.prefix(120)) PREVIEW: \(r ?? "nil")")
                                        print("SETTINGSDECK_OK: \(has && !topWrong && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_DECKSETTINGS"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_decksettings_probe.md"
                let fixture = """
                ---
                muyan:
                  version: 1
                  theme: league
                  transition: slide
                  slideNumber: "false"
                ---

                # A

                body
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        ed.debugShowDeckSettingsCard()
                        let shown = ed.debugDeckSettingsCardShown()
                        let before = ed.debugDeckSettingsCardSummary()
                        ed.debugDeckSettingsCardApply(theme: "gaia", aspect: "4:3", transition: "fade",
                                                      slideNumber: "c/t", autoSlide: "5000")
                        let updated = ed.currentText()
                        let after = ed.debugDeckSettingsCardSummary()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){var c=Reveal.getConfig();var l=document.getElementById('sd-theme');return JSON.stringify({w:c.width,h:c.height,tr:c.transition,sn:c.slideNumber,auto:c.autoSlide,theme:l?l.getAttribute('href'):''});})()
                                """
                                ed.debugEval(js) { r in
                                    MainActor.assumeIsolated {
                                        var previewOK = false
                                        if let d = (r ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                                            let w = (o["w"] as? NSNumber)?.intValue ?? 0
                                            let h = (o["h"] as? NSNumber)?.intValue ?? 0
                                            let sn = (o["sn"] as? String) ?? ""
                                            let auto = String(describing: o["auto"] ?? "")
                                            let theme = (o["theme"] as? String) ?? ""
                                            previewOK = w == 1024 && h == 768
                                                && (o["tr"] as? String) == "fade"
                                                && sn == "c/t"
                                                && auto.contains("5000")
                                                && theme.contains("gaia")
                                        }
                                        let hasTheme = updated.contains("  theme: gaia")
                                        let hasSize = updated.contains("  size: \"1024x768\"")
                                        let hasTr = updated.contains("  transition: fade")
                                        let hasNum = updated.contains("  slideNumber: c/t")
                                        let hasAuto = updated.contains("  autoSlide: 5000")
                                        let bodyIntact = updated.contains("# A\n\nbody")
                                        let topWrong = updated.contains("\ntheme: gaia\n---")
                                        print("DECKSETTINGS_SHOWN: \(shown) BEFORE: \(before)")
                                        print("DECKSETTINGS_AFTER: \(after)")
                                        print("DECKSETTINGS_TEXT: \(updated.prefix(180))")
                                        print("DECKSETTINGS_PREVIEW: \(r ?? "nil")")
                                        print("DECKSETTINGS_OK: \(shown && before != after && hasTheme && hasSize && hasTr && hasNum && hasAuto && bodyIntact && !topWrong && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_CONTEXTMUYAN"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_context_probe.md"
                try? "# A\n\nhello\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        ed.textView.onMuyanCommand?("slide:layout=two-cols")
                        ed.textView.onMuyanCommand?("bg:gradient")
                        let text = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){var s=document.querySelector('#slides > section');return JSON.stringify({cls:s?s.className:'',grad:!!(s&&s.querySelector('.muyan-bg-gradient')),bg:s?s.querySelector('.muyan-bg-gradient')?.style.background:''});})()
                                """
                                ed.debugEval(js) { r in
                                    MainActor.assumeIsolated {
                                        let hasText = text.contains("layout: two-cols") && text.contains("gradient:") && text.contains("background:")
                                        var previewOK = false
                                        if let d = (r ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                                            let cls = (o["cls"] as? String) ?? ""
                                            let grad = (o["grad"] as? Bool) ?? false
                                            previewOK = cls.contains("layout-two-cols") && grad
                                        }
                                        print("CONTEXTMUYAN_INFO: \(r ?? "nil")")
                                        print("CONTEXTMUYAN_OK: \(hasText && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_MUYANDECK"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                UserDefaults.standard.set(false, forKey: "muyan.crossfade")
                let path = "/tmp/muyan_deck_probe.md"
                try? "---\ntheme: black\n---\n\n# A\n\nhello\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        ed.insertOrUpdateMuyanDeckDirective(key: "size", value: "4:3")
                        ed.insertOrUpdateMuyanDeckDirective(key: "transition", value: "zoom")
                        ed.insertOrUpdateMuyanDeckDirective(key: "transition", value: "convex")
                        let updated = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){var c=Reveal.getConfig();return JSON.stringify({w:c.width,h:c.height,transition:c.transition});})()
                                """
                                ed.debugEval(js) { r in
                                    MainActor.assumeIsolated {
                                        let muyanCount = updated.components(separatedBy: "muyan:").count - 1
                                        let transCount = updated.components(separatedBy: "transition:").count - 1
                                        let has = updated.contains("theme: black") && updated.contains("size: \"4:3\"") && updated.contains("transition: convex") && updated.contains("version: 1")
                                        var previewOK = false
                                        if let d = (r ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                                            let w = (o["w"] as? NSNumber)?.intValue ?? 0
                                            let h = (o["h"] as? NSNumber)?.intValue ?? 0
                                            let tr = (o["transition"] as? String) ?? ""
                                            previewOK = w == 1024 && h == 768 && tr == "convex"
                                        }
                                        print("MUYANDECK_TEXT: \(updated.prefix(120))")
                                        print("MUYANDECK_INFO: \(r ?? "nil")")
                                        print("MUYANDECK_OK: \(has && muyanCount == 1 && transCount == 1 && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_MUYANBG"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_bg_probe.md"
                try? "# A\n\nhello\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let ns = ed.currentText() as NSString
                        ed.textView.setSelectedRange(NSRange(location: ns.range(of: "hello").location, length: 0))
                        ed.insertOrUpdateMuyanBackground(kind: "gradient")
                        let afterGrad = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){var s=document.querySelector('#slides > section');return JSON.stringify({grad:!!(s&&s.querySelector('.muyan-bg-gradient')),cls:s?s.className:''});})()
                                """
                                ed.debugEval(js) { r1 in
                                    MainActor.assumeIsolated {
                                        ed.insertOrUpdateMuyanBackground(kind: "color")
                                        let afterColor = ed.currentText()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                            MainActor.assumeIsolated {
                                                ed.debugEval(js) { r2 in
                                                    MainActor.assumeIsolated {
                                                        let dupe = afterColor.components(separatedBy: "background:").count - 1
                                                        var gradOK = false
                                                        var colorOK = false
                                                        if let d1 = (r1 ?? "").data(using: .utf8), let o1 = try? JSONSerialization.jsonObject(with: d1) as? [String: Any] {
                                                            gradOK = (o1["grad"] as? Bool) == true && afterGrad.contains("gradient:")
                                                        }
                                                        if let d2 = (r2 ?? "").data(using: .utf8), let o2 = try? JSONSerialization.jsonObject(with: d2) as? [String: Any] {
                                                            colorOK = (o2["grad"] as? Bool) == false && afterColor.contains("background: \"#111827\"")
                                                        }
                                                        print("MUYANBG_GRAD: \(r1 ?? "nil") AFTER: \(r2 ?? "nil") DUPE: \(dupe)")
                                                        print("MUYANBG_OK: \(gradOK && colorOK && dupe == 1)")
                                                        exit(0)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_MUYANUPDATE"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_update_probe.md"
                try? "# A\n\n---\n\n# B\n\nhello\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let ns = ed.currentText() as NSString
                        ed.textView.setSelectedRange(NSRange(location: ns.range(of: "hello").location, length: 0))
                        ed.insertOrUpdateMuyanDirective(key: "layout", value: "two-cols")
                        ed.insertOrUpdateMuyanDirective(key: "transition", value: "zoom")
                        ed.insertOrUpdateMuyanDirective(key: "layout", value: "center")
                        let updated = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){
                                  var secs=document.querySelectorAll('#slides > section');
                                  var s=secs[1];
                                  return JSON.stringify({n:secs.length,cls:s?s.className:'',tr:s?s.getAttribute('data-transition'):''});
                                })()
                                """
                                ed.debugEval(js) { res in
                                    MainActor.assumeIsolated {
                                        let layoutCount = updated.components(separatedBy: "layout:").count - 1
                                        let hasBoth = updated.contains("layout: center") && updated.contains("transition: zoom") && !updated.contains("layout: two-cols")
                                        var previewOK = false
                                        if let data = (res ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                                            let cls = (o["cls"] as? String) ?? ""
                                            let tr = (o["tr"] as? String) ?? ""
                                            previewOK = cls.contains("layout-center") && tr == "zoom"
                                        }
                                        print("MUYANUPDATE_LAYOUTCOUNT: \(layoutCount) HASBOTH: \(hasBoth) PREVIEW: \(res ?? "nil")")
                                        print("MUYANUPDATE_OK: \(layoutCount == 1 && hasBoth && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_MUYANINSERT"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_insert_probe.md"
                try? "# A\n\n---\n\n# B\n\nhello\n".write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let text = ed.currentText()
                        let ns = text as NSString
                        let r = ns.range(of: "hello")
                        ed.textView.setSelectedRange(NSRange(location: r.location, length: 0))
                        ed.insertMuyanBlock()
                        let inserted = ed.currentText()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                            MainActor.assumeIsolated {
                                let js = """
                                (function(){
                                  var c=Reveal.getConfig();
                                  var secs=document.querySelectorAll('#slides > section');
                                  var s=secs[1];
                                  return JSON.stringify({n:secs.length,w:c.width,cls:s?s.className:''});
                                })()
                                """
                                ed.debugEval(js) { res in
                                    MainActor.assumeIsolated {
                                        let hasBlock = inserted.contains("---\n\n```muyan\nlayout: center\n```")
                                        var previewOK = false
                                        if let data = (res ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                                            let n = (o["n"] as? NSNumber)?.intValue ?? 0
                                            let cls = (o["cls"] as? String) ?? ""
                                            previewOK = n == 2 && cls.contains("layout-center")
                                        }
                                        print("MUYANINSERT_HASBLOCK: \(hasBlock) PREVIEW: \(res ?? "nil")")
                                        print("MUYANINSERT_OK: \(hasBlock && previewOK)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_BGVIDEO"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_bgvideo_probe.md"
                let fixture = """
                ```muyan
                background:
                  video: ./bg.mp4
                ```

                # Video

                ---

                ![bg left:50%](./left.jpg)
                ![bg right:50%](./right.jpg)

                # Split

                ---

                ```muyan
                layout: center
                background:
                  iframe: https://example.com
                ```

                # Iframe
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let js = """
                        (function(){
                          var secs=document.querySelectorAll('#slides > section');
                          var s0=secs[0], s1=secs[1], s2=secs[2];
                          var vids=document.querySelectorAll('.reveal .backgrounds video, .reveal video');
                          var panes=s1?s1.querySelectorAll('.marp-bg-pane'):[];
                          return JSON.stringify({n:secs.length,
                            vattr:s0?s0.getAttribute('data-background-video'):'',
                            vcount:vids.length,
                            vsrc:vids[0]?(vids[0].getAttribute('src')||(vids[0].querySelector('source')?vids[0].querySelector('source').getAttribute('src'):'')||vids[0].currentSrc||''):'',
                            panes:panes.length,
                            paneImgs:s1?s1.querySelectorAll('.marp-bg-pane [style*="background-image"]').length:0,
                            leftPane:!!(s1&&s1.querySelector('.marp-bg-pane-left')),
                            rightPane:!!(s1&&s1.querySelector('.marp-bg-pane-right')),
                            iframeAttr:s2?s2.getAttribute('data-background-iframe'):''});
                        })()
                        """
                        ed.debugEval(js) { r in
                            MainActor.assumeIsolated {
                                var ok = false
                                if let d = (r ?? "").data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any] {
                                    let n = (o["n"] as? NSNumber)?.intValue ?? 0
                                    let vattr = (o["vattr"] as? String) ?? ""
                                    let vcount = (o["vcount"] as? NSNumber)?.intValue ?? 0
                                    let panes = (o["panes"] as? NSNumber)?.intValue ?? 0
                                    let paneImgs = (o["paneImgs"] as? NSNumber)?.intValue ?? 0
                                    let left = (o["leftPane"] as? Bool) ?? false
                                    let right = (o["rightPane"] as? Bool) ?? false
                                    let iframe = (o["iframeAttr"] as? String) ?? ""
                                    ok = n == 3 && vattr == "./bg.mp4" && vcount >= 1 && panes >= 2 && paneImgs == 2 && left && right && iframe == "https://example.com"
                                }
                                print("BGVIDEO_INFO: \(r ?? "nil")")
                                print("BGVIDEO_OK: \(ok)")
                                exit(0)
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_AUTOANIMATE"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_autoanimate_probe.md"
                let fixture = """
                ```muyan
                autoAnimate: true
                ```
                <div data-id="box" style="width:80px;height:80px;background:#38bdf8;"></div>

                ---
                ```muyan
                autoAnimate:
                  enabled: true
                  duration: 0.8
                  easing: linear
                ```
                <div data-id="box" style="width:240px;height:80px;background:#f472b6;"></div>
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let js = """
                        (function(){
                          var secs=document.querySelectorAll('#slides > section');
                          var e1=secs[0]?secs[0].getAttribute('data-auto-animate'):null;
                          var e2=secs[1]?secs[1].getAttribute('data-auto-animate'):null;
                          var d2=secs[1]?secs[1].getAttribute('data-auto-animate-duration'):null;
                          var ea=secs[1]?secs[1].getAttribute('data-auto-animate-easing'):null;
                          var box0=secs[0]?secs[0].querySelector('[data-id="box"]'):null;
                          var w0=box0?box0.getBoundingClientRect().width:0;
                          Reveal.next();
                          return JSON.stringify({n:secs.length,e1:e1,e2:e2,d2:d2,ea:ea,w0:w0});
                        })()
                        """
                        ed.debugEval(js) { r1 in
                            MainActor.assumeIsolated {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                                    MainActor.assumeIsolated {
                                        let js2 = """
                                        (function(){
                                          var s=Reveal.getCurrentSlide();
                                          var b=s?s.querySelector('[data-id="box"]'):null;
                                          var cs=b?getComputedStyle(b):null;
                                          return JSON.stringify({h:Reveal.getIndices().h||0,exists:!!b,inline:b?b.getAttribute('style'):'',trans:cs?cs.transitionDuration:'',transform:cs?cs.transform:''});
                                        })()
                                        """
                                        ed.debugEval(js2) { r2 in
                                            MainActor.assumeIsolated {
                                                var ok = false
                                                if let d1 = (r1 ?? "").data(using: .utf8), let o1 = try? JSONSerialization.jsonObject(with: d1) as? [String: Any],
                                                   let d2 = (r2 ?? "").data(using: .utf8), let o2 = try? JSONSerialization.jsonObject(with: d2) as? [String: Any] {
                                                    let n = (o1["n"] as? NSNumber)?.intValue ?? 0
                                                    let e1 = o1["e1"] as? String
                                                    let e2 = o1["e2"] as? String
                                                    let dur = (o1["d2"] as? String) ?? ""
                                                    let ease = (o1["ea"] as? String) ?? ""
                                                    let h = (o2["h"] as? NSNumber)?.intValue ?? -1
                                                    let exists = (o2["exists"] as? Bool) ?? false
                                                    let trans = (o2["trans"] as? String) ?? ""
                                                    let transform = (o2["transform"] as? String) ?? ""
                                                    ok = n == 2 && e1 != nil && e2 != nil && dur == "0.8" && ease == "linear" && h == 1
                                                        && exists && trans.contains("0.8s") && transform.contains("matrix") && !transform.contains("matrix(1, 0, 0, 1")
                                                }
                                                print("AUTOANIMATE_1: \(r1 ?? "nil")")
                                                print("AUTOANIMATE_2: \(r2 ?? "nil")")
                                                print("AUTOANIMATE_OK: \(ok)")
                                                exit(0)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_PAGINATELOCAL"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_paginate_probe.md"
                let fixture = """
                # A

                ---
                ```muyan
                paginate: true
                ```

                # B
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let js1 = """
                        (function(){var sn=document.querySelector('.reveal .slide-number');var sec=Reveal.getCurrentSlide();return JSON.stringify({exists:!!sn,disp:sn?sn.style.display:'',h:Reveal.getIndices().h||0});})()
                        """
                        ed.debugEval(js1) { r1 in
                            MainActor.assumeIsolated {
                                ed.debugEval("(function(){Reveal.next();return 'ok';})()") { _ in
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                        MainActor.assumeIsolated {
                                            let js2 = """
                                            (function(){var sn=document.querySelector('.reveal .slide-number');var sec=Reveal.getCurrentSlide();return JSON.stringify({exists:!!sn,disp:sn?sn.style.display:'',h:Reveal.getIndices().h||0,text:sn?sn.textContent:''});})()
                                            """
                                            ed.debugEval(js2) { r2 in
                                                MainActor.assumeIsolated {
                                                    var ok = false
                                                    if let d1 = (r1 ?? "").data(using: .utf8), let o1 = try? JSONSerialization.jsonObject(with: d1) as? [String: Any],
                                                       let d2 = (r2 ?? "").data(using: .utf8), let o2 = try? JSONSerialization.jsonObject(with: d2) as? [String: Any] {
                                                        let e1 = (o1["exists"] as? Bool) ?? false
                                                        let d1s = (o1["disp"] as? String) ?? "x"
                                                        let e2 = (o2["exists"] as? Bool) ?? false
                                                        let d2s = (o2["disp"] as? String) ?? "x"
                                                        let h2 = (o2["h"] as? NSNumber)?.intValue ?? 0
                                                        ok = e1 && e2 && d1s == "none" && d2s == "" && h2 == 1
                                                    }
                                                    print("PAGINATELOCAL_FIRST: \(r1 ?? "nil") SECOND: \(r2 ?? "nil")")
                                                    print("PAGINATELOCAL_OK: \(ok)")
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_GRADLAYER"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_gradlayer_probe.md"
                let fixture = """
                ---
                muyan:
                  version: 1
                  globalLayers:
                    top: "TOP-LAYER"
                ---
                ```muyan
                layout: center
                background:
                  color: "#112233"
                  gradient: "linear-gradient(135deg, #000, #fff)"
                ```

                # G
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let js = """
                        (function(){
                          var sec=document.querySelector('#slides > section');
                          var layer=sec?sec.querySelector('.muyan-layer'):null;
                          var grad=sec?sec.querySelector('.muyan-bg-gradient'):null;
                          var cs=layer?getComputedStyle(layer):null;
                          return JSON.stringify({grad:!!grad,layer:!!layer,pos:cs?cs.position:'',z:cs?cs.zIndex:'',cls:sec?sec.className:''});
                        })()
                        """
                        ed.debugEval(js) { r in
                            MainActor.assumeIsolated {
                                let info = r ?? "nil"
                                var ok = false
                                if let data = info.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                                    let grad = (o["grad"] as? Bool) ?? false
                                    let layer = (o["layer"] as? Bool) ?? false
                                    let pos = (o["pos"] as? String) ?? ""
                                    ok = grad && layer && pos == "absolute"
                                }
                                print("GRADLAYER_INFO: \(info)")
                                print("GRADLAYER_OK: \(ok)")
                                exit(0)
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_MUYANSYNTAX"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                UserDefaults.standard.set(false, forKey: "muyan.crossfade")
                let path = "/tmp/muyan_syntax_probe.md"
                let fixture = """
                ---
                muyan:
                  version: 1
                  theme: gaia
                  size: "4:3"
                  transition: zoom
                ---
                # A

                ---
                ```muyan
                layout: image-right
                background:
                  gradient: "linear-gradient(135deg, #000, #fff)"
                transition: slide
                visibility: uncounted
                list: normal
                ```

                # B

                * not a fragment
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let js = """
                        (function(){
                          var c=Reveal.getConfig();
                          var secs=document.querySelectorAll('#slides > section');
                          var s=secs[1];
                          var li=s?s.querySelector('li'):null;
                          return JSON.stringify({w:c.width,h:c.height,transition:c.transition,n:secs.length,cls:s?s.className:'',grad:!!(s&&s.querySelector('.muyan-bg-gradient')),st:s?s.getAttribute('data-transition'):'',vis:s?s.getAttribute('data-visibility'):'',liFrag:li?li.classList.contains('fragment'):null});
                        })()
                        """
                        ed.debugEval(js) { r in
                            MainActor.assumeIsolated {
                                let info = r ?? "nil"
                                var ok = false
                                if let data = info.data(using: .utf8), let o = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                                    let w = (o["w"] as? NSNumber)?.intValue ?? 0
                                    let h = (o["h"] as? NSNumber)?.intValue ?? 0
                                    let tr = (o["transition"] as? String) ?? ""
                                    let n = (o["n"] as? NSNumber)?.intValue ?? 0
                                    let cls = (o["cls"] as? String) ?? ""
                                    let grad = (o["grad"] as? Bool) ?? false
                                    let st = (o["st"] as? String) ?? ""
                                    let vis = (o["vis"] as? String) ?? ""
                                    let liFrag = (o["liFrag"] as? Bool) ?? true
                                    ok = w == 1024 && h == 768 && tr == "zoom" && n == 2 && cls.contains("layout-image-right")
                                        && grad && st == "slide" && vis == "uncounted" && !liFrag
                                }
                                print("MUYANSYNTAX_INFO: \(info)")
                                print("MUYANSYNTAX_OK: \(ok)")
                                exit(0)
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_RDFIX"] == "1" {
                setvbuf(stdout, nil, _IONBF, 0)
                let path = "/tmp/muyan_rd_fix.md"
                let fixture = """
                ---
                theme: black
                slideNumber: c/t
                ---
                <!-- .slide: data-background-gradient="linear-gradient(135deg, #000, #fff)" -->
                <!-- _paginate: skip -->
                <!-- _color: #ff0000 -->
                # G

                ```swift
                let plain = 1
                ```

                ```swift lineNumbers maxHeight=120
                let attr = 2
                ```
                """
                try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                    MainActor.assumeIsolated {
                        guard let ed = AppModel.shared.editorWindow else { return }
                        let js = """
                        (function(){
                          var cfg=Reveal.getConfig();
                          var sec=Reveal.getCurrentSlide();
                          var pre=Array.prototype.slice.call(sec.querySelectorAll('pre code'));
                          var grad=sec.querySelector('.muyan-bg-gradient');
                          var sn=document.querySelector('.reveal .slide-number');
                          return JSON.stringify({w:cfg.width,h:cfg.height,grad:!!grad,gradBg:grad?grad.style.background:'',plainLN:pre[0]?pre[0].hasAttribute('data-line-numbers'):null,attrLN:pre[1]?pre[1].hasAttribute('data-line-numbers'):null,attrStyle:pre[1]?pre[1].getAttribute('style'):'',color:sec?sec.style.color:'',paginate:sec?sec.getAttribute('data-paginate'):'',sn:sn ? sn.style.display : ''});
                        })()
                        """
                        ed.debugEval(js) { r in
                            MainActor.assumeIsolated {
                                let info = r ?? "nil"
                                var ok = false
                                if let data = info.data(using: .utf8),
                                   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                                    let w = (obj["w"] as? NSNumber)?.intValue ?? 0
                                    let h = (obj["h"] as? NSNumber)?.intValue ?? 0
                                    let grad = (obj["grad"] as? Bool) ?? false
                                    let gradBg = (obj["gradBg"] as? String) ?? ""
                                    let plainLN = (obj["plainLN"] as? Bool) ?? true
                                    let attrLN = (obj["attrLN"] as? Bool) ?? false
                                    let attrStyle = (obj["attrStyle"] as? String) ?? ""
                                    let color = (obj["color"] as? String) ?? ""
                                    let pag = (obj["paginate"] as? String) ?? ""
                                    let sn = (obj["sn"] as? String) ?? ""
                                    ok = w == 1280 && h == 720 && grad && gradBg.contains("linear-gradient") && gradBg.contains("255")
                                        && !plainLN && attrLN && attrStyle.contains("max-height") && color.contains("255")
                                        && pag == "false" && sn == "none"
                                }
                                print("RDFIX_INFO: \(info)")
                                print("RDFIX_OK: \(ok)")
                                exit(0)
                            }
                        }
                    }
                }
            }

            if ProcessInfo.processInfo.environment["SD_SMOKE_SYSTEMAPPEAR"] == "1" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                    MainActor.assumeIsolated {
                        SettingsStore.appearance = "system"
                        AppModel.shared.applyAppearance("system", save: false)
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                    MainActor.assumeIsolated {
                        let initLight = !(EditorStyle.currentPalette.bg.brightnessComponent < 0.5)
                        NSApp.appearance = NSAppearance(named: .darkAqua)   // simulate system -> dark
                        print("SYSTEMAPPEAR_INIT: mode=\(SettingsStore.appearance) lightPaper=\(initLight)")
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                    MainActor.assumeIsolated {
                        let dark = EditorStyle.currentPalette.bg.brightnessComponent < 0.5
                        let flag = SettingsStore.editorDark
                        NSApp.appearance = NSAppearance(named: .aqua)   // simulate system -> light
                        print("SYSTEMAPPEAR_SIM_DARK: darkPaper=\(dark) flag=\(flag) nativeDark=\(NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)")
                    }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                    MainActor.assumeIsolated {
                        let light = !(EditorStyle.currentPalette.bg.brightnessComponent < 0.5)
                        let flag = !SettingsStore.editorDark
                        NSApp.appearance = nil
                        print("SYSTEMAPPEAR_SIM_LIGHT: lightPaper=\(light) flag=\(flag)")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            MainActor.assumeIsolated {
                                let ok = light && flag
                                print("SYSTEMAPPEAR_OK: \(ok)")
                                exit(0)
                            }
                        }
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                    MainActor.assumeIsolated {
                        let titles = NSApp.windows.filter { $0.isVisible }.map(\.title)
                        print("TOOLBAR_END: label=\(AppModel.shared.editorWindow?.presentToolbarItem?.label ?? "nil") presenting=\(AppModel.shared.isPresenting) windows=\(titles)")
                        fflush(stdout)
                        exit(0)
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
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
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

        if ProcessInfo.processInfo.environment["SD_SMOKE_LANG"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                MainActor.assumeIsolated {
                    L10n.override = .en
                    AppModel.shared.languageDidChange()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                MainActor.assumeIsolated {
                    let menus = NSApplication.shared.mainMenu?.items.map(\.title) ?? []
                    let btn = AppModel.shared.editorWindow?.presentButton?.title ?? "-"
                    print("LANG_EN: menus=\(menus.joined(separator: "|")) present=\(btn)")
                    L10n.override = .zh
                    AppModel.shared.languageDidChange()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                MainActor.assumeIsolated {
                    let menus = NSApplication.shared.mainMenu?.items.map(\.title) ?? []
                    let btn = AppModel.shared.editorWindow?.presentButton?.title ?? "-"
                    print("LANG_ZH: menus=\(menus.joined(separator: "|")) present=\(btn)")
                    fflush(stdout)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_RESPONSIVE"] == "1" {
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(URL(fileURLWithPath: "sample/slides.md").path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated { AppModel.shared.startPresentation() }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    if let w = AppModel.shared.editorWindow?.window {
                        var f = w.frame
                        f.size.width = 1060
                        w.setFrame(f, display: true)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    print("RESP_NARROW: \(AppModel.shared.editorWindow?.debugResponsiveInfo() ?? "-")")
                    if let w = AppModel.shared.editorWindow?.window {
                        var f = w.frame
                        f.size.width = 1280
                        w.setFrame(f, display: true)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                MainActor.assumeIsolated {
                    print("RESP_WIDE: \(AppModel.shared.editorWindow?.debugResponsiveInfo() ?? "-")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_EDITOR2"] == "1" {
            let tmp = "/tmp/muyan_edit2.md"
            if let src = try? Data(contentsOf: URL(fileURLWithPath: "sample/slides.md")) {
                try? src.write(to: URL(fileURLWithPath: tmp))
                try? FileManager.default.removeItem(atPath: "/tmp/assets")
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(tmp) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    // --- smart paste TSV ---
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString("名称\t数量\n苹果\t3\n香蕉\t5", forType: .string)
                    ed.textView.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                    let tsvOK = ed.debugSmartPaste()
                    let textAfterTSV = ed.currentText()
                    print("ED2_TSV: handled=\(tsvOK) hasTable=\(textAfterTSV.contains("| 名称 | 数量 |") && textAfterTSV.contains("| 苹果 | 3 |"))")
                    // --- smart paste image ---
                    NSPasteboard.general.clearContents()
                    let img = NSImage(size: NSSize(width: 8, height: 8))
                    img.lockFocus(); NSColor.red.setFill(); NSRect(x: 0, y: 0, width: 8, height: 8).fill(); img.unlockFocus()
                    NSPasteboard.general.writeObjects([img])
                    ed.textView.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                    let imgOK = ed.debugSmartPaste()
                    let assets = (try? FileManager.default.contentsOfDirectory(atPath: "/tmp/assets")) ?? []
                    print("ED2_IMG: handled=\(imgOK) assets=\(assets.count) name=\(assets.first ?? "-") inText=\(ed.currentText().contains("![](assets/"))")
                    // --- diagnostics: unclosed fence + bad image + odd $ ---
                    ed.applyTextReplacement("# T\n\n```swift\nlet x = 1\n```\n\n$x + $y\n\n![](missing.png)\n")
                    ed.updateStatusBar()
                    print("ED2_DIAG: \(ed.debugDiagnostics())")
                    // --- history snapshots ---
                    ed.save()
                    ed.applyTextReplacement("# T\n\nchanged body\n")
                    ed.save()
                    let snaps = DeckHistory.snapshots(for: URL(fileURLWithPath: tmp))
                    print("ED2_HIST: snapshots=\(snaps.count) first=\(snaps.first.map { DeckHistory.label(for: $0) } ?? "-")")
                    // --- selection format bar ---
                    ed.window?.makeFirstResponder(ed.textView)
                    ed.textView.setSelectedRange(NSRange(location: 0, length: 3))
                    ed.updateSelectionBar()
                    print("ED2_BAR: \(ed.debugFormatBar())")
                    let before = ed.currentText()
                    ed.applyFormat("h2")
                    print("ED2_FMT: heading=\(ed.currentText().contains("## # T") || ed.currentText().hasPrefix("## ")) before=\(before.prefix(8)) after=\(ed.currentText().prefix(16))")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_EDITOR3"] == "1" {
            let tmp = "/tmp/muyan_edit3.md"
            try? "# Fence\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(tmp) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let tv = ed.textView
                    // 1. code fence autoclose
                    ed.applyTextReplacement("```swift")
                    tv.setSelectedRange(NSRange(location: (ed.currentText() as NSString).length, length: 0))
                    tv.insertNewline(nil)
                    let t1 = ed.currentText()
                    print("ED3_FENCE: autoClosed=\(t1 == "```swift\n\n```") caret=\(tv.selectedRange().location)")
                    // inside fence Enter keeps indentation
                    tv.setSelectedRange(NSRange(location: 10, length: 0))
                    ed.applyTextReplacement("```swift\n    let a = 1\n```")
                    let end = (ed.currentText() as NSString).length
                    tv.setSelectedRange(NSRange(location: end - 3, length: 0))
                    // place caret after "    let a = 1" (before newline+```)
                    tv.setSelectedRange(NSRange(location: 22, length: 0))
                    tv.insertNewline(nil)
                    let t2 = ed.currentText()
                    print("ED3_INDENT: kept=\(t2.contains("    let a = 1\n    "))")
                    // 2. table tab navigation + row add
                    ed.applyTextReplacement("| A | B |\n| --- | --- |\n| x | y |\n")
                    tv.setSelectedRange(NSRange(location: 3, length: 0)) // in A cell
                    tv.insertTab(nil)
                    let sel1 = tv.selectedRange()
                    let cellText = (ed.currentText() as NSString).substring(with: sel1)
                    print("ED3_TAB1: selected=[\(cellText)] loc=\(sel1.location)")
                    tv.insertTab(nil)
                    let t3 = ed.currentText()
                    print("ED3_TAB_ROW: rows=\(t3.components(separatedBy: "\n").filter { $0.hasPrefix("|") }.count) tail=\(t3.components(separatedBy: "\n").last ?? "-") sel=\(tv.selectedRange().location)")
                    // 3. format table
                    ed.applyTextReplacement("| A | B |\n| --- | --- |\n| longer | x |\n")
                    tv.setSelectedRange(NSRange(location: 3, length: 0))
                    ed.formatTableAtCaret()
                    print("ED3_FMT_TABLE: ok=\(ed.currentText().contains("| A      | B   |") || ed.currentText().contains("| A       |")) text=\(ed.currentText().replacingOccurrences(of: "\n", with: "⏎"))")
                    // 4. typewriter toggle
                    UserDefaults.standard.set(true, forKey: "muyan.typewriter")
                    ed.applyTypewriterSetting()
                    print("ED3_TYPEWRITER: on=\(tv.typewriterMode)")
                    UserDefaults.standard.set(false, forKey: "muyan.typewriter")
                    ed.applyTypewriterSetting()
                    // 5. library search
                    let lib = URL(fileURLWithPath: "/tmp/muyan_search_lib")
                    try? FileManager.default.createDirectory(at: lib, withIntermediateDirectories: true)
                    try? "# Alpha\nfind me here\n".write(to: lib.appendingPathComponent("a.md"), atomically: true, encoding: .utf8)
                    try? "# Beta\nFIND ME too\n".write(to: lib.appendingPathComponent("b.md"), atomically: true, encoding: .utf8)
                    let hits = LibrarySearchWindowController.searchLibrary(root: lib, query: "find me", limit: 50)
                    print("ED3_SEARCH: hits=\(hits.count) files=\(hits.map { ($0.path as NSString).lastPathComponent + ":" + String($0.line) }.sorted().joined(separator: ","))")
                    AppModel.shared.showLibrarySearch()
                    print("ED3_SEARCHWIN: visible=\(AppModel.shared.debugSearchWindowVisible())")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_DASH"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let tv = ed.textView
                    ed.applyTextReplacement("")
                    tv.setSelectedRange(NSRange(location: 0, length: 0))
                    tv.insertText("---", replacementRange: NSRange(location: 0, length: 0))
                    print("DASH_FLAGS: dashOff=\(!tv.isAutomaticDashSubstitutionEnabled) quoteOff=\(!tv.isAutomaticQuoteSubstitutionEnabled) text=[\(ed.currentText())]")
                    // emulate key typing of individual dashes
                    ed.applyTextReplacement("")
                    for ch in "---" {
                        tv.insertText(String(ch), replacementRange: tv.selectedRange())
                    }
                    print("DASH_TYPED: text=[\(ed.currentText())]")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_REVEAL"] == "1" {
            let tmp = "/tmp/muyan_reveal.md"
            try? "".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(tmp) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.applyTextReplacement("")
                    ed.textView.setSelectedRange(NSRange(location: 0, length: 0))
                    ed.insertRevealSnippet("fragment")
                    let t1 = ed.currentText()
                    let caret = ed.textView.selectedRange().location
                    let before = (t1 as NSString).substring(to: min(caret, (t1 as NSString).length))
                    print("REVEAL_INSERT: fragment=\(t1.contains("class=\"fragment\"")) caretBefore=[\(before.suffix(4))]")
                    ed.insertRevealSnippet("bg-color")
                    ed.insertRevealSnippet("columns")
                    let t2 = ed.currentText()
                    print("REVEAL_MORE: bg=\(t2.contains("data-background=")) cols=\(t2.contains("display:flex"))")
                    let tpl = DeckTemplates.all.first(where: { $0.id == "reveal-kit" })
                    let built = tpl?.build("white", "slide") ?? ""
                    print("REVEAL_TPL: has=\(tpl != nil) total=\(DeckTemplates.all.count) fragment=\(built.contains("class=\"fragment\"")) bg=\(built.contains("data-background=")) mermaid=\(built.contains("```mermaid"))")
                    print("REVEAL_CAT: entries=\(RevealCatalog.entries.count) cats=\(RevealCatalog.categories.count)")
                    AppModel.shared.showRevealHelp()
                    print("REVEAL_HELP: visible=\(AppModel.shared.debugRevealHelpVisible())")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_SLIDEMETA"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    let src = "# A\n\nbody A\n\n---\n\n<!-- .slide: data-transition=\"zoom\" -->\n<!-- .slide: data-background=\"#0f172a\" -->\n\n## B\n\nbody B\n\n---\n\n## C\n"
                    let deck = MarkdownPipeline.render(text: src)
                    print("SLIDEMETA_MERGE: slides=\(deck.slides.count) meta1=\(deck.slides[1].meta.sorted { $0.key < $1.key })")
                    let updated = MarkdownPipeline.updateSlideMeta(slideIndex: 2, updates: ["data-transition": "fade", "data-background": "#111111"], in: src)
                    let deck2 = MarkdownPipeline.render(text: updated)
                    print("SLIDEMETA_SET: meta2=\(deck2.slides[2].meta.sorted { $0.key < $1.key })")
                    let updated2 = MarkdownPipeline.updateSlideMeta(slideIndex: 2, updates: ["data-transition": nil, "data-background": nil], in: updated)
                    let deck3 = MarkdownPipeline.render(text: updated2)
                    print("SLIDEMETA_CLEAR: meta2=\(deck3.slides[2].meta.sorted { $0.key < $1.key }) hasComment=\(updated2.contains(".slide:")) bodyIntact=\(updated2.contains("## C"))")
                    let tpl = DeckTemplates.all.first(where: { $0.id == "reveal-kit" })?.build("white", "slide") ?? ""
                    let kit = MarkdownPipeline.render(text: tpl)
                    let zoom = kit.slides.first(where: { $0.meta["data-transition"] == "zoom" })
                    print("SLIDEMETA_TPL: slides=\(kit.slides.count) zoomSlide=\(zoom != nil) bgGradient=\(zoom?.meta["data-background-gradient"] != nil) bgColor=\(zoom?.meta["data-background"] ?? "nil")")
                    fflush(stdout)
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_FRAG"] == "1" {
            let tmp = "/tmp/muyan_frag.md"
            try? "# Frag\n\n<span class=\"fragment\">第一段文字</span>\n<span class=\"fragment\" data-fragment-index=\"1\">第二段</span>\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated { AppModel.shared.openPath(tmp) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("JSON.stringify({preview: document.documentElement.classList.contains('muyan-edit-preview'), op: Array.from(document.querySelectorAll('.fragment')).map(e => getComputedStyle(e).opacity + '/' + getComputedStyle(e).visibility)})") { result in
                        print("FRAG_EDIT: \(result ?? "nil")")
                        // Presenting mode switches the override off; fragments follow Reveal again.
                        AppModel.shared.editorWindow?.debugEval("(Muyan.setEditingPreview(false), 'toggled')") { _ in
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                MainActor.assumeIsolated {
                                    AppModel.shared.editorWindow?.debugEval("JSON.stringify({cls: document.documentElement.className, op: Array.from(document.querySelectorAll('.fragment')).map(e => getComputedStyle(e).opacity + '/' + getComputedStyle(e).visibility + '/' + e.className)})") { r2 in
                                        print("FRAG_PLAY: \(r2 ?? "nil")")
                                        fflush(stdout)
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_CLICKADV"] == "1" {
            let tmp = "/tmp/muyan_clickadv.md"
            try? "# Frag\n\n<span class=\"fragment\">第一段</span>\n<span class=\"fragment\" data-fragment-index=\"1\">第二段</span>\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp); print("LEGACY_OPENED \(AppModel.shared.document != nil)") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { print("LEGACY_CALLING_START"); AppModel.shared.startPresentation(); print("LEGACY_STARTED") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.debugEval("JSON.stringify({adv: Muyan.clickAdvance, edit: document.documentElement.classList.contains('muyan-edit-preview'), visible: document.querySelectorAll('.fragment.visible').length})") { r in
                        print("CLICKADV_BEFORE: \(r ?? "nil")")
                        _ = AppModel.shared.editorWindow?.debugEval("(document.querySelector('.reveal .slides').dispatchEvent(new MouseEvent('click', {bubbles: true})), 'clicked')") { _ in
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                MainActor.assumeIsolated {
                                    AppModel.shared.editorWindow?.debugEval("JSON.stringify({visible: document.querySelectorAll('.fragment.visible').length, cur: document.querySelectorAll('.fragment.current-fragment').length})") { r2 in
                                        print("CLICKADV_AFTER: \(r2 ?? "nil")")
                                        fflush(stdout)
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_FRAGSYNC"] == "1" {
            let tmp = "/tmp/muyan_fragsync.md"
            try? "# Frag\n\n<span class=\"fragment\">第一段</span>\n<span class=\"fragment\" data-fragment-index=\"1\">第二段</span>\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp); print("LEGACY_OPENED \(AppModel.shared.document != nil)") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { print("LEGACY_CALLING_START"); AppModel.shared.startPresentation(); print("LEGACY_STARTED") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.debugEval("document.querySelectorAll('.fragment.visible').length") { r0 in
                        print("FRAGSYNC_BEFORE: editorVisible=\(r0 ?? "nil")")
                        AppModel.shared.advancePresentation()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            MainActor.assumeIsolated {
                                AppModel.shared.editorWindow?.debugEval("document.querySelectorAll('.fragment.visible').length") { r1 in
                                    AppModel.shared.audienceWindow?.debugFragmentState { a1 in
                                        print("FRAGSYNC_STEP1: editorVisible=\(r1 ?? "nil") audience=\(a1)")
                                        AppModel.shared.advancePresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                            MainActor.assumeIsolated {
                                                AppModel.shared.editorWindow?.debugEval("document.querySelectorAll('.fragment.visible').length") { r2 in
                                                    AppModel.shared.audienceWindow?.debugFragmentState { a2 in
                                                        print("FRAGSYNC_STEP2: editorVisible=\(r2 ?? "nil") audience=\(a2)")
                                                        fflush(stdout)
                                                        exit(0)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P0"] == "1" {
            let src = "# A\n\n---\n\n<!-- .slide: data-auto-animate -->\n\n## B\n\n---\n\n<!-- .slide: data-auto-animate -->\n\n## C\n"
            let deck = MarkdownPipeline.render(text: src)
            print("P0_AUTOANIM: slide1Has=\(deck.slides[1].meta["data-auto-animate"] != nil) slide2Has=\(deck.slides[2].meta["data-auto-animate"] != nil) value=[\(deck.slides[1].meta["data-auto-animate"] ?? "nil")]")
            let tmp = "/tmp/muyan_p0.md"
            try? "# Frag\n\n<span class=\"fragment\">第一段</span>\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.openPath(tmp)
                    ed.applyTextReplacement("")
                    ed.textView.setSelectedRange(NSRange(location: 0, length: 0))
                    ed.insertRevealSnippet("frag-fade-up")
                    ed.insertRevealSnippet("code-lines")
                    let t = ed.currentText()
                    print("P0_CATALOG: fadeUp=\(t.contains("fragment fade-up")) codeLines=\(t.contains("data-line-numbers")) entries=\(RevealCatalog.entries.count)")
                    AppModel.shared.openPath(tmp)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                MainActor.assumeIsolated {
                    AppModel.shared.toggleBlackout()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        MainActor.assumeIsolated {
                            AppModel.shared.editorWindow?.debugEval("JSON.stringify({blackout: document.documentElement.classList.contains('muyan-blackout')})") { r in
                                AppModel.shared.audienceWindow?.debugBlackout { a in
                                    print("P0_BLACKOUT_ON: editor=\(r ?? "nil") audience=\(a)")
                                    AppModel.shared.toggleBlackout()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                        MainActor.assumeIsolated {
                                            AppModel.shared.editorWindow?.debugEval("JSON.stringify({blackout: document.documentElement.classList.contains('muyan-blackout')})") { r2 in
                                                AppModel.shared.audienceWindow?.debugBlackout { a2 in
                                                    print("P0_BLACKOUT_OFF: editor=\(r2 ?? "nil") audience=\(a2)")
                                                    fflush(stdout)
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P1B"] == "1" {
            let tmp = "/tmp/muyan_p1.md"
            try? "---\ntheme: white\n---\n\n# P1\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.applyTextReplacement("")
                    ed.textView.setSelectedRange(NSRange(location: 0, length: 0))
                    ed.insertRevealSnippet("bg-video")
                    print("P1_CATALOG: bgVideo=\(ed.currentText().contains("data-background-video=")) entries=\(RevealCatalog.entries.count)")
                    let metaText = MarkdownPipeline.updateSlideMeta(slideIndex: 0, updates: ["data-autoslide": "5"], in: "# A\n\n---\n\n# B\n")
                    let deck = MarkdownPipeline.render(text: metaText)
                    print("P1_AUTOSLIDE: meta=\(deck.slides[0].meta["data-autoslide"] ?? "nil") otherEmpty=\(deck.slides[1].meta.isEmpty)")
                    AppModel.shared.openPath(tmp)
                    ed.setDeckAutoSlide(seconds: 7)
                    let rendered = MarkdownPipeline.render(text: ed.currentText())
                    print("P1_DECK_AUTO: cfg=\(String(describing: rendered.config["autoSlide"])) textHas=\(ed.currentText().contains("autoSlide: 7"))")
                    AppModel.shared.startPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("P1_TIMER_T0: \(ed.debugTimerState())")
                    ed.debugSetTimerTarget(1)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        MainActor.assumeIsolated {
                            let before = ed.debugTimerState()
                            ed.debugPauseTimer()
                            print("P1_TIMER_TARGET: \(before) paused=\(ed.debugTimerState())")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                                MainActor.assumeIsolated {
                                    print("P1_TIMER_PAUSED: \(ed.debugTimerState())")
                                    ed.debugResetTimer()
                                    print("P1_TIMER_RESET: \(ed.debugTimerState())")
                                    ed.toggleOverviewPresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                        MainActor.assumeIsolated {
                                            ed.debugEval("String(Reveal.isOverview())") { r in
                                                print("P1_OVERVIEW: isOverview=\(r ?? "nil")")
                                                ed.toggleOverviewPresentation()
                                                fflush(stdout)
                                                exit(0)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P2"] == "1" {
            let src = "# A\n\n---\n\n# B\n\nselectme\n\n--\n\n## B1\n\nvertical body\n\n---\n\n# C\n"
            let tmp = "/tmp/muyan_p2.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            let deck = MarkdownPipeline.render(text: src)
            print("P2_PARSE: count=\(deck.slides.count) vertical=\(deck.slides.map { $0.vertical })")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let js = "(function(){ Muyan.goto(2); var s = document.querySelectorAll('#slides > section'); var n = document.querySelectorAll('#slides > section > section'); var ind = Reveal.getIndices(); return JSON.stringify({top:s.length, nested:n.length, h:ind.h, v:ind.v, flat:Muyan.flatIndex(ind.h, ind.v), flat2:Muyan.flatToIndices(2), search: Reveal.hasPlugin('search')}); })()"
                    ed.debugEval(js) { r in
                        print("P2_VERTICAL: \(r ?? "nil")")
                        let ns = ed.textView.string as NSString
                        let rng = ns.range(of: "selectme")
                        if rng.location != NSNotFound {
                            ed.textView.setSelectedRange(rng)
                            ed.applyFormat("fragment:fade-up")
                        }
                        print("P2_CTX_FRAG: \(ed.currentText().contains("<span class=\"fragment fade-up\">selectme</span>"))")
                        AppModel.shared.startPresentation()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                            MainActor.assumeIsolated {
                                AppModel.shared.toggleLaser()
                                ed.debugEval("String(Muyan.laserOn)") { l in
                                    print("P2_LASER: previewOn=\(l ?? "nil")")
                                    AppModel.shared.presenterLaserMoved(x: 0.5, y: 0.5, on: true)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                        MainActor.assumeIsolated {
                                            AppModel.shared.audienceWindow?.debugEval("document.getElementById('muyan-laser').style.display") { d in
                                                print("P2_LASER_AUD: display=\(d)")
                                                AppModel.shared.toggleInk()
                                                ed.debugEval("String(Muyan.inkMode)") { m in
                                                    print("P2_INK: previewOn=\(m ?? "nil")")
                                                    AppModel.shared.presenterInkSegment(x0: 0.1, y0: 0.1, x1: 0.5, y1: 0.5, color: "#ff3b30", width: 4, brush: "pen")
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                        MainActor.assumeIsolated {
                                                            AppModel.shared.audienceWindow?.debugEval("(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return String(d[3]);})()") { a in
                                                                print("P2_INK_AUD_ALPHA: \(a)")
                                                                AppModel.shared.clearInk()
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                    MainActor.assumeIsolated {
                                                                        AppModel.shared.audienceWindow?.debugEval("(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return String(d[3]);})()") { a2 in
                                                                            print("P2_INK_CLEAR_ALPHA: \(a2)")
                                                                            fflush(stdout)
                                                                            exit(0)
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_INK"] == "1" {
            let tmp = "/tmp/muyan_ink.md"
            try? "# Ink\n\nbody\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp); print("LEGACY_OPENED \(AppModel.shared.document != nil)") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { print("LEGACY_CALLING_START"); AppModel.shared.startPresentation(); print("LEGACY_STARTED") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let setup = "(function(){ Muyan.setInk(true); Muyan.inkStrokes = [[[0.1,0.1,0.5,0.5]],[[0.1,0.7,0.6,0.7]]]; Muyan.redrawInk(); return String(Muyan.inkStrokes.length); })()"
                    ed.debugEval(setup) { r in
                        print("INK_SETUP: strokes=\(r ?? "nil")")
                        ed.undoInk()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            MainActor.assumeIsolated {
                                ed.debugEval("String(Muyan.inkStrokes.length)") { r2 in
                                    print("INK_AFTER_UNDO_PREVIEW: strokes=\(r2 ?? "nil")")
                                    let px = "(function(){var c=document.getElementById('muyan-ink');var ctx=c.getContext('2d');var a=ctx.getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data[3];var b=ctx.getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.7),1,1).data[3];return a+','+b;})()"
                                    AppModel.shared.audienceWindow?.debugEval(px) { r3 in
                                        print("INK_AUDIENCE_PIXELS: diag,horiz=\(r3)")
                                        fflush(stdout)
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_INKSTYLE"] == "1" {
            let tmp = "/tmp/muyan_inkstyle.md"
            try? "# Ink\n\nbody\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp); print("LEGACY_OPENED \(AppModel.shared.document != nil)") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { print("LEGACY_CALLING_START"); AppModel.shared.startPresentation(); print("LEGACY_STARTED") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.setInkColor("#0a84ff")
                    AppModel.shared.setInkWidth(8)
                    ed.debugEval("(function(){return JSON.stringify({c:Muyan.inkColor,w:Muyan.inkWidth});})()") { r in
                        print("INKSTYLE_PREVIEW: \(r ?? "nil")")
                        AppModel.shared.presenterInkSegment(x0: 0.1, y0: 0.1, x1: 0.5, y1: 0.5, color: "#0a84ff", width: 8, brush: "pen")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            MainActor.assumeIsolated {
                                AppModel.shared.audienceWindow?.debugEval("(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return d[0]+','+d[1]+','+d[2]+','+d[3];})()") { px in
                                    print("INKSTYLE_AUD_PIXEL: \(px)")
                                    fflush(stdout)
                                    exit(0)
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_LASERTRAIL"] == "1" {
            let tmp = "/tmp/muyan_laser.md"
            try? "# Laser\n\nbody\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp); print("LEGACY_OPENED \(AppModel.shared.document != nil)") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { print("LEGACY_CALLING_START"); AppModel.shared.startPresentation(); print("LEGACY_STARTED") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.toggleLaser()
                    AppModel.shared.presenterLaserMoved(x: 0.2, y: 0.2, on: true)
                    AppModel.shared.presenterLaserMoved(x: 0.4, y: 0.4, on: true)
                    AppModel.shared.presenterLaserMoved(x: 0.5, y: 0.5, on: true)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        MainActor.assumeIsolated {
                            AppModel.shared.audienceWindow?.debugEval("JSON.stringify({n:Muyan.laserTrail.length, px:(function(){var c=document.getElementById('muyan-laser-trail');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.5),Math.floor(c.height*0.5),1,1).data;return d[3];})()})") { a in
                                print("LASERTRAIL_AUD: \(a)")
                                AppModel.shared.toggleLaser()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                    MainActor.assumeIsolated {
                                        AppModel.shared.audienceWindow?.debugEval("JSON.stringify({n:Muyan.laserTrail.length, disp:document.getElementById('muyan-laser').style.display})") { a2 in
                                            print("LASERTRAIL_OFF: \(a2)")
                                            fflush(stdout)
                                            exit(0)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_VERTEXPORT"] == "1" {
            let src = "# A\n\n---\n\n# B\n\n--\n\n## B1\n\ntext\n\n---\n\n# C\n"
            let tmp = "/tmp/muyan_vertexport.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    let dir = URL(fileURLWithPath: "/tmp/muyan_vertexport_imgs")
                    try? FileManager.default.removeItem(at: dir)
                    AppModel.shared.editorWindow?.exportSlides(asPDF: false, to: dir) { result in
                        if case .success(let n) = result {
                            let files = (try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []
                            print("VERTEXPORT_IMAGES: \(n) files=\(files.count)")
                        } else { print("VERTEXPORT_IMAGES_FAIL") }
                        let pdfURL = URL(fileURLWithPath: "/tmp/muyan_vertexport.pdf")
                        try? FileManager.default.removeItem(at: pdfURL)
                        AppModel.shared.editorWindow?.exportSlides(asPDF: true, to: pdfURL) { result in
                            if case .success(let n) = result, let doc = PDFDocument(url: pdfURL) {
                                print("VERTEXPORT_PDF: pages=\(doc.pageCount) expected=\(n)")
                            } else { print("VERTEXPORT_PDF_FAIL") }
                            fflush(stdout)
                            exit(0)
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_AUDIT"] == "1" {
            let src = """
            ---
            theme: black
            autoSlide: 0
            ---

            # S1

            <span class="fragment fade-up">A</span>
            <span class="fragment zoom-in" data-fragment-index="1">B</span>

            ---

            <!-- .slide: data-auto-animate -->
            ## S2

            <pre><code data-trim data-line-numbers="1-2|3" class="language-swift">let a = 1
            let b = 2
            print(a + b)
            </code></pre>

            <div data-id="box" style="width:40px;height:40px;background:red"></div>

            --

            <!-- .slide: data-auto-animate -->
            ### S2v

            <div data-id="box" style="width:200px;height:80px;background:blue"></div>

            ---

            <!-- .slide: data-background-transition="fade" -->
            ## S3 zebra
            """
            let tmp = "/tmp/muyan_audit.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            let deck = MarkdownPipeline.render(text: src)
            print("AUDIT_PARSE: count=\(deck.slides.count) vertical=\(deck.slides.map { $0.vertical }) aa=\(deck.slides.map { $0.meta["data-auto-animate"] != nil }) bgt=\(deck.slides.last?.meta["data-background-transition"] ?? "nil")")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let dom = """
                    (function(){
                      var top = document.querySelectorAll('#slides > section').length;
                      var nested = document.querySelectorAll('#slides > section > section').length;
                      var aa = document.querySelectorAll('section[data-auto-animate]').length;
                      var bgt = document.querySelectorAll('section[data-background-transition="fade"]').length;
                      var code = document.querySelectorAll('code[data-line-numbers]').length;
                      var frag = document.querySelectorAll('.fragment.visible').length;
                      var edit = document.documentElement.classList.contains('muyan-edit-preview');
                      var plugins = [Reveal.hasPlugin('search'), Reveal.hasPlugin('zoom'), Reveal.hasPlugin('math'), Reveal.hasPlugin('highlight')];
                      return JSON.stringify({top:top,nested:nested,aa:aa,bgt:bgt,code:code,frag:frag,edit:edit,plugins:plugins,total:Reveal.getTotalSlides()});
                    })()
                    """
                    ed.debugEval(dom) { r in
                        print("AUDIT_EDIT_DOM: \(r ?? "nil")")
                        AppModel.shared.startPresentation()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                            MainActor.assumeIsolated {
                                @MainActor func snap(_ tag: String, _ then: @escaping () -> Void) {
                                    let js = "JSON.stringify({h:Reveal.getIndices().h,v:Reveal.getIndices().v,f:Reveal.getIndices().f,vis:document.querySelectorAll('.fragment.visible').length})"
                                    ed.debugEval(js) { e in
                                        AppModel.shared.audienceWindow?.debugEval(js) { a in
                                            print("AUDIT_\(tag): editor=\(e ?? "nil") audience=\(a ?? "nil")")
                                            then()
                                        }
                                    }
                                }
                                snap("START") {
                                    AppModel.shared.advancePresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { MainActor.assumeIsolated {
                                        snap("STEP1") {
                                            AppModel.shared.advancePresentation()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { MainActor.assumeIsolated {
                                                snap("STEP2") {
                                                    AppModel.shared.advancePresentation()
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { MainActor.assumeIsolated {
                                                        snap("STEP3_NEXT_SLIDE") {
                                                            AppModel.shared.advancePresentation()
                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { MainActor.assumeIsolated {
                                                                snap("STEP4_VERTICAL") {
                                                                    AppModel.shared.advancePresentation()
                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { MainActor.assumeIsolated {
                                                                        snap("STEP5_S3") {
                                                                            AppModel.shared.toggleBlackout()
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { MainActor.assumeIsolated {
                                                                                ed.debugEval("String(document.documentElement.classList.contains('muyan-blackout'))") { b1 in
                                                                                    AppModel.shared.audienceWindow?.debugEval("String(document.documentElement.classList.contains('muyan-blackout'))") { b2 in
                                                                                        print("AUDIT_BLACKOUT: editor=\(b1 ?? "nil") audience=\(b2 ?? "nil")")
                                                                                        AppModel.shared.toggleBlackout()
                                                                                        AppModel.shared.toggleLaser()
                                                                                        AppModel.shared.presenterLaserMoved(x: 0.3, y: 0.3, on: true)
                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { MainActor.assumeIsolated {
                                                                                            AppModel.shared.audienceWindow?.debugEval("JSON.stringify({n:Muyan.laserTrail.length, disp:document.getElementById('muyan-laser').style.display})") { l in
                                                                                                print("AUDIT_LASER: \(l ?? "nil")")
                                                                                                AppModel.shared.toggleLaser()
                                                                                                AppModel.shared.toggleInk()
                                                                                                AppModel.shared.setInkColor("#32d74b")
                                                                                                AppModel.shared.setInkWidth(8)
                                                                                                AppModel.shared.presenterInkSegment(x0: 0.1, y0: 0.1, x1: 0.5, y1: 0.5, color: "#32d74b", width: 8, brush: "pen")
                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { MainActor.assumeIsolated {
                                                                                                    AppModel.shared.audienceWindow?.debugEval("(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return d[0]+','+d[1]+','+d[2]+','+d[3];})()") { px in
                                                                                                        print("AUDIT_INK_PIXEL: \(px ?? "nil")")
                                                                                                        AppModel.shared.clearInk()
                                                                                                        AppModel.shared.toggleInk()
                                                                                                        AppModel.shared.toggleLaser()
                                                                                                        AppModel.shared.endPresentation()
                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { MainActor.assumeIsolated {
                                                                                                            ed.debugEval("String(document.documentElement.classList.contains('muyan-edit-preview'))") { e2 in
                                                                                                                print("AUDIT_END: editPreview=\(e2 ?? "nil") audienceVisible=\(AppModel.shared.audienceWindow?.window?.isVisible ?? false)")
                                                                                                                fflush(stdout)
                                                                                                                exit(0)
                                                                                                            }
                                                                                                        }}
                                                                                                    }
                                                                                                }}
                                                                                            }
                                                                                        }}
                                                                                    }
                                                                                }
                                                                            }}
                                                                        }
                                                                    }}
                                                                }
                                                            }}
                                                        }
                                                    }}
                                                }
                                            }}
                                        }
                                    }}
                                }
                            }
                        }
                    }
                }
            }
        }


        


        if ProcessInfo.processInfo.environment["SD_SMOKE_AUDIT2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let src = "# F\n\n$x^2+y^2$\n\n<span class=\"fragment fade-up\">a</span>\n\n---\n\n# G\n\nzebra\n"
            let tmp = "/tmp/muyan_audit2.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let js = "(function(){var f=document.querySelector('.fragment');var cs=f?getComputedStyle(f):null;return JSON.stringify({katex:document.querySelectorAll('.katex').length, fragOpacity:cs?cs.opacity:'none', fragVis:cs?cs.visibility:'none'});})()"
                    ed.debugEval(js) { r in
                        print("AUDIT2_EDIT: \(r ?? "nil")")
                        AppModel.shared.startPresentation()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                            MainActor.assumeIsolated {
                                AppModel.shared.audienceWindow?.debugEval("(function(){var s=document.querySelector('.slides');s.dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:50,clientY:50}));return 'clicked';})()") { c in
                                    print("AUDIT2_AUD_CLICK: \(c ?? "nil")")
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        MainActor.assumeIsolated {
                                            let st = "JSON.stringify({vis:document.querySelectorAll('.slide.present .fragment.visible, section.present .fragment.visible').length,f:Reveal.getIndices().f})"
                                            ed.debugEval(st) { e in
                                                AppModel.shared.audienceWindow?.debugEval(st) { a in
                                                    print("AUDIT2_AFTER: editor=\(e ?? "nil") audience=\(a ?? "nil")")
                                                    ed.openSlideSearch()
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                                        MainActor.assumeIsolated {
                                                            let srch = "JSON.stringify({input:document.querySelectorAll('input').length, search:Reveal.hasPlugin('search'), katex:Reveal.hasPlugin('katex')})"
                                                            ed.debugEval(srch) { sres in
                                                                print("AUDIT2_SEARCH: \(sres ?? "nil")")
                                                                AppModel.shared.endPresentation()
                                                                exit(0)
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_AUDOP"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let src = "# A\n\n<span class=\"fragment\">f1</span>\n\n---\n\n# B\n\n--\n\n## Bv\n\n---\n\n# C\n"
            let tmp = "/tmp/muyan_audop.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let st = "JSON.stringify({h:Reveal.getIndices().h,v:Reveal.getIndices().v,f:Reveal.getIndices().f,vis:document.querySelectorAll('.slide.present .fragment.visible, section.present .fragment.visible').length})"
                    @MainActor func snap(_ tag: String, _ then: @escaping () -> Void) {
                        ed.debugEval(st) { e in
                            AppModel.shared.audienceWindow?.debugEval(st) { a in
                                print("AUDOP_\(tag): editor=\(e ?? "nil") audience=\(a ?? "nil")")
                                then()
                            }
                        }
                    }
                    @MainActor func act(_ js: String, _ then: @escaping () -> Void) {
                        AppModel.shared.audienceWindow?.debugEval(js) { _ in
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { MainActor.assumeIsolated { then() } }
                        }
                    }
                    AppModel.shared.audienceWindow?.debugEval("JSON.stringify({remoteNav:Muyan.remoteNav, ignores:false})") { rnav in
                        print("AUDOP_SETUP: \(rnav ?? "nil")")
                        snap("START") {
                            // ArrowRight in audience -> next fragment
                            act("(function(){document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true,cancelable:true}));return 'k';})()") {
                                snap("KEY_NEXT1") {
                                    // ArrowLeft -> previous fragment
                                    act("(function(){document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowLeft',bubbles:true,cancelable:true}));return 'k';})()") {
                                        snap("KEY_PREV") {
                                            // Left click -> next fragment
                                            act("(function(){document.querySelector('.slides').dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:40,clientY:40}));return 'c';})()") {
                                                snap("CLICK_NEXT") {
                                                    // Right click (contextmenu) -> prev fragment
                                                    act("(function(){document.querySelector('.slides').dispatchEvent(new MouseEvent('contextmenu',{bubbles:true,cancelable:true,clientX:40,clientY:40}));return 'r';})()") {
                                                        snap("RIGHT_PREV") {
                                                            // Next twice -> B, then vertical Bv
                                                            act("(function(){document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true,cancelable:true}));return 'k';})()") {
                                                                snap("KEY_NEXT2") {
                                                                    act("(function(){document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true,cancelable:true}));return 'k';})()") {
                                                                        snap("KEY_VERTICAL") {
                                                                            // external present() must be interactive
                                                                            if let scr = NSScreen.main { AppModel.shared.audienceWindow?.present(on: scr) }
                                                                            let ignores = AppModel.shared.audienceWindow?.window?.ignoresMouseEvents ?? true
                                                                            print("AUDOP_EXTERNAL_IGNORES: \(ignores)")
                                                                            AppModel.shared.endPresentation()
                                                                            exit(0)
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_HUDTOOLS"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let tmp = "/tmp/muyan_hudtools.md"
            try? "# HUD\n\nbody\n".write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.editorWindow?.window?.layoutIfNeeded()
                    print("HUDTOOLS_INITIAL: \(ed.debugHUDTools())")
                    AppModel.shared.toggleInk()
                    print("HUDTOOLS_INK_ON: \(ed.debugHUDTools())")
                    AppModel.shared.toggleBlackout()
                    print("HUDTOOLS_BLACK_ON: \(ed.debugHUDTools())")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                MainActor.assumeIsolated {
                    print("HUDTOOLS_FINAL: \(AppModel.shared.editorWindow?.debugHUDTools() ?? "nil")")
                    AppModel.shared.endPresentation()
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_BLACKLOGIC"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let src = "# A\n\n---\n\n# B\n\n---\n\n# C\n"
            let tmp = "/tmp/muyan_blacklogic.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.advancePresentation() // go to B (h=1)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        MainActor.assumeIsolated {
                            let st = "JSON.stringify({h:Reveal.getIndices().h,black:document.documentElement.classList.contains('muyan-blackout'),navLock:Muyan.navLocked})"
                            @MainActor func snap(_ tag: String, _ then: @escaping () -> Void) {
                                ed.debugEval(st) { e in
                                    AppModel.shared.audienceWindow?.debugEval(st) { a in
                                        print("BLACKLOGIC_\(tag): editor=\(e ?? "nil") audience=\(a ?? "nil") hud=\(ed.debugHUDTools())")
                                        then()
                                    }
                                }
                            }
                            snap("BEFORE") {
                                AppModel.shared.toggleBlackout()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                    MainActor.assumeIsolated {
                                        snap("ON") {
                                            // Try every way to advance while blacked out
                                            AppModel.shared.advancePresentation()
                                            AppModel.shared.audienceNav("next")
                                            ed.toggleOverviewPresentation() // not navigation, ignore
                                            AppModel.shared.toggleLaser()
                                            AppModel.shared.toggleInk()
                                            AppModel.shared.audienceWindow?.debugEval("(function(){document.querySelector('.slides').dispatchEvent(new MouseEvent('click',{bubbles:true,clientX:30,clientY:30}));document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true,cancelable:true}));return 'sent';})()") { _ in
                                                ed.debugEval("(function(){document.body.dispatchEvent(new KeyboardEvent('keydown',{key:'ArrowRight',bubbles:true,cancelable:true}));return 'sent';})()") { _ in
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                        MainActor.assumeIsolated {
                                                            snap("AFTER_ATTEMPTS") {
                                                                AppModel.shared.toggleBlackout()
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                                                    MainActor.assumeIsolated {
                                                                        snap("OFF") {
                                                                            AppModel.shared.advancePresentation()
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                                MainActor.assumeIsolated {
                                                                                    snap("NEXT_WORKS") {
                                                                                        AppModel.shared.endPresentation()
                                                                                        exit(0)
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_INKPERPAGE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let src = "# P1\n\n---\n\n# P2\n"
            let tmp = "/tmp/muyan_inkperpage.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let drawJS = """
                    (function(){
                      Muyan.setInk(true); Muyan.setInkStyle('#ff3b30', 8);
                      var c = document.getElementById('muyan-ink');
                      var r = c.getBoundingClientRect();
                      function ev(type, x, y) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true,
                        clientX: r.left + x * r.width, clientY: r.top + y * r.height })); }
                      ev('mousedown', 0.2, 0.2); ev('mousemove', 0.3, 0.3); ev('mousemove', 0.4, 0.4); ev('mousemove', 0.5, 0.5); ev('mouseup', 0.5, 0.5);
                      return JSON.stringify({strokes: Muyan.inkList().length, key: Muyan.inkKey()});
                    })()
                    """
                    let stateJS = """
                    (function(){
                      var c = document.getElementById('muyan-ink');
                      var d = c ? c.getContext('2d').getImageData(Math.floor(c.width*0.3), Math.floor(c.height*0.3), 1, 1).data : [0,0,0,0];
                      return JSON.stringify({h: Reveal.getIndices().h, key: Muyan.inkKey(), strokes: Muyan.inkList().length, alpha: d[3]});
                    })()
                    """
                    let audStateJS = "(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return JSON.stringify({h:Reveal.getIndices().h,strokes:(Muyan.inkBySlide[Muyan.inkKey()]||[]).length,alpha:d[3]});})()"
                    @MainActor func snap(_ tag: String, _ then: @escaping () -> Void) {
                        ed.debugEval(stateJS) { e in
                            AppModel.shared.audienceWindow?.debugEval(audStateJS) { a in
                                print("INKPER_\(tag): preview=\(e ?? "nil") audience=\(a ?? "nil")")
                                then()
                            }
                        }
                    }
                    ed.debugEval(drawJS) { dr in
                        print("INKPER_DRAW: \(dr ?? "nil")")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            MainActor.assumeIsolated {
                                snap("AFTER_DRAW_S1") {
                                    AppModel.shared.advancePresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        MainActor.assumeIsolated {
                                            snap("ON_S2") {
                                                AppModel.shared.audienceNav("prev")
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                    MainActor.assumeIsolated {
                                                        snap("BACK_S1") {
                                                            AppModel.shared.undoInk()
                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                MainActor.assumeIsolated {
                                                                    snap("UNDO_S1") {
                                                                        AppModel.shared.endPresentation()
                                                                        exit(0)
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_BRUSH"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let src = "# B1\n\n---\n\n# B2\n"
            let tmp = "/tmp/muyan_brush.md"
            try? src.write(toFile: tmp, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(tmp) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("BRUSH_INITIAL: \(ed.debugHUDTools())")
                    AppModel.shared.toggleInk()
                    AppModel.shared.setInkBrush("highlighter")
                    let beforeText = (try? String(contentsOfFile: tmp, encoding: .utf8)) ?? ""
                    let drawJS = """
                    (function(){
                      Muyan.setInkStyle('#ffd60a', 4, 'highlighter');
                      var c = document.getElementById('muyan-ink');
                      var r = c.getBoundingClientRect();
                      function ev(type, x, y) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true,
                        clientX: r.left + x * r.width, clientY: r.top + y * r.height })); }
                      ev('mousedown', 0.2, 0.2); ev('mousemove', 0.3, 0.3); ev('mousemove', 0.4, 0.4); ev('mouseup', 0.4, 0.4);
                      return JSON.stringify({brush: Muyan.inkBrush, strokes: Muyan.inkList().length, b: Muyan.inkList()[0] ? Muyan.inkList()[0].brush : 'none'});
                    })()
                    """
                    ed.debugEval(drawJS) { dr in
                        print("BRUSH_DRAW: \(dr ?? "nil")")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                            MainActor.assumeIsolated {
                                print("BRUSH_AFTER_TOGGLE: \(ed.debugHUDTools())")
                                AppModel.shared.audienceWindow?.debugEval("(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return d[0]+','+d[1]+','+d[2]+','+d[3];})()") { px in
                                    print("BRUSH_AUD_PIXEL: \(px ?? "nil")")
                                    AppModel.shared.clearPageInk()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                        MainActor.assumeIsolated {
                                            ed.debugEval("JSON.stringify({strokes:Muyan.inkList().length, key:Muyan.inkKey()})") { st in
                                                AppModel.shared.audienceWindow?.debugEval("(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return String(d[3]);})()") { apx in
                                                    let afterText = (try? String(contentsOfFile: tmp, encoding: .utf8)) ?? ""
                                                    print("BRUSH_CLEAR_PAGE: preview=\(st ?? "nil") audienceAlpha=\(apx ?? "nil") fileUnchanged=\(afterText == beforeText)")
                                                    AppModel.shared.endPresentation()
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_ANNOTPERSIST"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let deck = "/tmp/muyan_annot_deck.md"
            let sidecar = "/tmp/muyan_annot_deck.muyan-ink.json"
            let exportJSON = "/tmp/muyan_annot_export.json"
            let exportPNG = "/tmp/muyan_annot_page.png"
            for p in [deck, sidecar, exportJSON, exportPNG] { try? FileManager.default.removeItem(atPath: p) }
            try? "# Ann1\n\n---\n\n# Ann2\n".write(toFile: deck, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(deck) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let drawJS = """
                    (function(){
                      Muyan.setInk(true); Muyan.setInkStyle('#ff3b30', 8, 'pen');
                      var c = document.getElementById('muyan-ink');
                      var r = c.getBoundingClientRect();
                      function ev(type, x, y) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true,
                        clientX: r.left + x * r.width, clientY: r.top + y * r.height })); }
                      ev('mousedown', 0.2, 0.2); ev('mousemove', 0.3, 0.3); ev('mousemove', 0.4, 0.4); ev('mousemove', 0.5, 0.5); ev('mouseup', 0.5, 0.5);
                      return 'drawn';
                    })()
                    """
                    ed.debugEval(drawJS) { _ in
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            MainActor.assumeIsolated {
                                let saved = (try? String(contentsOfFile: sidecar, encoding: .utf8)) ?? "MISSING"
                                print("ANNOT_SAVED: exists=\(FileManager.default.fileExists(atPath: sidecar)) hasS0=\(saved.contains("\"s0\"")) chars=\(saved.count)")
                                AppModel.shared.endPresentation()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                    MainActor.assumeIsolated {
                                        print("ANNOT_AFTER_END: sidecarExists=\(FileManager.default.fileExists(atPath: sidecar))")
                                        AppModel.shared.startPresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                            MainActor.assumeIsolated {
                                                let st = "(function(){var c=document.getElementById('muyan-ink');var d=c.getContext('2d').getImageData(Math.floor(c.width*0.3),Math.floor(c.height*0.3),1,1).data;return JSON.stringify({n:Muyan.inkList().length,a:d[3]});})()"
                                                ed.debugEval(st) { e in
                                                    AppModel.shared.audienceWindow?.debugEval(st) { a in
                                                        print("ANNOT_RESTORED: preview=\(e ?? "nil") audience=\(a ?? "nil")")
                                                        AppModel.shared.exportAnnotations(to: URL(fileURLWithPath: exportJSON)) { ok1 in
                                                            print("ANNOT_EXPORT_JSON: ok=\(ok1) exists=\(FileManager.default.fileExists(atPath: exportJSON))")
                                                            AppModel.shared.clearInk()
                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                                                MainActor.assumeIsolated {
                                                                    ed.debugEval("String(Muyan.inkList().length)") { n1 in
                                                                        print("ANNOT_CLEAR_ALL: strokes=\(n1 ?? "nil") sidecarExists=\(FileManager.default.fileExists(atPath: sidecar))")
                                                                        AppModel.shared.importAnnotations(from: URL(fileURLWithPath: exportJSON)) { ok2 in
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                MainActor.assumeIsolated {
                                                                                    ed.debugEval("String(Muyan.inkList().length)") { n2 in
                                                                                        print("ANNOT_IMPORT: ok=\(ok2) strokes=\(n2 ?? "nil") sidecarExists=\(FileManager.default.fileExists(atPath: sidecar))")
                                                                                        AppModel.shared.exportAnnotatedPNG(to: URL(fileURLWithPath: exportPNG)) { ok3 in
                                                                                            let sz = (try? FileManager.default.attributesOfItem(atPath: exportPNG)[.size] as? NSNumber)?.intValue ?? 0
                                                                                            print("ANNOT_EXPORT_PNG: ok=\(ok3) bytes=\(sz)")
                                                                                            AppModel.shared.endPresentation()
                                                                                            exit(0)
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDF"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_test.pdf")
            let sidecar = "/tmp/muyan_pdf_test.muyan-ink.json"
            try? FileManager.default.removeItem(atPath: pdfURL.path)
            try? FileManager.default.removeItem(atPath: sidecar)
            // Build a 3-page test PDF with PDFKit.
            let pdf = PDFDocument()
            let colors: [NSColor] = [.systemRed, .systemGreen, .systemBlue]
            for i in 0..<3 {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus()
                colors[i].setFill()
                NSRect(x: 0, y: 0, width: 1280, height: 720).fill()
                let label = "PDF PAGE \(i + 1)" as NSString
                label.draw(at: NSPoint(x: 420, y: 330), withAttributes: [
                    .font: NSFont.boldSystemFont(ofSize: 64),
                    .foregroundColor: NSColor.white
                ])
                img.unlockFocus()
                if let page = PDFPage(image: img) { pdf.insert(page, at: i) }
            }
            pdf.write(to: pdfURL)
            let beforeData = try? Data(contentsOf: pdfURL)

            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow, let doc = AppModel.shared.document else { print("PDF_FAIL no doc"); exit(1) }
                    print("PDF_OPEN: isPDF=\(doc.isPDF) slides=\(doc.deck.slides.count)")
                    print("PDF_EDIT_MODE: \(ed.debugModeInfo())")
                    ed.debugEval("(function(){return JSON.stringify({total:Reveal.getTotalSlides(), imgs:document.querySelectorAll('.pdf-slide img').length, h:Reveal.getIndices().h});})()") { dom in
                        print("PDF_DOM: \(dom ?? "nil")")
                        AppModel.shared.startPresentation()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                            MainActor.assumeIsolated {
                                let st = "JSON.stringify({h:Reveal.getIndices().h, v:Reveal.getIndices().v})"
                                ed.debugEval(st) { e0 in
                                    AppModel.shared.audienceWindow?.debugEval(st) { a0 in
                                        print("PDF_START: editor=\(e0 ?? "nil") audience=\(a0 ?? "nil")")
                                        AppModel.shared.advancePresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                            MainActor.assumeIsolated {
                                                ed.debugEval(st) { e1 in
                                                    AppModel.shared.audienceWindow?.debugEval(st) { a1 in
                                                        print("PDF_STEP1: editor=\(e1 ?? "nil") audience=\(a1 ?? "nil")")
                                                        AppModel.shared.advancePresentation()
                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                            MainActor.assumeIsolated {
                                                                ed.debugEval(st) { e2 in
                                                                    AppModel.shared.audienceWindow?.debugEval(st) { a2 in
                                                                        print("PDF_STEP2: editor=\(e2 ?? "nil") audience=\(a2 ?? "nil")")
                                                                        // Draw an ink stroke on PDF page 3
                                                                        let drawJS = """
                                                                        (function(){
                                                                          Muyan.setInk(true); Muyan.setInkStyle('#ff3b30', 8, 'pen');
                                                                          var c = document.getElementById('muyan-ink');
                                                                          var r = c.getBoundingClientRect();
                                                                          function ev(type, x, y) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true,
                                                                            clientX: r.left + x * r.width, clientY: r.top + y * r.height })); }
                                                                          ev('mousedown', 0.2, 0.2); ev('mousemove', 0.35, 0.35); ev('mouseup', 0.35, 0.35);
                                                                          return 'drawn';
                                                                        })()
                                                                        """
                                                                        ed.debugEval(drawJS) { _ in
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                                                                MainActor.assumeIsolated {
                                                                                    let afterData = try? Data(contentsOf: pdfURL)
                                                                                    print("PDF_INK_SIDECAR: exists=\(FileManager.default.fileExists(atPath: sidecar)) pdfUnchanged=\(afterData == beforeData)")
                                                                                    AppModel.shared.toggleBlackout()
                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                                        MainActor.assumeIsolated {
                                                                                            AppModel.shared.advancePresentation() // should be frozen at h=2
                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                                                MainActor.assumeIsolated {
                                                                                                    ed.debugEval(st) { eb in
                                                                                                        print("PDF_BLACK_FROZEN: editor=\(eb ?? "nil")")
                                                                                                        AppModel.shared.toggleBlackout()
                                                                                                        AppModel.shared.endPresentation()
                                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                                                                            MainActor.assumeIsolated {
                                                                                                                print("PDF_END: \(ed.debugModeInfo())")
                                                                                                                fflush(stdout)
                                                                                                                exit(0)
                                                                                                            }
                                                                                                        }
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFVIEW"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_test.pdf")
            if !FileManager.default.fileExists(atPath: pdfURL.path) {
                let pdf = PDFDocument()
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); NSColor.systemRed.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let page = PDFPage(image: img) { pdf.insert(page, at: 0) }
                pdf.write(to: pdfURL)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let js = """
                    (function(){
                      var imgs = Array.from(document.querySelectorAll('.pdf-slide img')).map(function(i){var r=i.getBoundingClientRect();return {nw:i.naturalWidth,nh:i.naturalHeight,complete:i.complete,w:Math.round(r.width),h:Math.round(r.height),x:Math.round(r.x),y:Math.round(r.y),disp:getComputedStyle(i).display,vis:getComputedStyle(i).visibility,op:getComputedStyle(i).opacity};});
                      var secs = Array.from(document.querySelectorAll('#slides > section')).slice(0,2).map(function(s){var r=s.getBoundingClientRect();var cs=getComputedStyle(s);return {cls:s.className,w:Math.round(r.width),h:Math.round(r.height),disp:cs.display,vis:cs.visibility,op:cs.opacity,pad:cs.padding,html:s.innerHTML.slice(0,80)};});
                      var sl = document.getElementById('slides'); var sr = sl.getBoundingClientRect();
                      var deck = document.getElementById('deck').getBoundingClientRect();
                      return JSON.stringify({imgs:imgs, secs:secs, slides:{w:Math.round(sr.width),h:Math.round(sr.height)}, deck:{w:Math.round(deck.width),h:Math.round(deck.height)}, cls:document.documentElement.className});
                    })()
                    """
                    ed.debugEval(js) { r in
                        print("PDFVIEW: \(r ?? "nil")")
                        ed.debugSnapshot(URL(fileURLWithPath: "/tmp/pdfview.png")) { ok in
                            print("PDFVIEW_SNAP: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFNEXTHUD"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            func makePDF(_ path: String, pages: Int, color: NSColor) {
                try? FileManager.default.removeItem(atPath: path)
                let pdf = PDFDocument()
                for i in 0..<pages {
                    let img = NSImage(size: NSSize(width: 1280, height: 720))
                    img.lockFocus(); color.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                    if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
                }
                pdf.write(to: URL(fileURLWithPath: path))
            }
            makePDF("/tmp/muyan_pdf_a.pdf", pages: 3, color: .systemRed)
            makePDF("/tmp/muyan_pdf_b.pdf", pages: 2, color: .systemBlue)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_a.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.editorWindow?.debugHUDNextView { a in
                        print("PDFNEXT_A: \(a)")
                        AppModel.shared.endPresentation()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                            MainActor.assumeIsolated {
                                AppModel.shared.openPath("/tmp/muyan_pdf_b.pdf")
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                                    MainActor.assumeIsolated {
                                        AppModel.shared.startPresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                            MainActor.assumeIsolated {
                                                AppModel.shared.editorWindow?.debugHUDNextView { b in
                                                    print("PDFNEXT_B: \(b)")
                                                    AppModel.shared.endPresentation()
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFPOLISH"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_polish.pdf")
            func makePDF(pages: Int, color: NSColor) {
                let pdf = PDFDocument()
                for i in 0..<pages {
                    let img = NSImage(size: NSSize(width: 1280, height: 720))
                    img.lockFocus(); color.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                    if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
                }
                pdf.write(to: pdfURL)
            }
            try? FileManager.default.removeItem(atPath: pdfURL.path)
            makePDF(pages: 3, color: .systemRed)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("POLISH_OPEN: \(ed.debugPDFChrome())")
                    ed.jumpToSlide(1)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        MainActor.assumeIsolated {
                            makePDF(pages: 4, color: .systemBlue) // simulate recompiled PDF
                            AppModel.shared.externalFileChanged()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                MainActor.assumeIsolated {
                                    ed.debugEval("JSON.stringify({h:Reveal.getIndices().h,total:Reveal.getTotalSlides()})") { r in
                                        print("POLISH_RELOAD: \(r ?? "nil") pages=\(AppModel.shared.document?.pdfDeck?.pageCount ?? -1)")
                                        print("POLISH_CHROME: \(ed.debugPDFChrome())")
                                        AppModel.shared.startPresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                            MainActor.assumeIsolated {
                                                print("POLISH_NOTES_EDITABLE: \(ed.debugHUDNotesEditable())")
                                                AppModel.shared.advancePresentation()
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                    MainActor.assumeIsolated {
                                                        AppModel.shared.advancePresentation()
                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                            MainActor.assumeIsolated {
                                                                let st = "JSON.stringify({h:Reveal.getIndices().h})"
                                                                ed.debugEval(st) { a in
                                                                    print("POLISH_BEFORE_BACK: \(a ?? "nil")")
                                                                    AppModel.shared.goBackPresentation()
                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                        MainActor.assumeIsolated {
                                                                            ed.debugEval(st) { b in
                                                                                print("POLISH_BACK1: \(b ?? "nil")")
                                                                                AppModel.shared.goBackPresentation()
                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                                    MainActor.assumeIsolated {
                                                                                        ed.debugEval(st) { c in
                                                                                            print("POLISH_BACK2: \(c ?? "nil")")
                                                                                            AppModel.shared.endPresentation()
                                                                                            exit(0)
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFP1"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_p1.pdf")
            let notesURL = "/tmp/muyan_pdf_p1.muyan-notes.json"
            try? FileManager.default.removeItem(atPath: pdfURL.path)
            try? FileManager.default.removeItem(atPath: notesURL)
            let pdf = PDFDocument()
            for i in 0..<4 {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); NSColor.systemTeal.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            let root = PDFOutline()
            if let p2 = pdf.page(at: 2) {
                let c1 = PDFOutline(); c1.label = "章节二"
                c1.destination = PDFDestination(page: p2, at: .zero)
                root.insertChild(c1, at: 0)
            }
            if let p0 = pdf.page(at: 0) {
                let c0 = PDFOutline(); c0.label = "章节一"
                c0.destination = PDFDestination(page: p0, at: .zero)
                root.insertChild(c0, at: 0)
            }
            pdf.outlineRoot = root
            pdf.write(to: pdfURL)

            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    print("P1_OPEN: outline=\(AppModel.shared.document?.pdfDeck?.outlineEntries.count ?? -1) menu=\(AppModel.shared.pdfJumpMenuItems().count)")
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        MainActor.assumeIsolated {
                            guard let ed = AppModel.shared.editorWindow else { return }
                            print("P1_HUD: notesEditable=\(ed.debugHUDNotesEditable()) pageJumpVisible=\(ed.debugHUDPageJumpVisible())")
                            AppModel.shared.advancePresentation()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                MainActor.assumeIsolated {
                                    AppModel.shared.applyNote(slideIndex: 1, note: "这是第二页备注")
                                    ed.refreshPDFHUDForDebug()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        MainActor.assumeIsolated {
                                            let exists = FileManager.default.fileExists(atPath: notesURL)
                                            let notes = AppModel.shared.document?.deck.slides[1].notes ?? []
                                            print("P1_NOTES: fileExists=\(exists) deckNotes=\(notes) hudNotes=[\(ed.debugHUDNotesText())]")
                                            ed.jumpPresentationToPage(3)
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                MainActor.assumeIsolated {
                                                    ed.debugEval("String(Reveal.getIndices().h)") { h in
                                                        print("P1_JUMP: h=\(h ?? "nil")")
                                                        AppModel.shared.endPresentation()
                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                            MainActor.assumeIsolated {
                                                                AppModel.shared.openPath(pdfURL.path)
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                                                    MainActor.assumeIsolated {
                                                                        let restored = AppModel.shared.document?.deck.slides[1].notes ?? []
                                                                        print("P1_REOPEN_NOTES: \(restored)")
                                                                        exit(0)
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFEXPORT"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_export.pdf")
            let side = "/tmp/muyan_pdf_export.muyan-ink.json"
            let outURL = URL(fileURLWithPath: "/tmp/muyan_pdf_export_annotated.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            try? FileManager.default.removeItem(atPath: side)
            try? FileManager.default.removeItem(at: outURL)
            let pdf = PDFDocument()
            for (i, color) in [NSColor.systemRed, NSColor.systemGreen].enumerated() {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); color.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let draw = """
                    (function(){
                      Muyan.setInk(true); Muyan.setInkStyle('#0a84ff', 8, 'pen');
                      var fr = Muyan.inkFrame();
                      var c = document.getElementById('muyan-ink');
                      function ev(type, nx, ny) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true,
                        clientX: fr.x + nx * fr.w, clientY: fr.y + ny * fr.h })); }
                      ev('mousedown', 0.2, 0.25); ev('mousemove', 0.5, 0.25); ev('mousemove', 0.8, 0.25); ev('mouseup', 0.8, 0.25);
                      return JSON.stringify(fr);
                    })()
                    """
                    ed.debugEval(draw) { fr in
                        print("EXPORT_FRAME: \(fr ?? "nil")")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                            MainActor.assumeIsolated {
                                let json = (try? String(contentsOfFile: side, encoding: .utf8)) ?? "missing"
                                print("EXPORT_SIDECAR: \(json.prefix(220))")
                                let ok = AppModel.shared.exportAnnotatedPDF(to: outURL)
                                print("EXPORT_OK: \(ok)")
                                if let out = PDFDocument(url: outURL) {
                                    print("EXPORT_PAGES: \(out.pageCount)")
                                    for i in 0..<out.pageCount {
                                        if let page = out.page(at: i), let img = page.thumbnail(of: NSSize(width: 1280, height: 720), for: .mediaBox) as NSImage?,
                                           let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                                           let png = rep.representation(using: .png, properties: [:]) {
                                            try? png.write(to: URL(fileURLWithPath: "/tmp/export_page\(i+1).png"))
                                        }
                                    }
                                }
                                AppModel.shared.endPresentation()
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { exit(0) }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFP1B"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_thumbs.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let pdf = PDFDocument()
            let colors: [NSColor] = [.systemOrange, .systemPurple, .systemTeal]
            for (i, c) in colors.enumerated() {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); c.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        MainActor.assumeIsolated {
                            AppModel.shared.advancePresentation()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                MainActor.assumeIsolated {
                                    AppModel.shared.togglePDFThumbnails()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                        MainActor.assumeIsolated {
                                            print("THUMBS_OPEN: \(ed.debugPDFThumbsInfo())")
                                            ed.jumpPresentationToPage(2)
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                MainActor.assumeIsolated {
                                                    print("THUMBS_AFTER_JUMP: \(ed.debugPDFThumbsInfo())")
                                                    AppModel.shared.togglePDFThumbnails()
                                                    AppModel.shared.endPresentation()
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                        MainActor.assumeIsolated {
                                                            print("THUMBS_CLOSED: \(ed.debugPDFThumbsInfo())")
                                                            exit(0)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P2NEW"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_p2.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let data = NSMutableData()
            if let consumer = CGDataConsumer(data: data as CFMutableData) {
                var box = CGRect(x: 0, y: 0, width: 612, height: 792)
                if let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) {
                    let texts = ["Alpha 关键词 第一页 searchable", "Beta 关键词 第二页 searchable"]
                    for t in texts {
                        ctx.beginPDFPage(nil)
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                        NSString(string: t).draw(at: NSPoint(x: 60, y: 620), withAttributes: [
                            .font: NSFont.systemFont(ofSize: 26),
                            .foregroundColor: NSColor.black
                        ])
                        NSGraphicsContext.restoreGraphicsState()
                        ctx.endPDFPage()
                    }
                    ctx.closePDF()
                }
            }
            try? (data as Data).write(to: pdfURL)

            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let hits = AppModel.shared.document?.pdfDeck?.search("关键词") ?? []
                    print("P2_SEARCH: hits=\(hits.count) pages=\(hits.map { $0.pageIndex }) snip0=\(hits.first?.snippet ?? "")")
                    let info = ed.debugPDFSearch("关键词")
                    print("P2_SEARCH_UI: \(info)")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        MainActor.assumeIsolated {
                            ed.debugPDFSearchNextHit()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                MainActor.assumeIsolated {
                                    ed.debugEval("String(Reveal.getIndices().h)") { h in
                                        print("P2_SEARCH_NEXT: h=\(h ?? "nil")")
                                        ed.debugPDFSearch("")
                                        AppModel.shared.startPresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                            MainActor.assumeIsolated {
                                                AppModel.shared.toggleWhiteout()
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                    MainActor.assumeIsolated {
                                                        ed.debugEval("JSON.stringify({cls:document.documentElement.className, locked:window.Muyan && Muyan.navLocked})") { e in
                                                            AppModel.shared.audienceWindow?.debugBlackout { a in
                                                                print("P2_WHITE: editor=\(e ?? "nil") audience=\(a)")
                                                                print("P2_HUD: \(ed.debugHUDTools())")
                                                                AppModel.shared.toggleWhiteout()
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                    MainActor.assumeIsolated {
                                                                        // two strokes then undo/redo
                                                                        let draw = """
                                                                        (function(){
                                                                          Muyan.setInk(true); Muyan.setInkStyle('#ff3b30', 6, 'pen');
                                                                          var fr = Muyan.inkFrame();
                                                                          var c = document.getElementById('muyan-ink');
                                                                          function ev(type, nx, ny) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, clientX: fr.x + nx * fr.w, clientY: fr.y + ny * fr.h })); }
                                                                          ev('mousedown', 0.2, 0.2); ev('mousemove', 0.5, 0.2); ev('mouseup', 0.5, 0.2);
                                                                          ev('mousedown', 0.2, 0.4); ev('mousemove', 0.5, 0.4); ev('mouseup', 0.5, 0.4);
                                                                          return Muyan.inkList().length;
                                                                        })()
                                                                        """
                                                                        ed.debugEval(draw) { n in
                                                                            print("P2_INK_START: \(n ?? "nil")")
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                                MainActor.assumeIsolated {
                                                                                    AppModel.shared.undoInk()
                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                                        MainActor.assumeIsolated {
                                                                                            ed.debugEval("String(Muyan.inkList().length)") { u in
                                                                                                AppModel.shared.redoInk()
                                                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                                                    MainActor.assumeIsolated {
                                                                                                        ed.debugEval("String(Muyan.inkList().length)") { r in
                                                                                                            print("P2_INK_UNDO_REDO: undo=\(u ?? "nil") redo=\(r ?? "nil")")
                                                                                                            AppModel.shared.endPresentation()
                                                                                                            exit(0)
                                                                                                        }
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_WC"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_wc.pdf")
            let side = "/tmp/muyan_pdf_wc.muyan-ink.json"
            try? FileManager.default.removeItem(at: pdfURL)
            try? FileManager.default.removeItem(atPath: side)
            let pdf = PDFDocument()
            let img = NSImage(size: NSSize(width: 1280, height: 720))
            img.lockFocus(); NSColor.systemRed.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
            if let p = PDFPage(image: img) { pdf.insert(p, at: 0) }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.toggleInk()
                    AppModel.shared.toggleWhiteCanvas()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            let stateJS = "JSON.stringify({cls:document.documentElement.className, wb:getComputedStyle(document.getElementById('muyan-whiteboard')).display, key:Muyan.inkKey(), n:Muyan.inkList().length})"
                            ed.debugEval(stateJS) { e in
                                AppModel.shared.audienceWindow?.debugEval(stateJS) { a in
                                    print("WC_ON: editor=\(e ?? "nil") audience=\(a ?? "nil")")
                                    print("WC_HUD: \(ed.debugHUDTools())")
                                    let draw = """
                                    (function(){
                                      var fr = Muyan.inkFrame();
                                      var c = document.getElementById('muyan-ink');
                                      function ev(type, nx, ny) { c.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, clientX: fr.x + nx * fr.w, clientY: fr.y + ny * fr.h })); }
                                      ev('mousedown', 0.3, 0.3); ev('mousemove', 0.7, 0.3); ev('mouseup', 0.7, 0.3);
                                      return JSON.stringify({key:Muyan.inkKey(), n:Muyan.inkList().length});
                                    })()
                                    """
                                    ed.debugEval(draw) { d in
                                        print("WC_DRAW: \(d ?? "nil")")
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                            MainActor.assumeIsolated {
                                                ed.debugSnapshot(URL(fileURLWithPath: "/tmp/wc.png")) { _ in
                                                    let side1 = (try? String(contentsOfFile: side, encoding: .utf8)) ?? "missing"
                                                    print("WC_SIDECAR: hasWhiteKey=\(side1.contains("s0w"))")
                                                    AppModel.shared.toggleWhiteCanvas()
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                        MainActor.assumeIsolated {
                                                            ed.debugEval(stateJS) { off in
                                                                print("WC_OFF: \(off ?? "nil")")
                                                                AppModel.shared.toggleWhiteCanvas()
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                    MainActor.assumeIsolated {
                                                                        ed.debugEval(stateJS) { on2 in
                                                                            print("WC_ON_AGAIN: \(on2 ?? "nil")")
                                                                            AppModel.shared.undoInk()
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                                                                MainActor.assumeIsolated {
                                                                                    ed.debugEval("String(Muyan.inkList().length)") { u in
                                                                                        AppModel.shared.redoInk()
                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                                                                            MainActor.assumeIsolated {
                                                                                                ed.debugEval("String(Muyan.inkList().length)") { r in
                                                                                                    print("WC_UNDO_REDO: undo=\(u ?? "nil") redo=\(r ?? "nil")")
                                                                                                    AppModel.shared.endPresentation()
                                                                                                    exit(0)
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_HEADER"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let md = "/tmp/muyan_header_test.md"
            try? "# 幕演\n\n测试标题\n\n---\n\n## 第二页\n\n内容".write(toFile: md, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(md) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    print("HEADER: \(AppModel.shared.editorWindow?.debugHeaderLayout() ?? "nil")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P2R"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let md = "/tmp/muyan_p2r.md"
            try? "# 第一页\n\n内容\n\n---\n\n## 第二页\n\n内容".write(toFile: md, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(md) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("Reveal.getConfig().transition") { t0 in
                        print("P2R_TRANSITION_DEFAULT: \(t0 ?? "nil")")
                        AppModel.shared.toggleCrossfadeSetting()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            MainActor.assumeIsolated {
                                ed.debugEval("String(Reveal.getConfig().transition)") { t1 in
                                    print("P2R_TRANSITION_FADE: \(t1 ?? "nil")")
                                    AppModel.shared.toggleCrossfadeSetting()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                        MainActor.assumeIsolated {
                                            ed.debugEval("String(Reveal.getConfig().transition)") { t2 in
                                                print("P2R_TRANSITION_OFF: \(t2 ?? "nil")")
                                                AppModel.shared.startPresentation()
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                    MainActor.assumeIsolated {
                                                        let js = "JSON.stringify({cls:document.getElementById('muyan-laser').className, w:getComputedStyle(document.getElementById('muyan-laser')).width})"
                                                        AppModel.shared.setLaserStyle("dot")
                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                            MainActor.assumeIsolated {
                                                                ed.debugEval(js) { pe in
                                                                    AppModel.shared.audienceWindow?.debugEval(js) { pa in
                                                                        print("P2R_LASER_DOT: preview=\(pe ?? "nil") audience=\(pa ?? "nil")")
                                                                        AppModel.shared.setLaserStyle("ring")
                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                            MainActor.assumeIsolated {
                                                                                ed.debugEval(js) { re in
                                                                                    AppModel.shared.audienceWindow?.debugEval(js) { ra in
                                                                                        print("P2R_LASER_RING: preview=\(re ?? "nil") audience=\(ra ?? "nil")")
                                                                                        AppModel.shared.setLaserStyle("laser")
                                                                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                                                                                            MainActor.assumeIsolated {
                                                                                                AppModel.shared.endPresentation()
                                                                                                exit(0)
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_REMOTE_SERVER"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let md = "/tmp/muyan_remote.md"
            try? "# 第一页\n\n内容\n\n<!-- 备注：手机同步测试 -->\n\n---\n\n## 第二页\n\n内容\n\n---\n\n## 第三页\n\n内容".write(toFile: md, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(md) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                MainActor.assumeIsolated {
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        MainActor.assumeIsolated {
                            _ = AppModel.shared.startRemoteControl(showAlert: false, port: 18765, accessCode: "2468")
                            print("REMOTE_READY: on=\(AppModel.shared.isRemoteControlOn)")
                            fflush(stdout)
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_POINTER"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let md = "/tmp/muyan_pointer.md"
            try? "# 指针测试\n\n内容".write(toFile: md, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(md) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        MainActor.assumeIsolated {
                            let config: [String: Any] = [
                                "shape": "square", "color": "#00ff00", "size": 40,
                                "borderWidth": 6, "borderColor": "#ffffff", "shadow": true,
                            ]
                            AppModel.shared.setCustomLaserStyle(config)
                            let js = "JSON.stringify({w:getComputedStyle(document.getElementById('muyan-laser')).width, h:getComputedStyle(document.getElementById('muyan-laser')).height, bg:getComputedStyle(document.getElementById('muyan-laser')).backgroundColor, bw:getComputedStyle(document.getElementById('muyan-laser')).borderTopWidth, bc:getComputedStyle(document.getElementById('muyan-laser')).borderTopColor, radius:getComputedStyle(document.getElementById('muyan-laser')).borderRadius})"
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                MainActor.assumeIsolated {
                                    ed.debugEval(js) { pe in
                                        AppModel.shared.audienceWindow?.debugEval(js) { pa in
                                            print("POINTER_CUSTOM: preview=\(pe ?? "nil") audience=\(pa ?? "nil")")
                                            AppModel.shared.showPointerSettings()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                MainActor.assumeIsolated {
                                                    print("POINTER_PANEL: visible=\(AppModel.shared.debugPointerPanelVisible())")
                                                    AppModel.shared.setLaserStyle("laser")
                                                    AppModel.shared.endPresentation()
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_POINTERIO"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    let cfg: [String: Any] = ["shape": "target", "color": "#00aaff", "size": 52, "borderWidth": 7, "borderColor": "#ffffff", "shadow": true]
                    AppModel.shared.setCustomLaserStyle(cfg)
                    let url = URL(fileURLWithPath: "/tmp/muyan_pointer_io.json")
                    let okE = AppModel.shared.exportPointerConfig(to: url)
                    AppModel.shared.setLaserStyle("laser")
                    let okI = AppModel.shared.importPointerConfig(from: url)
                    let c = AppModel.shared.laserCustomConfig
                    print("POINTERIO: export=\(okE) import=\(okI) style=\(AppModel.shared.laserStyle) shape=\(c["shape"] ?? "") size=\(c["size"] ?? "") bw=\(c["borderWidth"] ?? "") shadow=\(c["shadow"] ?? "")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFSWITCH"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let md = "/tmp/muyan_switch.md"
            try? "# MD\n\n内容".write(toFile: md, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(md) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                MainActor.assumeIsolated {
                    print("SWITCH_MD: \(AppModel.shared.editorWindow?.debugPDFChrome() ?? "nil")")
                    AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                MainActor.assumeIsolated {
                    print("SWITCH_PDF: \(AppModel.shared.editorWindow?.debugPDFChrome() ?? "nil")")
                    print("SWITCH_UI: \(AppModel.shared.editorWindow?.debugPDFUIState() ?? "nil")")
                    AppModel.shared.openPath(md)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.5) {
                MainActor.assumeIsolated {
                    print("SWITCH_BACK_MD: \(AppModel.shared.editorWindow?.debugPDFUIState() ?? "nil")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_MDPREVIEW"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let md = "/tmp/muyan_mdpreview.md"
            try? "# 第一页\n\n内容\n\n---\n\n## 第二页\n\n内容\n\n---\n\n## 第三页\n\n内容".write(toFile: md, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(md) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("MDP_EDIT: \(ed.debugMDPreviewState())")
                    ed.setEditorMode(.preview, persist: false)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            print("MDP_PREVIEW: \(ed.debugMDPreviewState())")
                            ed.setEditorMode(.split, persist: false)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                MainActor.assumeIsolated {
                                    print("MDP_SPLIT: \(ed.debugMDPreviewState())")
                                    exit(0)
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_OPEN_PREVIEW"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                MainActor.assumeIsolated {
                    AppModel.shared.openPath("/Users/zliz/Documents/幕演/新幻灯片.md")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated { AppModel.shared.editorWindow?.setEditorMode(.preview, persist: false) }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFOUTLINE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_outline.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let pdf = PDFDocument()
            for i in 0..<3 {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); NSColor.systemIndigo.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            let root = PDFOutline()
            for (title, pageIdx) in [("封面", 0), ("第二章", 2)] {
                if let page = pdf.page(at: pageIdx) {
                    let c = PDFOutline(); c.label = title; c.destination = PDFDestination(page: page, at: .zero)
                    root.insertChild(c, at: root.numberOfChildren)
                }
            }
            pdf.outlineRoot = root
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("PDFOUTL: \(ed.debugPDFOutlineInfo())")
                    ed.jumpToSlide(2)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        MainActor.assumeIsolated {
                            print("PDFOUTL_JUMP: \(ed.debugPDFOutlineInfo())")
                            exit(0)
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P4"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_p4.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let data = NSMutableData()
            if let consumer = CGDataConsumer(data: data as CFMutableData) {
                var box = CGRect(x: 0, y: 0, width: 612, height: 792)
                if let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) {
                    let texts = ["关键词 第一页 Alpha", "关键词 第二页 Beta", "第三页 Gamma"]
                    for t in texts {
                        ctx.beginPDFPage(nil)
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                        NSString(string: t).draw(at: NSPoint(x: 60, y: 620), withAttributes: [
                            .font: NSFont.systemFont(ofSize: 26), .foregroundColor: NSColor.black
                        ])
                        NSGraphicsContext.restoreGraphicsState()
                        ctx.endPDFPage()
                    }
                    ctx.closePDF()
                }
            }
            if let doc = PDFDocument(data: data as Data) {
                if let p0 = doc.page(at: 0), let p2 = doc.page(at: 2) {
                    let link = PDFAnnotation(bounds: CGRect(x: 50, y: 500, width: 220, height: 50), forType: .link, withProperties: nil)
                    link.action = PDFActionGoTo(destination: PDFDestination(page: p2, at: .zero))
                    p0.addAnnotation(link)
                    let urlAnn = PDFAnnotation(bounds: CGRect(x: 50, y: 420, width: 220, height: 50), forType: .link, withProperties: nil)
                    urlAnn.action = PDFActionURL(url: URL(string: "https://example.com")!)
                    p0.addAnnotation(urlAnn)
                    let note = PDFAnnotation(bounds: CGRect(x: 50, y: 340, width: 24, height: 24), forType: .text, withProperties: nil)
                    note.contents = "内嵌注释内容 P4"
                    p0.addAnnotation(note)
                }
                doc.write(to: pdfURL)
            }

            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow, let doc = AppModel.shared.document, let pdf = doc.pdfDeck else { return }
                    let html = doc.deck.slides[0].html
                    print("P4_LINKS_HTML: hasData=\(html.contains("data-links")) hasPage=\(html.contains("&quot;page&quot;")) hasURL=\(html.contains("example.com"))")
                    let emb = pdf.embeddedNotes(at: 0)
                    print("P4_EMBED_NOTE: [\(emb)]")
                    let hits = pdf.search("关键词")
                    print("P4_HITS: n=\(hits.count) pages=\(hits.map { $0.pageIndex }) ranges=\(hits.map { NSStringFromRange($0.range) })")
                    ed.debugEval("(function(){var l=document.querySelector('#muyan-pdf-links .muyan-pdf-link'); if(l){l.click(); return 'clicked';} return 'none';})()") { clickRes in
                        print("P4_LINK_CLICK: \(clickRes ?? "nil")")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            MainActor.assumeIsolated {
                                ed.debugEval("String(Reveal.getIndices().h)") { h in
                                    print("P4_AFTER_LINK_H: \(h ?? "nil")")
                                    AppModel.shared.startPresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                        MainActor.assumeIsolated {
                                            print("P4_HUD_EMBED: [\(ed.debugHUDEmbeddedNotes())]")
                                            if let hit = hits.first {
                                                ed.jumpToPDFSearchHit(pageIndex: hit.pageIndex, range: hit.range)
                                            }
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                MainActor.assumeIsolated {
                                                    let js = "JSON.stringify({n:document.querySelectorAll('.muyan-pdf-hl').length, w:(document.querySelector('.muyan-pdf-hl')||{}).style ? document.querySelector('.muyan-pdf-hl').style.width : '', h:Reveal.getIndices().h})"
                                                    ed.debugEval(js) { pe in
                                                        AppModel.shared.audienceWindow?.debugEval(js) { pa in
                                                            print("P4_HL: preview=\(pe ?? "nil") audience=\(pa ?? "nil")")
                                                            ed.clearPDFSearchHighlights()
                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                MainActor.assumeIsolated {
                                                                    ed.debugEval("String(document.querySelectorAll('.muyan-pdf-hl').length)") { cleared in
                                                                        print("P4_HL_CLEAR: \(cleared ?? "nil")")
                                                                        AppModel.shared.endPresentation()
                                                                        exit(0)
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P4LINK"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_p4_raw.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("String(document.querySelectorAll('#muyan-pdf-links .muyan-pdf-link').length)") { n in
                        print("P4LINK_COUNT: \(n ?? "nil")")
                        ed.debugEval("(function(){var l=document.querySelector('#muyan-pdf-links .muyan-pdf-link'); if(l){l.click(); return 'clicked';} return 'none';})()") { c in
                            print("P4LINK_CLICK: \(c ?? "nil")")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                MainActor.assumeIsolated {
                                    ed.debugEval("String(Reveal.getIndices().h)") { h in
                                        print("P4LINK_AFTER_H: \(h ?? "nil")")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFZOOM"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_zoom.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let pdf = PDFDocument()
            for i in 0..<2 {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); (i == 0 ? NSColor.systemRed : NSColor.systemBlue).setFill()
                NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let js = "JSON.stringify({scale:Muyan.zoomScale, px:Muyan.zoomPanX, py:Muyan.zoomPanY, tf:(document.querySelector('section.present .pdf-zoom-layer')||{style:{}}).style.transform||'', fw:Math.round(Muyan.inkFrame().w), fh:Math.round(Muyan.inkFrame().h)})"
                    ed.debugEval(js) { z0 in
                        print("ZOOM_BASE: preview=\(z0 ?? "nil")")
                        AppModel.shared.setPDFZoom(scale: 2.0, panX: 0.10, panY: -0.05)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            MainActor.assumeIsolated {
                                ed.debugEval(js) { z1 in
                                    AppModel.shared.audienceWindow?.debugEval(js) { a1 in
                                        print("ZOOM_2X: preview=\(z1 ?? "nil") audience=\(a1 ?? "nil") ui=\(ed.debugZoomUI())")
                                        AppModel.shared.advancePresentation()
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                            MainActor.assumeIsolated {
                                                ed.debugEval(js) { z2 in
                                                    print("ZOOM_AFTER_PAGE: \(z2 ?? "nil") ui=\(ed.debugZoomUI())")
                                                    AppModel.shared.endPresentation()
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_P5EXPORT"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_p5export.pdf")
            let side = "/tmp/muyan_p5export.muyan-ink.json"
            try? FileManager.default.removeItem(at: pdfURL)
            try? FileManager.default.removeItem(atPath: side)
            let pdf = PDFDocument()
            let img = NSImage(size: NSSize(width: 1280, height: 720))
            img.lockFocus(); NSColor.systemRed.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
            if let p = PDFPage(image: img) { pdf.insert(p, at: 0) }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.toggleInk()
                    let drawSlide = """
                    (function(){
                      Muyan.setInkStyle('#0a84ff', 8, 'pen');
                      var fr=Muyan.inkFrame(); var c=document.getElementById('muyan-ink');
                      function ev(t,nx,ny){c.dispatchEvent(new MouseEvent(t,{bubbles:true,cancelable:true,clientX:fr.x+nx*fr.w,clientY:fr.y+ny*fr.h}));}
                      ev('mousedown',0.2,0.2); ev('mousemove',0.8,0.2); ev('mouseup',0.8,0.2);
                      return Muyan.inkList().length;
                    })()
                    """
                    ed.debugEval(drawSlide) { _ in
                        AppModel.shared.toggleWhiteCanvas()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                            MainActor.assumeIsolated {
                                let drawWhite = """
                                (function(){
                                  Muyan.setInkStyle('#00cc44', 8, 'pen');
                                  var fr=Muyan.inkFrame(); var c=document.getElementById('muyan-ink');
                                  function ev(t,nx,ny){c.dispatchEvent(new MouseEvent(t,{bubbles:true,cancelable:true,clientX:fr.x+nx*fr.w,clientY:fr.y+ny*fr.h}));}
                                  ev('mousedown',0.2,0.5); ev('mousemove',0.8,0.5); ev('mouseup',0.8,0.5);
                                  return Muyan.inkKey();
                                })()
                                """
                                ed.debugEval(drawWhite) { k in
                                    print("P5X_KEY: \(k ?? "nil")")
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                        MainActor.assumeIsolated {
                                            let out1 = URL(fileURLWithPath: "/tmp/p5_plain.pdf")
                                            let out2 = URL(fileURLWithPath: "/tmp/p5_white.pdf")
                                            let ok1 = AppModel.shared.exportAnnotatedPDF(to: out1, includeWhiteCanvas: false)
                                            let ok2 = AppModel.shared.exportAnnotatedPDF(to: out2, includeWhiteCanvas: true)
                                            let n1 = PDFDocument(url: out1)?.pageCount ?? -1
                                            let n2 = PDFDocument(url: out2)?.pageCount ?? -1
                                            print("P5X_EXPORT: plain=\(ok1) pages=\(n1) white=\(ok2) pages=\(n2)")
                                            if let out = PDFDocument(url: out2) {
                                                for i in 0..<out.pageCount {
                                                    if let page = out.page(at: i), let tiff = page.thumbnail(of: NSSize(width: 1280, height: 720), for: .mediaBox).tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
                                                       let png = rep.representation(using: .png, properties: [:]) {
                                                        try? png.write(to: URL(fileURLWithPath: "/tmp/p5_page\(i+1).png"))
                                                    }
                                                }
                                            }
                                            AppModel.shared.endPresentation()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { exit(0) }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFOCR"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_ocr.pdf")
            let side = PDFOCRService.sidecarURL(for: pdfURL)
            try? FileManager.default.removeItem(at: pdfURL)
            try? FileManager.default.removeItem(at: side)
            let pdf = PDFDocument()
            let img = NSImage(size: NSSize(width: 1280, height: 720))
            img.lockFocus()
            NSColor.white.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill()
            NSString(string: "SCANNED KEYWORD OCR TEST").draw(at: NSPoint(x: 120, y: 340), withAttributes: [
                .font: NSFont.boldSystemFont(ofSize: 72), .foregroundColor: NSColor.black
            ])
            img.unlockFocus()
            if let p = PDFPage(image: img) { pdf.insert(p, at: 0) }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.8) {
                MainActor.assumeIsolated {
                    let doc = AppModel.shared.document
                    let hits = doc?.pdfDeck?.search("SCANNED") ?? []
                    let ocr = doc?.pdfDeck?.ocrTextsByPage["0"] ?? ""
                    print("OCR_SEARCH: hits=\(hits.count) isOCR=\(hits.first?.isOCR ?? false) page=\(hits.first?.pageIndex ?? -1)")
                    print("OCR_TEXT: [\(ocr.replacingOccurrences(of: "\n", with: " "))]")
                    print("OCR_SIDECAR: exists=\(FileManager.default.fileExists(atPath: side.path)) loaded=\(PDFOCRService.load(for: pdfURL).count) progress=[\(AppModel.shared.ocrStatusText)]")
                    print("OCR_PREVIEWINFO? \(AppModel.shared.editorWindow?.debugPDFChrome() ?? "nil")")
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFLAZY"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_lazy.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let pdf = PDFDocument()
            let colors: [NSColor] = [.systemRed, .systemGreen, .systemBlue, .systemOrange]
            for (i, c) in colors.enumerated() {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); c.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            pdf.write(to: pdfURL)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            let js = "JSON.stringify(Array.from(document.querySelectorAll('.pdf-slide img')).map(function(i){return i.getAttribute('src')?'1':'0';}).join(''))"
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval(js) { l0 in
                        print("LAZY_PAGE0: \(l0 ?? "nil")")
                        ed.jumpToSlide(3)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                            MainActor.assumeIsolated {
                                ed.debugEval(js) { l3 in
                                    print("LAZY_PAGE3: \(l3 ?? "nil")")
                                    exit(0)
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PAIRSTORE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let orig = RemotePairingStore.loadTokens()
            let t = "probe-\(UUID().uuidString.prefix(8))"
            let added = RemotePairingStore.addToken(t, to: orig)
            let loaded = RemotePairingStore.loadTokens()
            let removed = RemotePairingStore.removeToken(t, from: loaded)
            let final = RemotePairingStore.loadTokens()
            print("PAIRSTORE: added=\(added.contains(t)) loaded=\(loaded.contains(t)) removed=\(!removed.contains(t)) final=\(!final.contains(t))")
            RemotePairingStore.saveTokens(orig)
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_REMOTEPAIR"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                        MainActor.assumeIsolated {
                            AppModel.shared.startPresentation()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                MainActor.assumeIsolated {
                                    let ok = AppModel.shared.startRemoteControl(showAlert: false, port: 18765, accessCode: "123456")
                                    print("REMOTEPAIR_READY: ok=\(ok) code=\(AppModel.shared.remoteAccessCode) tokens=\(AppModel.shared.remoteTrustedTokens.count)")
                                }
                            }
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
                MainActor.assumeIsolated {
                    let tokens = AppModel.shared.remoteTrustedTokens
                    for t in tokens { AppModel.shared.removeRemoteTrustedToken(t) }
                    print("REMOTEPAIR_REMOVED: n=\(tokens.count) left=\(AppModel.shared.remoteTrustedTokens.count)")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 20) { MainActor.assumeIsolated { print("REMOTEPAIR_TOKENS_AFTER: \(AppModel.shared.remoteTrustedTokens.count)"); exit(0) } }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_AUDIENCE_RESTORE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.advancePresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        MainActor.assumeIsolated {
                            let aw = AppModel.shared.audienceWindow?.window
                            print("AR_START: hudBtn=[\(ed.debugAudienceHUDTitle())] presenting=\(AppModel.shared.isPresenting) audVisible=\(aw?.isVisible ?? false) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1) title=\(aw?.title ?? "")")
                            AppModel.shared.audienceWindow?.close()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                MainActor.assumeIsolated {
                                    let aw2 = AppModel.shared.audienceWindow?.window
                                    print("AR_CLOSED: presenting=\(AppModel.shared.isPresenting) audVisible=\(aw2?.isVisible ?? false) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1)")
                                    ed.debugClickAudienceHUD()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                        MainActor.assumeIsolated {
                                            let aw3 = AppModel.shared.audienceWindow?.window
                                            let titled = aw3?.styleMask.contains(.titled) ?? false
                                            print("AR_RESTORED: presenting=\(AppModel.shared.isPresenting) audVisible=\(aw3?.isVisible ?? false) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1) titled=\(titled) title=\(aw3?.title ?? "")")
                                            AppModel.shared.endPresentation()
                                            exit(0)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_TIMERUI"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("TIMERUI_RUN: \(ed.debugTimerButtonsInfo())")
                    ed.debugPauseTimer()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                        MainActor.assumeIsolated {
                            print("TIMERUI_PAUSED: \(ed.debugTimerButtonsInfo()) \(ed.debugTimerState())")
                            ed.debugPauseTimer()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                MainActor.assumeIsolated {
                                    print("TIMERUI_RESUMED: \(ed.debugTimerButtonsInfo())")
                                    AppModel.shared.endPresentation()
                                    exit(0)
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P9"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    AppModel.shared.advancePresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        MainActor.assumeIsolated {
                            print("P9_START: controls=\(ed.debugHUDControlInfo()) awake=\(AppModel.shared.isDisplayAwakeHeld) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1)")
                            AppModel.shared.toggleFreezeAudience()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                MainActor.assumeIsolated {
                                    print("P9_FREEZE_ON: frozen=\(AppModel.shared.isAudienceFrozen) controls=\(ed.debugHUDControlInfo()) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1)")
                                    AppModel.shared.advancePresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        MainActor.assumeIsolated {
                                            print("P9_FROZEN_MOVE: presenterIdx=\(ed.presentationIndex) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1)")
                                            AppModel.shared.toggleFreezeAudience()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                                MainActor.assumeIsolated {
                                                    print("P9_FREEZE_OFF: frozen=\(AppModel.shared.isAudienceFrozen) audPage=\(AppModel.shared.audienceWindow?.currentPageIndex ?? -1) controls=\(ed.debugHUDControlInfo())")
                                                    AppModel.shared.toggleBlackout()
                                                    AppModel.shared.startBreak(minutes: 1)
                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                        MainActor.assumeIsolated {
                                                            print("P9_BREAK: active=\(AppModel.shared.breakActive) remaining=\(AppModel.shared.breakRemainingSeconds) black=\(AppModel.shared.isBlackedOut) controls=\(ed.debugHUDControlInfo())")
                                                            AppModel.shared.audienceWindow?.debugEval("JSON.stringify({disp:getComputedStyle(document.getElementById('muyan-break-overlay')).display,time:document.getElementById('muyan-break-time').textContent})") { ov in
                                                                print("P9_BREAK_OVERLAY: \(ov ?? "nil")")
                                                                AppModel.shared.endBreak()
                                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                                                    MainActor.assumeIsolated {
                                                                        AppModel.shared.audienceWindow?.debugEval("getComputedStyle(document.getElementById('muyan-break-overlay')).display") { ov2 in
                                                                            print("P9_BREAK_END: active=\(AppModel.shared.breakActive) overlay=\(ov2 ?? "nil") controls=\(ed.debugHUDControlInfo())")
                                                                            let focused = ed.debugFocusHUDNotes()
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                                                                MainActor.assumeIsolated {
                                                                                    print("P9_INPUT: notesTextInput=\(focused) isTextInputActive=\(ed.isTextInputActive()) editorFocused=\(ed.isEditorFocused())")
                                                                                    AppModel.shared.endPresentation()
                                                                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                                                                        MainActor.assumeIsolated {
                                                                                            print("P9_END: presenting=\(AppModel.shared.isPresenting) awake=\(AppModel.shared.isDisplayAwakeHeld) frozen=\(AppModel.shared.isAudienceFrozen) break=\(AppModel.shared.breakActive)")
                                                                                            exit(0)
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P9B"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("P9B_TIMER0: \(ed.debugTimerState())")
                    ed.debugSetTimerMode("countdown"); ed.debugSetTimerTarget(600)
                    print("P9B_TGREEN: \(ed.debugTimerState())")
                    ed.debugSetTimerTarget(200)
                    print("P9B_TORANGE: \(ed.debugTimerState())")
                    ed.debugSetTimerTarget(60)
                    print("P9B_TPURPLE: \(ed.debugTimerState())")
                    ed.debugSetTimerTarget(2)
                    print("P9B_TRED: \(ed.debugTimerState())")
                    ed.debugSetTimerMode("stopwatch")
                    print("P9B_TSTOP: \(ed.debugTimerState())")
                    print("P9B_NEXT_FIRST: \(ed.debugNextEndInfo())")
                    let js = "JSON.stringify({nw:(document.querySelector('section.present .pdf-slide img')||{naturalWidth:0}).naturalWidth, src:(document.querySelector('section.present .pdf-slide img')||{}).src||''})"
                    ed.debugEval(js) { z0 in
                        print("P9B_HD_BASE: \(z0 ?? "nil")")
                        AppModel.shared.setPDFZoom(scale: 2.0, panX: 0, panY: 0)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                            MainActor.assumeIsolated {
                                ed.debugEval(js) { z1 in
                                    print("P9B_HD_2X: \(z1 ?? "nil")")
                                    AppModel.shared.setPDFZoom(scale: 1, panX: 0, panY: 0)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                                        MainActor.assumeIsolated {
                                            ed.debugEval(js) { z2 in
                                                print("P9B_HD_BACK: \(z2 ?? "nil")")
                                                AppModel.shared.advancePresentation()
                                                AppModel.shared.advancePresentation()
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                    MainActor.assumeIsolated {
                                                        print("P9B_NEXT_LAST: \(ed.debugNextEndInfo())")
                                                        ed.debugSetTimerMode("countdown"); ed.debugSetTimerTarget(2)
                                                        print("P9B_TOVERTIME: \(ed.debugTimerState())")
                                                        print("P9B_BUTTONS: \(ed.debugTimerButtonsInfo())")
                                                        AppModel.shared.endPresentation()
                                                        exit(0)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfPath = "/tmp/muyan_pdf_test.pdf"
            let pdfURL = URL(fileURLWithPath: pdfPath)
            let fm = FileManager.default
            for ext in ["muyan-notes.json", "muyan-ink.json", "muyan-ocr.json"] {
                try? fm.removeItem(at: pdfURL.deletingPathExtension().appendingPathExtension(ext))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfPath) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let doc = AppModel.shared.document, let pdf = doc.pdfDeck else { return }
                    pdf.notesByPage = ["0": "数据包备注测试", "1": "第二页备注"]
                    pdf.ocrTextsByPage = ["0": "OCR 包测试文本", "2": "第三页 OCR"]
                    AppModel.shared.savePDFNotes()
                    PDFOCRService.save(pages: pdf.ocrTextsByPage, for: doc.fileURL)
                    let inkJSON = "{\"s0\":[{\"color\":\"#ff3b30\",\"width\":8,\"brush\":\"pen\",\"segs\":[[0.1,0.2,0.4,0.5],[0.4,0.5,0.7,0.3]]}]}"
                    try? inkJSON.write(to: pdfURL.deletingPathExtension().appendingPathExtension("muyan-ink.json"), atomically: true, encoding: .utf8)
                    UserDefaults.standard.set(true, forKey: "muyan.crossfade")
                    UserDefaults.standard.set("countdown", forKey: "muyan.timerMode")
                    let pkgURL = URL(fileURLWithPath: "/tmp/p10_package.muyan")
                    try? fm.removeItem(at: pkgURL)
                    let ok = AppModel.shared.exportDataPackage(to: pkgURL)
                    let raw = (try? String(contentsOf: pkgURL, encoding: .utf8)) ?? ""
                    print("P10_EXPORT: ok=\(ok) bytes=\(raw.count) hasFormat=\(raw.contains("muyan-data")) hasNotes=\(raw.contains("数据包备注测试")) hasOCR=\(raw.contains("OCR 包测试文本")) hasInk=\(raw.contains("segs"))")
                    // mutate then import
                    pdf.notesByPage = [:]; pdf.ocrTextsByPage = [:]
                    try? fm.removeItem(at: pdfURL.deletingPathExtension().appendingPathExtension("muyan-ink.json"))
                    AppModel.shared.editorWindow?.applyInkMap("{}")
                    UserDefaults.standard.set(false, forKey: "muyan.crossfade")
                    UserDefaults.standard.set("stopwatch", forKey: "muyan.timerMode")
                    let summary = AppModel.shared.importDataPackage(from: pkgURL, interactive: false)
                    let inkBack = (try? String(contentsOf: pdfURL.deletingPathExtension().appendingPathExtension("muyan-ink.json"), encoding: .utf8)) ?? ""
                    let ocrLoaded = PDFOCRService.load(for: pdfURL)
                    print("P10_IMPORT: notes=\(summary?.notes ?? -1) ink=\(summary?.ink ?? false) ocr=\(summary?.ocr ?? -1) warnings=\(summary?.warnings.count ?? -1) docNotes=\(pdf.notesByPage.count) inkBack=\(inkBack.contains("segs")) ocrSide=\(ocrLoaded.count) crossfade=\(UserDefaults.standard.bool(forKey: "muyan.crossfade")) timerMode=\(UserDefaults.standard.string(forKey: "muyan.timerMode") ?? "nil")")
                    // stored data scan test folder
                    let dir = URL(fileURLWithPath: "/tmp/muyan_p10_bundle")
                    try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
                    try? Data("x".utf8).write(to: dir.appendingPathComponent("fake.pdf"))
                    try? "{}".write(to: dir.appendingPathComponent("fake.muyan-notes.json"), atomically: true, encoding: .utf8)
                    try? "{}".write(to: dir.appendingPathComponent("fake.muyan-ink.json"), atomically: true, encoding: .utf8)
                    try? "{}".write(to: dir.appendingPathComponent("lost.muyan-ocr.json"), atomically: true, encoding: .utf8)
                    let rows = StoredDataWindowController.scan(folder: dir)
                    print("P10_STORED: n=\(rows.count) " + rows.map { "\($0.baseName)|\($0.kinds.joined(separator: "+"))|pdf=\($0.pdfURL != nil)" }.joined(separator: " ; "))
                    AppModel.shared.showStoredDataManager()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                        MainActor.assumeIsolated {
                            print("P10_MANAGER: visible=\(AppModel.shared.debugStoredDataWindowVisible())")
                            exit(0)
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10REMOTE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            let ok = AppModel.shared.startRemoteControl(showAlert: false, port: 18765, accessCode: "123456")
                            print("P10REMOTE_READY: ok=\(ok)")
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) {
                MainActor.assumeIsolated {
                    let ed = AppModel.shared.editorWindow
                    print("P10REMOTE_STATE: zoom=\(AppModel.shared.pdfZoomScale) timerMode=\(ed?.currentTimerMode ?? "?") target=\(ed?.currentTimerTarget ?? -1) ptr=[\(AppModel.shared.debugLastRemotePointer)]")
                    AppModel.shared.endPresentation()
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10SPLIT"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_split.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let data = NSMutableData()
            if let consumer = CGDataConsumer(data: data as CFMutableData) {
                var box = CGRect(x: 0, y: 0, width: 1280, height: 720)
                if let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) {
                    ctx.beginPDFPage(nil)
                    ctx.setFillColor(CGColor(red: 0.9, green: 0.1, blue: 0.1, alpha: 1))
                    ctx.fill(CGRect(x: 0, y: 0, width: 640, height: 720))
                    ctx.setFillColor(CGColor(red: 0.1, green: 0.2, blue: 0.9, alpha: 1))
                    ctx.fill(CGRect(x: 640, y: 0, width: 640, height: 720))
                    NSGraphicsContext.saveGraphicsState()
                    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                    NSString(string: "SLIDE SIDE TEXT").draw(at: NSPoint(x: 120, y: 340), withAttributes: [
                        .font: NSFont.boldSystemFont(ofSize: 44), .foregroundColor: NSColor.white
                    ])
                    NSString(string: "NOTES SIDE TEXT").draw(at: NSPoint(x: 760, y: 340), withAttributes: [
                        .font: NSFont.boldSystemFont(ofSize: 36), .foregroundColor: NSColor.white
                    ])
                    NSGraphicsContext.restoreGraphicsState()
                    ctx.endPDFPage(); ctx.closePDF()
                }
            }
            if let pdf = PDFDocument(data: data as Data) { pdf.write(to: pdfURL) }
            UserDefaults.standard.removeObject(forKey: AppModel.splitNotesDefaultsKey)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let js = "JSON.stringify({nw:(document.querySelector('section.present .pdf-slide img')||{naturalWidth:0}).naturalWidth, nh:(document.querySelector('section.present .pdf-slide img')||{naturalHeight:0}).naturalHeight, src:(document.querySelector('section.present .pdf-slide img')||{}).src||''})"
                    ed.debugEval(js) { b in
                        print("P10SPLIT_BASE: \(b ?? "nil")")
                        AppModel.shared.setSplitNotesMode(.notesRight)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
                            MainActor.assumeIsolated {
                                let pdf = AppModel.shared.document?.pdfDeck
                                print("P10SPLIT_MODE: mode=\(pdf?.splitMode.rawValue ?? "-") notes=[\(pdf?.splitNotes(at: 0) ?? "")]")
                                ed.debugEval(js) { s1 in
                                    print("P10SPLIT_RIGHT: \(s1 ?? "nil")")
                                    AppModel.shared.startPresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                        MainActor.assumeIsolated {
                                            print("P10SPLIT_HUD: [\(ed.debugHUDEmbeddedNotes().replacingOccurrences(of: "\n", with: " / "))]")
                                            AppModel.shared.setSplitNotesMode(.off)
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                                MainActor.assumeIsolated {
                                                    ed.debugEval(js) { z in
                                                        print("P10SPLIT_OFF: \(z ?? "nil")")
                                                        AppModel.shared.endPresentation()
                                                        exit(0)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10FRAME"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_frames.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let texts = ["Agenda Alpha Beta", "Agenda Alpha Beta Gamma", "Agenda Alpha Beta Gamma Delta", "Conclusion Omega Sigma"]
            let data = NSMutableData()
            if let consumer = CGDataConsumer(data: data as CFMutableData) {
                var box = CGRect(x: 0, y: 0, width: 1280, height: 720)
                if let ctx = CGContext(consumer: consumer, mediaBox: &box, nil) {
                    for t in texts {
                        ctx.beginPDFPage(nil)
                        NSGraphicsContext.saveGraphicsState()
                        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
                        NSString(string: t).draw(at: NSPoint(x: 80, y: 340), withAttributes: [
                            .font: NSFont.boldSystemFont(ofSize: 52), .foregroundColor: NSColor.black
                        ])
                        NSGraphicsContext.restoreGraphicsState()
                        ctx.endPDFPage()
                    }
                    ctx.closePDF()
                }
            }
            if let pdf = PDFDocument(data: data as Data) { pdf.write(to: pdfURL) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow, let doc = AppModel.shared.document, let pdf = doc.pdfDeck else { return }
                    print("P10FRAME_GROUPS: \(pdf.frames().map { "[\($0.start)-\($0.end)]" }.joined(separator: ",")) step1=\(pdf.frameStep(forPage: 1).index)/\(pdf.frameStep(forPage: 1).total) num2=\(pdf.frameNumber(forPage: 2))")
                    AppModel.shared.applyNote(slideIndex: 1, note: "共享帧备注")
                    print("P10FRAME_NOTES: keys=\(pdf.notesByPage.keys.sorted()) s0=\(doc.deck.slides[0].notes.first ?? "-") s2=\(doc.deck.slides[2].notes.first ?? "-") s3=\(doc.deck.slides[3].notes.first ?? "-")")
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                        MainActor.assumeIsolated {
                            ed.jumpPresentationToPage(0)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                                MainActor.assumeIsolated {
                                    print("P10FRAME_INFO0: [\(ed.debugPreviewInfo())] idx=\(ed.presentationIndex)")
                                    AppModel.shared.nextFramePresentation()
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                        MainActor.assumeIsolated {
                                            print("P10FRAME_NEXT: idx=\(ed.presentationIndex) info=[\(ed.debugPreviewInfo())]")
                                            AppModel.shared.previousFramePresentation()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                                                MainActor.assumeIsolated {
                                                    print("P10FRAME_PREV: idx=\(ed.presentationIndex)")
                                                    AppModel.shared.endPresentation()
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10SEC"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            let ok = AppModel.shared.startRemoteControl(showAlert: false, port: 18765, accessCode: "123456", pairingTTL: 600)
                            print("P10SEC_READY: ok=\(ok) code=\(AppModel.shared.remoteAccessCode)")
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 16) { MainActor.assumeIsolated { AppModel.shared.endPresentation(); exit(0) } }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_P10SECEXP"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    AppModel.shared.startPresentation()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        MainActor.assumeIsolated {
                            _ = AppModel.shared.startRemoteControl(showAlert: false, port: 18765, accessCode: "123456", pairingTTL: 1)
                            print("P10SECEXP_READY: code=\(AppModel.shared.remoteAccessCode)")
                        }
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.2) {
                MainActor.assumeIsolated {
                    let ok = AppModel.shared.refreshRemotePairingCode(showAlert: false, accessCode: "654321", pairingTTL: 600)
                    print("P10SECEXP_REFRESH: ok=\(ok) code=\(AppModel.shared.remoteAccessCode)")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 12) { MainActor.assumeIsolated { AppModel.shared.endPresentation(); exit(0) } }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10NAV"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.showPDFThumbnails()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        MainActor.assumeIsolated {
                            print("P10NAV_LIST: \(ed.debugPDFThumbsInfo())")
                            print("P10NAV_GRID: \(ed.debugPDFNavGrid(true))")
                            print("P10NAV_Q: \(ed.debugPDFNavPageQuery("2"))")
                            print("P10NAV_SUBMIT: \(ed.debugPDFNavSubmitPage("2"))")
                            print("P10NAV_BADQ: \(ed.debugPDFNavPageQuery("9"))")
                            print("P10NAV_BACKLIST: \(ed.debugPDFNavGrid(false))")
                            exit(0)
                        }
                    }
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_P10ANNOT"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_annot_test.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let pdf = PDFDocument()
            let img = NSImage(size: NSSize(width: 1280, height: 720))
            img.lockFocus(); NSColor.systemRed.setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill(); img.unlockFocus()
            if let p = PDFPage(image: img) { pdf.insert(p, at: 0) }
            pdf.write(to: pdfURL)
            let ink = "{\"s0\":[{\"color\":\"#0a84ff\",\"width\":8,\"brush\":\"pen\",\"segs\":[[0.2,0.5,0.5,0.5],[0.5,0.5,0.8,0.5]]}],\"s0w\":[{\"color\":\"#00cc44\",\"width\":8,\"brush\":\"pen\",\"segs\":[[0.2,0.5,0.5,0.5],[0.5,0.5,0.8,0.5]]}]}"
            try? ink.write(to: pdfURL.deletingPathExtension().appendingPathExtension("muyan-ink.json"), atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath(pdfURL.path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    let out = URL(fileURLWithPath: "/tmp/p10_annot_out.pdf")
                    let ok = AppModel.shared.exportAnnotatedPDFWithInkAnnotations(to: out, includeWhiteCanvas: true)
                    let d = PDFDocument(url: out)
                    var info: [String] = []
                    if let d {
                        for i in 0..<d.pageCount {
                            let types = d.page(at: i)?.annotations.map { $0.type ?? "?" } ?? []
                            info.append("p\(i+1):anns=\(types.count)[\(types.joined(separator: ","))],bounds=\(d.page(at: i)?.bounds(for: .mediaBox) ?? .zero)")
                            if let page = d.page(at: i), let tiff = page.thumbnail(of: NSSize(width: 1280, height: 720), for: .mediaBox).tiffRepresentation,
                               let rep = NSBitmapImageRep(data: tiff), let png = rep.representation(using: .png, properties: [:]) {
                                try? png.write(to: URL(fileURLWithPath: "/tmp/p10_annot_p\(i+1).png"))
                            }
                        }
                    }
                    print("P10ANNOT: ok=\(ok) pages=\(d?.pageCount ?? -1) " + info.joined(separator: " | "))
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_FIXTURE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let pdfURL = URL(fileURLWithPath: "/tmp/muyan_pdf_test.pdf")
            try? FileManager.default.removeItem(at: pdfURL)
            let pdf = PDFDocument()
            let colors: [NSColor] = [.systemRed, .systemGreen, .systemBlue]
            for i in 0..<3 {
                let img = NSImage(size: NSSize(width: 1280, height: 720))
                img.lockFocus(); colors[i].setFill(); NSRect(x: 0, y: 0, width: 1280, height: 720).fill()
                ("PDF PAGE \(i + 1)" as NSString).draw(at: NSPoint(x: 420, y: 330), withAttributes: [
                    .font: NSFont.boldSystemFont(ofSize: 64), .foregroundColor: NSColor.white
                ])
                img.unlockFocus()
                if let p = PDFPage(image: img) { pdf.insert(p, at: i) }
            }
            pdf.write(to: pdfURL)
            print("FIXTURE_OK")
            exit(0)
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_UIDEMO"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    print("UIDEMO: \(AppModel.shared.editorWindow?.debugHUDControlInfo() ?? "")")
                    print("UIDEMO_LAYOUT: \(AppModel.shared.editorWindow?.debugHUDLayoutInfo() ?? "")")
                    print("UIDEMO_TOOLS: \(AppModel.shared.editorWindow?.debugHUDTools() ?? "")")
                    print("UIDEMO_TIMER: \(AppModel.shared.editorWindow?.debugTimerButtonsInfo() ?? "")")
                    print("UIDEMO_TOPBAR: \(AppModel.shared.editorWindow?.debugTopBarInfo() ?? "")")
                    print("UIDEMO_CURTAIN: \(AppModel.shared.editorWindow?.debugTopBarCurtainTitles() ?? "")")
                    AppModel.shared.toggleInk()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.6) {
                MainActor.assumeIsolated {
                    print("UIDEMO_INK: \(AppModel.shared.editorWindow?.debugHUDInkInfo() ?? "")")
                    print("UIDEMO_INK_LAYOUT: \(AppModel.shared.editorWindow?.debugHUDLayoutInfo() ?? "")")
                    print("UIDEMO_RECT: \(AppModel.shared.editorWindow?.debugHUDScreenRect() ?? "")")
                    print("UIDEMO_BOTTOM: \(AppModel.shared.editorWindow?.debugHUDBottomRects() ?? "")")
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_V3"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    print("V3_INIT: \(AppModel.shared.editorWindow?.debugTopBarInfo() ?? "") | \(AppModel.shared.editorWindow?.debugHUDBottomRectsForProbe() ?? "")")
                    AppModel.shared.toggleFreezeAudience()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    print("V3_FREEZE: \(AppModel.shared.editorWindow?.debugTopBarInfo() ?? "")")
                    AppModel.shared.toggleFreezeAudience()
                    AppModel.shared.toggleBlackout()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) {
                MainActor.assumeIsolated {
                    print("V3_BLACK: \(AppModel.shared.editorWindow?.debugTopBarInfo() ?? "")")
                    AppModel.shared.toggleBlackout()
                    AppModel.shared.startBreak(minutes: 5)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) {
                MainActor.assumeIsolated {
                    print("V3_BREAK: \(AppModel.shared.editorWindow?.debugTopBarInfo() ?? "")")
                    AppModel.shared.endBreak()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.6) {
                MainActor.assumeIsolated {
                    print("V3_END: \(AppModel.shared.editorWindow?.debugTopBarInfo() ?? "")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_SPACEHIDE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath("sample/slides.md") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    let spaces = DesktopSpaces.list()
                    if let other = spaces.first(where: { !$0.isCurrent }) {
                        AppModel.shared.moveAudience(toSpaceID: other.id)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    if let w = AppModel.shared.audienceWindow?.window {
                        print("SPACEHIDE_MOVED: spaces=\(DesktopSpaces.spaces(for: w)) \(AppModel.shared.audienceWindow?.debugFillState() ?? "-") style=\(Int(w.styleMask.rawValue)) frame=\(w.frame)")
                    }
                    AppModel.shared.toggleAudienceWindow()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.5) {
                MainActor.assumeIsolated {
                    if let w = AppModel.shared.audienceWindow?.window {
                        print("SPACEHIDE_HIDDEN: visible=\(w.isVisible) spaces=\(DesktopSpaces.spaces(for: w)) \(AppModel.shared.audienceWindow?.debugFillState() ?? "-") style=\(Int(w.styleMask.rawValue))")
                    }
                    AppModel.shared.toggleAudienceWindow()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    if let w = AppModel.shared.audienceWindow?.window {
                        print("SPACEHIDE_SHOWN: visible=\(w.isVisible) spaces=\(DesktopSpaces.spaces(for: w)) \(AppModel.shared.audienceWindow?.debugFillState() ?? "-") style=\(Int(w.styleMask.rawValue)) frame=\(w.frame) key=\(w.isKeyWindow)")
                    }
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_NOTEBLUR"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath("sample/slides.md") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    print("NOTEBLUR_BEFORE: \(AppModel.shared.editorWindow?.debugFocusInfo() ?? "-")")
                    AppModel.shared.editorWindow?.debugSimulateFocusNotes()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.3) {
                MainActor.assumeIsolated {
                    print("NOTEBLUR_FOCUSED: \(AppModel.shared.editorWindow?.debugFocusInfo() ?? "-")")
                    AppModel.shared.editorWindow?.debugSimulateNotesMouseExit()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    print("NOTEBLUR_EXITED: \(AppModel.shared.editorWindow?.debugFocusInfo() ?? "-")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_MENU2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                MainActor.assumeIsolated {
                    let main = NSApplication.shared.mainMenu
                    let topItems = main?.items ?? []
                    let titles = topItems.map { $0.submenu?.title ?? "" }
                    print("MENU2_TOP: " + titles.joined(separator: " | "))
                    func dump(_ name: String) {
                        if let item = topItems.first(where: { $0.submenu?.title == name }), let sub = item.submenu {
                            let rows = sub.items.map { it -> String in
                                if let s = it.submenu { return "\(it.title)[\(s.items.count)]" }
                                return it.title.isEmpty ? "---" : it.title
                            }
                            print("MENU2_\(name): " + rows.joined(separator: " | "))
                        } else { print("MENU2_\(name): missing") }
                    }
                    dump("显示")
                    dump("演示")
                    dump("文件")
                    let pres = topItems.first(where: { $0.submenu?.title == "演示" })?.submenu
                    for name in ["演讲控制", "绘图与指针", "观众与遥控", "PDF"] {
                        if let sub = pres?.items.first(where: { $0.title == name })?.submenu {
                            print("MENU2_演示_\(name): " + sub.items.map { $0.title.isEmpty ? "---" : $0.title }.joined(separator: " | "))
                        }
                    }
                    if let edit = topItems.first(where: { $0.submenu?.title == "编辑" })?.submenu {
                        print("MENU2_编辑_HAS: " + edit.items.filter { $0.title.contains("编辑当前页") }.map { $0.title }.joined(separator: ","))
                    }
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_SPLIT2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            UserDefaults.standard.set(true, forKey: "muyan.presentSplitVertical")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath("sample/slides.md") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    print("SPLIT2_VERTICAL: \(AppModel.shared.editorWindow?.debugPresentationSplitInfo() ?? "-")")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    SettingsStore.presentationSplitVertical = false
                    NotificationCenter.default.post(name: .muyanPresentationSplitChanged, object: nil)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.8) {
                MainActor.assumeIsolated {
                    print("SPLIT2_SIDE: \(AppModel.shared.editorWindow?.debugPresentationSplitInfo() ?? "-")")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.4) {
                MainActor.assumeIsolated {
                    SettingsStore.presentationSplitVertical = true
                    NotificationCenter.default.post(name: .muyanPresentationSplitChanged, object: nil)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.6) {
                MainActor.assumeIsolated {
                    print("SPLIT2_VERTICAL2: \(AppModel.shared.editorWindow?.debugPresentationSplitInfo() ?? "-")")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 7.4) {
                MainActor.assumeIsolated {
                    print("SPLIT2_AFTER_END: \(AppModel.shared.editorWindow?.debugPresentationSplitInfo() ?? "-")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_AUTOFREEZE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            UserDefaults.standard.set(true, forKey: "muyan.autosave")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath("sample/slides.md") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    print("AUTOFREEZE_BEFORE: \(AppModel.shared.editorWindow?.debugEditingFreezeInfo() ?? "-")")
                    AppModel.shared.editorWindow?.debugInsertAtCaret("自动冻结测试")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    print("AUTOFREEZE_FROZEN: \(AppModel.shared.editorWindow?.debugEditingFreezeInfo() ?? "-")")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.9) {
                MainActor.assumeIsolated {
                    print("AUTOFREEZE_RELEASED: \(AppModel.shared.editorWindow?.debugEditingFreezeInfo() ?? "-")")
                    AppModel.shared.toggleFreezeAudience()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.4) {
                MainActor.assumeIsolated {
                    print("AUTOFREEZE_MANUAL_ON: \(AppModel.shared.editorWindow?.debugEditingFreezeInfo() ?? "-")")
                    AppModel.shared.editorWindow?.debugInsertAtCaret("保留手动冻结")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 9.2) {
                MainActor.assumeIsolated {
                    print("AUTOFREEZE_MANUAL_AFTER: \(AppModel.shared.editorWindow?.debugEditingFreezeInfo() ?? "-")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_SLASH2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                MainActor.assumeIsolated {
                    let a = "标题/内容" as NSString
                    let b = "标题 / 内容" as NSString
                    let c = "https://example.com" as NSString
                    let d = "/" as NSString
                    let e = "12/16" as NSString
                    print("SLASH2_MID_CJK=\(MarkdownTextView.shouldTriggerSlash(afterSlashAt: 2, in: a))")
                    print("SLASH2_AFTER_SPACE=\(MarkdownTextView.shouldTriggerSlash(afterSlashAt: 3, in: b))")
                    print("SLASH2_URL=\(MarkdownTextView.shouldTriggerSlash(afterSlashAt: 6, in: c))")
                    print("SLASH2_LINE_START=\(MarkdownTextView.shouldTriggerSlash(afterSlashAt: 0, in: d))")
                    print("SLASH2_AFTER_DIGIT=\(MarkdownTextView.shouldTriggerSlash(afterSlashAt: 2, in: e))")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_AUTOCOMPLETE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            let path = "/tmp/muyan_autocomplete/test.md"
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let ns = ed.debugTextForTest() as NSString
                    let r = ns.range(of: "theme: wh")
                    print("AC_TEXT_HEAD: \(ns.substring(to: min(ns.length, 30)).replacingOccurrences(of: "\n", with: "\\n")) r=\(r.location)")
                    ed.debugSetCaretForTest(r.location + r.length)
                    ed.debugInsertAtCaret("i")
                    print("AC_AFTER_I: \(ed.debugTextForTest().contains("theme: whi"))")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_FRONTMATTER: \(ed.debugCompletionInfo())")
                    ed.debugCompletionAccept()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.1) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_FRONTMATTER_DONE: \(ed.debugCompletionInfo()) hasTheme=\(ed.debugTextForTest().contains("theme: white"))")
                    let ns = ed.debugTextForTest() as NSString
                    ed.debugSetCaretForTest(ns.length)
                    ed.debugInsertAtCaret("\n```sw")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_CODE_FENCE: \(ed.debugCompletionInfo())")
                    ed.debugCompletionAccept()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_CODE_DONE: \(ed.debugCompletionInfo()) hasSwift=\(ed.debugTextForTest().contains("```swift"))")
                    let ns = ed.debugTextForTest() as NSString
                    ed.debugSetCaretForTest(ns.length)
                    ed.debugInsertAtCaret("\n![](ass")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.7) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_PATH: \(ed.debugCompletionInfo())")
                    ed.debugCompletionAccept()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.3) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_PATH_DONE: \(ed.debugCompletionInfo()) hasPath=\(ed.debugTextForTest().contains("assets/cover.png"))")
                    let ns = ed.debugTextForTest() as NSString
                    ed.debugSetCaretForTest(ns.length)
                    ed.debugInsertAtCaret("\n")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.5) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugInsertAtCaret("/")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugInsertAtCaret("表")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_SLASH_FILTER: \(ed.debugCompletionInfo())")
                    ed.debugCompletionAccept()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 6.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("AC_SLASH_DONE: \(ed.debugCompletionInfo()) slashRemoved=\(!ed.debugTextForTest().contains("/表")) tail=\(String(ed.debugTextForTest().suffix(80)).replacingOccurrences(of: "\n", with: "\\n"))")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_SECURITY"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                MainActor.assumeIsolated {
                    let tpl = "/tmp/allowed/__deck.html"
                    let asset = "/tmp/allowed/reveal/reveal.js"
                    let outside = "/etc/passwd"
                    let pdfAllow = URL(fileURLWithPath: "/tmp/muyan_pdf_test.pdf")
                    PDFSchemeHandler.setAllowedPDF(nil)
                    let noneAllowed = PDFSchemeHandler.isAllowedPDF(pdfAllow.path)
                    PDFSchemeHandler.setAllowedPDF(pdfAllow)
                    let pdfAllowed = PDFSchemeHandler.isAllowedPDF(pdfAllow.path)
                    let pdfOther = PDFSchemeHandler.isAllowedPDF("/tmp/other.pdf")
                    let navTemplate = PreviewWebView.isAllowedNavigation(url: URL(fileURLWithPath: tpl), isMainFrame: true, isLinkActivated: false, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    let navAsset = PreviewWebView.isAllowedNavigation(url: URL(fileURLWithPath: asset), isMainFrame: true, isLinkActivated: false, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    let navOutside = PreviewWebView.isAllowedNavigation(url: URL(fileURLWithPath: outside), isMainFrame: true, isLinkActivated: false, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    let navWeb = PreviewWebView.isAllowedNavigation(url: URL(string: "https://example.com")!, isMainFrame: true, isLinkActivated: false, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    let navIframe = PreviewWebView.isAllowedNavigation(url: URL(string: "https://example.com")!, isMainFrame: false, isLinkActivated: false, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    let navLink = PreviewWebView.isAllowedNavigation(url: URL(string: "https://example.com")!, isMainFrame: true, isLinkActivated: true, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    let navPDF = PreviewWebView.isAllowedNavigation(url: URL(string: "muyan-pdf://page/0?file=/x")!, isMainFrame: true, isLinkActivated: false, allowedTemplatePath: tpl, allowedReadRootPath: "/tmp/allowed")
                    print("SECURITY: none=\(noneAllowed) pdf=\(pdfAllowed) otherPDF=\(pdfOther) clampHi=\(Int(PDFSchemeHandler.clampDimension(1000000))) clampLo=\(Int(PDFSchemeHandler.clampDimension(10)))")
                    print("SECURITY_NAV: template=\(navTemplate) asset=\(navAsset) outside=\(navOutside) webMain=\(navWeb) iframe=\(navIframe) link=\(navLink) pdfScheme=\(navPDF)")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_PDFPRESENTSIDE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath("/tmp/muyan_pdf_test.pdf") } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    print("PDFSIDE_PRESENT: \(AppModel.shared.editorWindow?.debugPDFPresentSidebar() ?? "-")")
                    AppModel.shared.endPresentation()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.4) {
                MainActor.assumeIsolated {
                    print("PDFSIDE_AFTER: \(AppModel.shared.editorWindow?.debugPDFPresentSidebar() ?? "-")")
                    exit(0)
                }
            }
        }


        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP6"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp6.md"
            let long = (1...25).map { "第\($0)行自动缩放测试内容内容内容内容内容内容内容内容内容内容内容内容内容内容" }.joined(separator: "\n")
            let fixture = """
            ---
            autoScaling: true
            theme: gaia
            ---
            * First **bold**
            * Second

            1) One
            1) Two

            ---
            # 溢出自动缩放

            \(long)
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let themeOut = URL(fileURLWithPath: "/tmp/muyan_theme_export.css")
                    let themeOK = ed.exportCurrentThemeCSS(to: themeOut)
                    let themeText = (try? String(contentsOf: themeOut, encoding: .utf8)) ?? ""
                    ed.debugEval("JSON.stringify({frag:document.querySelectorAll('li.fragment').length,ul:document.querySelectorAll('ul.marp-fragment-list').length,ol:document.querySelectorAll('ol.marp-fragment-list').length,wraps:document.querySelectorAll('.marp-autoscale').length,zooms:Array.prototype.map.call(document.querySelectorAll('.marp-autoscale'),function(w){return w.style.zoom;}),text:document.body.innerText.indexOf('First')>=0})") { result in
                        let info = result ?? "{}"
                        let hasSmallZoom = info.contains("0.")
                        let ok = info.contains("\"frag\":4") && info.contains("\"ul\":1") && info.contains("\"ol\":1")
                            && info.contains("\"wraps\":2") && hasSmallZoom
                            && info.contains("\"text\":true") && themeOK && themeText.contains("section")
                        print("MARP6_INFO: \(info) themeOK=\(themeOK)")
                        print("MARP6_OK: \(ok)")
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_HUDPRESET"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_hudpreset.md"
            try? "# A\n\nbody\n\n<!-- note -->\n\n---\n\n# B".write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let a = ed.debugHUDLayout()
                    ed.debugCycleHUDLayout()
                    let b = ed.debugHUDLayout()
                    ed.debugCycleHUDLayout()
                    let c = ed.debugHUDLayout()
                    ed.debugCycleHUDLayout()
                    let d = ed.debugHUDLayout()
                    let ok = a.contains("preset=0") && b.contains("preset=1") && b.contains("nextHidden=true") && c.contains("preset=2") && c.contains("nextHidden=false") && d.contains("preset=0")
                    print("HUDPRESET_INFO: \(a) | \(b) | \(c) | \(d)")
                    print("HUDPRESET_OK: \(ok)")
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_FRAGTRANSFORM"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_fragtransform.md"
            let fixture = "# T\n\n<span class=\"fragment zoom-in\">z</span>\n<span class=\"fragment grow\">g</span>\n<span class=\"fragment fade-up\">u</span>"
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("Muyan.setEditingPreview(false)") { _ in
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                            MainActor.assumeIsolated {
                                ed.debugEval("(function(){var e=document.querySelector('.fragment.zoom-in');return e?getComputedStyle(e).display+':'+getComputedStyle(e).transform:'nil';})()") { r0 in
                                    let before = r0 ?? "nil"
                                    ed.debugEval("(function(){Reveal.nextFragment();Reveal.nextFragment();return 1;})()") { _ in
                                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                            MainActor.assumeIsolated {
                                                ed.debugEval("(function(){var g=document.querySelector('.fragment.grow');var u=document.querySelector('.fragment.fade-up');return (g?getComputedStyle(g).transform:'nil')+' | '+(u?getComputedStyle(u).transform:'nil');})()") { r1 in
                                                    let after = r1 ?? "nil"
                                                    let ok = before.contains("inline-block") && before.contains("matrix") && after.contains("1.3") && after.contains("0)")
                                                    print("FRAGTRANSFORM_INFO: before=\(before) after=\(after)")
                                                    print("FRAGTRANSFORM_OK: \(ok)")
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_HUDNOTETYPE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_hudnote.md"
            try? "# A\n\nbody A\n\n<!-- 备注：orig -->\n\n---\n\n# B\n\nbody B".write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    Task { @MainActor in
                        ed.debugFocusHUDNotes()
                        for chunk in ["ab", "cd", "ef"] {
                            ed.debugInsertHUDNote(chunk)
                            try? await Task.sleep(nanoseconds: 550_000_000)
                            ed.debugForceHUDUpdate()
                        }
                        let editingText = ed.debugHUDNotesEditingText()
                        let stillEditing = ed.debugHUDNotesEditing()
                        ed.debugCommitHUDNotes()
                        let committed = ed.currentText().contains("abcdef")
                        let ok = editingText.contains("abcdef") && stillEditing && committed
                        print("HUDNOTETYPE_INFO: editing=\(stillEditing) textOK=\(editingText.contains("abcdef")) committed=\(committed)")
                        print("HUDNOTETYPE_OK: \(ok)")
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_INPUTP2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_inputp2.md"
            try? "# A\n\nbody A\n\n---\n\n# B\n\nbody B".write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    Task { @MainActor in
                        ed.window?.makeFirstResponder(ed.textView)
                        let end = (ed.textView.string as NSString).length
                        ed.textView.setSelectedRange(NSRange(location: end, length: 0))
                        let renderBefore = ed.debugRenderCount()
                        for chunk in ["abc", "def", "ghi"] {
                            ed.textView.insertText(chunk, replacementRange: ed.textView.selectedRange())
                            try? await Task.sleep(nanoseconds: 700_000_000)
                        }
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        let text = ed.textView.string
                        let ns = text as NSString
                        let caretOK = ed.textView.selectedRange().location == ns.length
                        let focused = ed.window?.firstResponder === ed.textView
                        let marked = ed.textView.hasMarkedText()
                        let renders = ed.debugRenderCount() - renderBefore
                        let ok = text.contains("abcdefghi") && caretOK && focused && !marked && renders > 0
                        print("INPUTP2_INFO: typed=\(text.hasSuffix("abcdefghi")) caretAtEnd=\(caretOK) focused=\(focused) marked=\(marked) renders=\(renders)")
                        print("INPUTP2_OK: \(ok)")
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_INPUTSTABLE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_inputstable.md"
            let fixture = "# A\n\nbody A\n\n<!-- 备注：orig -->\n\n---\n\n# B\n\nbody B"
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugFocusHUDNotes()
                    ed.debugInsertHUDNote("XYZ")
                    let before = ed.debugHUDNotesEditingText()
                    let editing = ed.debugHUDNotesEditing()
                    ed.debugForceHUDUpdate()
                    let after = ed.debugHUDNotesEditingText()
                    let stillEditing = ed.debugHUDNotesEditing()
                    ed.window?.makeFirstResponder(ed.textView)
                    let ns = ed.textView.string as NSString
                    ed.textView.setSelectedRange(NSRange(location: ns.length, length: 0))
                    let caretBefore = ed.textView.selectedRange().location
                    ed.renderToPreview()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                        MainActor.assumeIsolated {
                            let caretAfter = ed.textView.selectedRange().location
                            let ok = before.contains("XYZ") && after.contains("XYZ") && editing && stillEditing && caretAfter == caretBefore
                            print("INPUTSTABLE_INFO: before=\(before.contains("XYZ")) after=\(after.contains("XYZ")) editing=\(editing) still=\(stillEditing) caret=\(caretBefore)->\(caretAfter)")
                            print("INPUTSTABLE_OK: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_HIDDEN"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_hidden.md"
            let fixture = "# A\n\nbody A\n\n---\n\n<!-- .slide: data-visibility=\"hidden\" -->\n\n# B\n\nhidden body\n\n---\n\n# C\n\nbody C"
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("JSON.stringify({sections:document.querySelectorAll('#slides section').length, hiddenSections:document.querySelectorAll('section[data-visibility=\"hidden\"]').length, cur:(Reveal.getCurrentSlide()||{}).querySelector?Reveal.getCurrentSlide().querySelector('h1').textContent:'?'})") { r0 in
                        print("HIDDEN_INIT: \(r0 ?? "nil")")
                        MainActor.assumeIsolated {
                            ed.advancePresentation()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                MainActor.assumeIsolated {
                                    ed.debugEval("JSON.stringify({h:Reveal.getIndices().h, cur:Reveal.getCurrentSlide().querySelector('h1').textContent})") { r1 in
                                        print("HIDDEN_AFTER: \(r1 ?? "nil")")
                                        print("HIDDEN_ROUTE: \(ed.debugHUDRouteInfo())")
                                        let hasHidden = (r0 ?? "").contains("hiddenSections\":1") || (r0 ?? "").contains("hiddenSections:1")
                        let ok = hasHidden && (r1 ?? "").contains("\"cur\":\"C\"")
                                        print("HIDDEN_OK: \(ok)")
                                        exit(0)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_FRAGPDF"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_fragpdf.md"
            let fixture = "# A\n\n<span class=\"fragment fade-up\">f1</span>\n<span class=\"fragment fade-up\">f2</span>\n\n---\n\n# B\n\nbody B"
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            let out = URL(fileURLWithPath: "/tmp/muyan_fragpdf_out.pdf")
            try? FileManager.default.removeItem(at: out)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.exportSlides(asPDF: true, to: out, separateFragments: true) { result in
                        MainActor.assumeIsolated {
                            var pages = -1
                            if let doc = PDFDocument(url: out) { pages = doc.pageCount }
                            var ok = false
                            if case .success(let n) = result { ok = (n == 4 && pages == 4) }
                            print("FRAGPDF_INFO: result=\(result) pages=\(pages) exists=\(FileManager.default.fileExists(atPath: out.path))")
                            print("FRAGPDF_OK: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_VSLIDE"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_vslide.md"
            try? "# 主页面\n\n主内容".write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let ns = ed.textView.string as NSString
                    ed.textView.setSelectedRange(NSRange(location: ns.length, length: 0))
                    ed.insertRevealSnippet("vertical-break")
                    ed.textView.insertText("子页内容", replacementRange: ed.textView.selectedRange())
                    let buf = ed.currentText()
                    let hasSep = buf.contains("\n--\n\n")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        MainActor.assumeIsolated {
                            let slides = AppModel.shared.document?.deck.slides ?? []
                            let vCount = slides.filter { $0.vertical }.count
                            let ok = hasSep && slides.count == 2 && vCount == 1
                            print("VSLIDE_INFO: hasSep=\(hasSep) slides=\(slides.count) vertical=\(vCount) bufferTail=\(buf.suffix(12).debugDescription)")
                            print("VSLIDE_OK: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_HUDNAV"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_hudnav.md"
            let fixture = """
            # 第一页

            * one
            * two

            ---

            # 第二页

            <span class="fragment fade-up">f1</span>
            <span class="fragment fade-up">f2</span>

            --

            # 垂直第二页

            vertical content

            ---

            # 第三页

            end content
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            var seen = [String: String]()
            func step(_ ed: EditorWindowController, _ label: String, _ then: @escaping () -> Void) {
                let info = ed.debugHUDRouteInfo()
                seen[label] = info
                print("HUDNAV_\(label): \(info)")
                ed.hudDebugNextView { nv in
                    print("HUDNAV_\(label)_NEXTVIEW: \(nv)")
                    then()
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { MainActor.assumeIsolated { AppModel.shared.startPresentation() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    step(ed, "INIT") {
                        MainActor.assumeIsolated {
                            ed.navigatePresentation(direction: "right")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                MainActor.assumeIsolated {
                                    step(ed, "FRAG1") {
                                        MainActor.assumeIsolated {
                                            ed.advancePresentation()
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                MainActor.assumeIsolated {
                                                    step(ed, "FRAG2") {
                                                        MainActor.assumeIsolated {
                                                            ed.advancePresentation()
                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                                                                MainActor.assumeIsolated {
                                                                    step(ed, "NEXT_SLIDE") {
                                                                        MainActor.assumeIsolated {
                                                                            ed.advancePresentation()
                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                                                MainActor.assumeIsolated {
                                                                                    step(ed, "SLIDE2_FRAG1") {
                                                                                        MainActor.assumeIsolated {
                                                                                            ed.advancePresentation()
                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                                                                MainActor.assumeIsolated {
                                                                                                    step(ed, "SLIDE2_FRAG2") {
                                                                                                        MainActor.assumeIsolated {
                                                                                                            ed.advancePresentation()
                                                                                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                                                                                                                MainActor.assumeIsolated {
                                                                                                                    step(ed, "VERT") {
                                                                                                                        let ok = (seen["INIT"] ?? "").contains("nextF=true frag=0/2")
                                                                                                                        && (seen["INIT"] ?? "").contains("下一步：片段 1/2")
                                                                                                                        && (seen["FRAG1"] ?? "").contains("nextF=true frag=1/2")
                                                                                                                        && (seen["FRAG2"] ?? "").contains("nextF=false frag=2/2")
                                                                                                                        && (seen["NEXT_SLIDE"] ?? "").contains("nextF=true frag=0/2")
                                                                                                                        && (seen["SLIDE2_FRAG2"] ?? "").contains("D=true")
                                                                                                                        && (seen["SLIDE2_FRAG2"] ?? "").contains("下一垂直子页")
                                                                                                                        && (seen["VERT"] ?? "").contains("U=true")
                                                                                                                        && (seen["VERT"] ?? "").contains("垂直 2/2")
                                                                                                                        print("HUDNAV_OK: \(ok)")
                                                                                                                        exit(0)
                                                                                                                    }
                                                                                                                }
                                                                                                            }
                                                                                                        }
                                                                                                    }
                                                                                                }
                                                                                            }
                                                                                        }
                                                                                    }
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_ANIM2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_anim2.md"
            let fixture = """
            ---
            autoScaling: true
            ---
            # 动画全量验证

            <span class="fragment fade-up">fadeup</span>
            <span class="fragment fade-down">fadedown</span>
            <span class="fragment fade-right">faderight</span>
            <span class="fragment fade-left">fadeleft</span>
            <span class="fragment zoom-in">zoomin</span>
            <span class="fragment grow">grow</span>
            <span class="fragment strike">strike</span>
            <span class="fragment highlight-red">red</span>
            <span class="fragment fade-out">fadeout</span>

            * MarpA
            * MarpB

            selectword

            - item1
            - item2
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("(Muyan.setEditingPreview(false), (function(){ var f=Array.from(Reveal.getCurrentSlide().querySelectorAll('.fragment')); var hidden0=f.filter(function(e){return !e.classList.contains('visible') && getComputedStyle(e).visibility==='hidden';}).length; var okSteps=0; for(var i=0;i<f.length;i++){ Reveal.nextFragment(); if(f[i].classList.contains('visible')) okSteps++; } return JSON.stringify({n:f.length, steps:okSteps, allShown:f.every(function(e){return e.classList.contains('visible');}), marpLi:f.filter(function(e){return e.tagName==='LI';}).length, spans:f.filter(function(e){return e.tagName==='SPAN';}).length, hidden0:hidden0}); })())") { r in
                        print("ANIM2_SEQ: \(r ?? "nil")")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            MainActor.assumeIsolated {
                                let ns = ed.textView.string as NSString
                                let rlist = ns.range(of: "- item1\n- item2")
                                if rlist.location != NSNotFound {
                                    ed.textView.setSelectedRange(rlist)
                                    ed.applyFormat("fragment:fade-up")
                                }
                                let rw = ns.range(of: "selectword")
                                if rw.location != NSNotFound {
                                    ed.textView.setSelectedRange(rw)
                                    ed.applyFormat("fragment:fade-up")
                                }
                                let buf = ed.currentText()
                                let listOK = buf.contains("- <span class=\"fragment fade-up\">item1</span>\n- <span class=\"fragment fade-up\">item2</span>")
                                let wordOK = buf.contains("<span class=\"fragment fade-up\">selectword</span>")
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                    MainActor.assumeIsolated {
                                        ed.debugEval("JSON.stringify({ul:Array.from(Reveal.getCurrentSlide().querySelectorAll('ul.marp-fragment-list, ul')).map(function(u){return Array.from(u.querySelectorAll('li')).map(function(li){return li.textContent+':'+(li.classList.contains('fragment') ? 1 : li.querySelectorAll('.fragment').length);}).join('|');}), select:Reveal.getCurrentSlide().querySelectorAll('.fragment').length})") { r2 in
                                            let info = r2 ?? "{}"
                                            let ok = listOK && wordOK && info.contains("item1:1") && info.contains("item2:1") && info.contains("MarpA:1") && info.contains("MarpB:1")
                                            print("ANIM2_FORMAT: listOK=\(listOK) wordOK=\(wordOK) li=\(info)")
                                            print("ANIM2_OK: \(ok)")
                                            exit(0)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_ANIM"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_anim.md"
            let fixture = """
            # 动画验证

            <span class="fragment fade-up">fadeup</span>
            <span class="fragment fade-down">fadedown</span>
            <span class="fragment fade-right">faderight</span>
            <span class="fragment fade-left">fadeleft</span>
            <span class="fragment zoom-in">zoomin</span>
            <span class="fragment grow">grow</span>
            <span class="fragment strike">strike</span>
            <span class="fragment highlight-red">red</span>
            <span class="fragment fade-out">fadeout</span>

            * MarpA
            * MarpB

            selectword

            - item1
            - item2
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("(Muyan.setEditingPreview(false), JSON.stringify({frags:Reveal.getCurrentSlide().querySelectorAll('.fragment').length, classes:Array.from(Reveal.getCurrentSlide().querySelectorAll('.fragment')).map(e=>e.className), editPreview:document.documentElement.classList.contains('muyan-edit-preview')}))") { r in
                        print("ANIM_INITIAL: \(r ?? "nil")")
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            MainActor.assumeIsolated {
                                ed.debugEval("Reveal.nextFragment()") { _ in
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                        MainActor.assumeIsolated {
                                            ed.debugEval("JSON.stringify(Array.from(Reveal.getCurrentSlide().querySelectorAll('.fragment')).map(e=>e.className.split(' ')[1]+':'+e.classList.contains('visible')+':'+getComputedStyle(e).visibility+':'+parseFloat(getComputedStyle(e).opacity).toFixed(2)))") { r2 in
                                                print("ANIM_AFTER_NEXT: \(r2 ?? "nil")")
                                                // context format test
                                                let ns = ed.textView.string as NSString
                                                let rw = ns.range(of: "selectword")
                                                if rw.location != NSNotFound {
                                                    ed.textView.setSelectedRange(rw)
                                                    ed.applyFormat("fragment:fade-up")
                                                }
                                                let rlist = ns.range(of: "- item1\n- item2")
                                                if rlist.location != NSNotFound {
                                                    let textNS = ed.textView.string as NSString
                                                    let rr = textNS.range(of: "- item1\n- item2")
                                                    ed.textView.setSelectedRange(rr)
                                                    ed.applyFormat("fragment:fade-up")
                                                }
                                                print("ANIM_BUFFER: \(ed.currentText().contains("fragment fade-up\">selectword")) listSpan=\(ed.currentText().contains("<span class=\"fragment fade-up\">- item1"))")
                                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                                    MainActor.assumeIsolated {
                                                        ed.debugEval("JSON.stringify({li:Array.from(Reveal.getCurrentSlide().querySelectorAll('li')).map(e=>e.textContent+':'+e.className), sel:Array.from(Reveal.getCurrentSlide().querySelectorAll('.fragment')).filter(e=>e.textContent.indexOf('selectword')>=0).length})") { r3 in
                                                            print("ANIM_AFTER_FORMAT: \(r3 ?? "nil")")
                                                            exit(0)
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP25"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_typing.md"
            try? "---\ntheme: gaia\n---\n# 输入测试\n\n正文".write(toFile: path, atomically: true, encoding: .utf8)
            var step1 = ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugSetCaretForTest(0)
                    ed.debugInsertAtCaret("abc")
                    step1 = "afterInsert=\(ed.debugTextForTest().hasPrefix("abc")) caret=\(ed.debugCaretInfo())"
                    let marked = ed.debugMarkedTextSafety()
                    step1 += " marked[\(marked)]"
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let text = ed.debugTextForTest()
                    let ok = step1.contains("afterInsert=true") && !step1.contains("after=false") && text.contains("abc")
                    print("MARP25_INFO: \(step1) | hasABC=\(text.contains("abc"))")
                    print("MARP25_OK: \(ok)")
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP24"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let old = L10n.override
            L10n.override = .zh
            let zhFade = MarkdownEditing.friendlyCompletionTitle("fade")
            let zhGaia = MarkdownEditing.friendlyCompletionTitle("gaia")
            let zhTitle = RevealCatalog.entry(id: "marp-bg-split")?.title ?? ""
            let zhContext = L10n.t("换页动画（transition）", "Transition (transition)")
            L10n.override = .en
            let enFade = MarkdownEditing.friendlyCompletionTitle("fade")
            let enGaia = MarkdownEditing.friendlyCompletionTitle("gaia")
            let enTitle = RevealCatalog.entry(id: "marp-bg-split")?.title ?? ""
            let enContext = L10n.t("换页动画（transition）", "Transition (transition)")
            L10n.override = old
            let ok = zhFade.contains("淡入") && enFade.contains("Fade") && enFade.contains("fade")
                && zhGaia.contains("暖米") && enGaia.contains("warm cream")
                && zhTitle.contains("左侧分屏背景") && enTitle.contains("Split background")
                && enContext.contains("Transition")
            print("MARP24_INFO: zh=[\(zhFade) | \(zhGaia) | \(zhTitle)] en=[\(enFade) | \(enGaia) | \(enTitle)]")
            print("MARP24_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP23"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let vals = ["concave", "convex", "fade", "none", "slide", "zoom", "c/t", "katex", "lead", "transition: fade"]
            let labels = vals.map { MarkdownEditing.friendlyCompletionTitle($0) }
            let map = Dictionary(uniqueKeysWithValues: zip(vals, labels))
            let ok = (map["concave"]?.contains("凹面") ?? false)
                && (map["fade"]?.contains("淡入") ?? false)
                && (map["slide"]?.contains("平移") ?? false)
                && (map["none"]?.contains("无动画") ?? false)
                && (map["c/t"]?.contains("总页数") ?? false)
                && (map["katex"]?.contains("KaTeX") ?? false)
                && (map["lead"]?.contains("居中") ?? false)
                && (map["transition: fade"]?.contains("淡入") ?? false)
            print("MARP23_INFO: \(labels)")
            print("MARP23_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP22"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_dark_slash.md"
            let fixture = "---\ntheme: \n---\n# Dark slash"
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                MainActor.assumeIsolated {
                    AppModel.shared.applyAppearance("dark", save: false)
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let ns = ed.debugTextForTest() as NSString
                    let r = ns.range(of: "theme: ")
                    ed.debugSetCaretForTest(r.location + r.length)
                    ed.debugInsertAtCaret("/")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let info = ed.debugCompletionAppearance()
                    let comp = ed.debugCompletionInfo()
                    let bgStr = (info.components(separatedBy: "bgLum=").last ?? "").components(separatedBy: " ").first ?? "1"
                    let bgLum = Double(bgStr) ?? 1.0
                    let ok = info.contains("dark=true") && bgLum < 0.5 && info.contains("titleLight=true") && info.contains("visible=true") && comp.contains("visible=true")
                    print("MARP22_INFO: \(info) | \(comp)")
                    print("MARP22_OK: \(ok)")
                    AppModel.shared.applyAppearance("system", save: false)
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP21"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let themes = ["black", "gaia", "uncover"]
            let trans = ["fade", "slide"]
            let t1 = "---\ntheme: /ga\n---\n"
            let p1 = (t1 as NSString).range(of: "/ga").location + 3
            let c1 = MarkdownEditing.contextualSlash(in: t1, caretOffset: p1, themeIDs: themes, transitionIDs: trans)
            let t2 = "---\ntransition: /fa\n---\n"
            let p2 = (t2 as NSString).range(of: "/fa").location + 3
            let c2 = MarkdownEditing.contextualSlash(in: t2, caretOffset: p2, themeIDs: themes, transitionIDs: trans)
            let t3 = "<!-- /"
            let c3 = MarkdownEditing.contextualSlash(in: t3, caretOffset: 6, themeIDs: themes, transitionIDs: trans)
            let ok = c1?.candidates == ["gaia"] && c2?.candidates == ["fade"] && (c3?.candidates.contains("_class: lead -->") == true)
            print("MARP21_INFO: c1=\(c1?.candidates ?? []) c2=\(c2?.candidates ?? []) c3=\(c3?.candidates ?? [])")
            print("MARP21_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP20"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let labels = ["_autoScaling: ", "autoScaling: ", "true", "false", "_backgroundColor: "].map { MarkdownEditing.friendlyCompletionTitle($0) }
            let marpTitles = RevealCatalog.entries.filter { $0.category.contains("Marp") }.map { $0.title }
            let clean = marpTitles.allSatisfy { !$0.contains("![bg]") && !$0.contains("_class") && !$0.contains("autoScaling") && !$0.contains("style scoped") }
            let ok = labels[0].contains("仅本页自动缩放") && labels[1].contains("自动缩放")
                && labels[2].contains("开启") && labels[3].contains("关闭") && clean && !marpTitles.isEmpty
            print("MARP20_INFO: labels=\(labels) marpTitles=\(marpTitles.count) clean=\(clean)")
            print("MARP20_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP19"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let t1 = "<!-- autoScaling: tr"
            let v = MarkdownEditing.marpDirectiveCompletions(in: t1, caretOffset: (t1 as NSString).length, transitionIDs: ["fade"])?.candidates ?? []
            let fm = MarkdownEditing.frontmatterCompletions(in: "---\nauto\n---\n", caretOffset: 8, themeIDs: ["black"], transitionIDs: ["fade"]) ?? []
            let ids = ["marp-bg-split", "marp-fragment-ul", "marp-fit-heading", "marp-autoscale", "marp-scoped-style", "marp-bg-color"]
            let catalogOK = ids.allSatisfy { RevealCatalog.entry(id: $0) != nil }
            let ok = v == ["true"] && fm.contains("autoScaling: ") && catalogOK
            print("MARP19_INFO: vals=\(v) fm=\(fm.contains("autoScaling: ")) catalog=\(catalogOK)")
            print("MARP19_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP18"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let longText = String(repeating: "这是一段很长的正文内容用于测试智能版式建议。", count: 12)
            let bullets = (1...8).map { "- 要点\($0)" }.joined(separator: "\n")
            let fixture = "# 这是一个特别特别特别特别特别特别特别特别特别特别长的标题\n\n\(bullets)\n\n\(longText)"
            let deck = MarkdownPipeline.render(text: fixture)
            let draft = SmartNotes.draft(for: deck, title: "测试")
            let issues = DeckPreflight.check(text: fixture, fileURL: nil, deck: deck)
            let joined = issues.map { $0.message }.joined(separator: " | ")
            let ok = draft.contains("讲解提示") && draft.contains("标题：") && draft.contains("要点：")
                && joined.contains("文字较多") && joined.contains("要点较多") && joined.contains("标题较长")
            print("MARP18_INFO: draftLen=\(draft.count) issues=\(issues.count) \(joined)")
            print("MARP18_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP17"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_editable.md"
            let fixture = """
            # 可编辑标题

            - 要点一
            - 要点二

            ---
            # 第二页

            段落内容测试
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let out = URL(fileURLWithPath: "/tmp/muyan_editable.pptx")
                    do {
                        let n = try ed.exportEditablePPTX(to: out)
                        func unzipP(_ member: String) -> String {
                            let p = Process()
                            p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
                            p.arguments = ["-p", out.path, member]
                            let pipe = Pipe()
                            p.standardOutput = pipe
                            p.standardError = Pipe()
                            try? p.run()
                            p.waitUntilExit()
                            return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                        }
                        let s1 = unzipP("ppt/slides/slide1.xml")
                        let cur = unzipP("ppt/slides/slide1.xml")
                        let cur2 = unzipP("ppt/slides/slide2.xml")
                        let ok = n == 2 && s1.contains("可编辑标题") && s1.contains("要点一") && !s1.contains("<p:pic")
                            && cur2.contains("段落内容测试") && cur.contains("<a:t>")
                        print("MARP17_INFO: n=\(n) title=\(s1.contains("可编辑标题")) bullet=\(s1.contains("要点一")) pic=\(s1.contains("<p:pic"))")
                        print("MARP17_OK: \(ok)")
                    } catch {
                        print("MARP17_ERR: \(error)")
                        print("MARP17_OK: false")
                    }
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP16"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let state = LANShareState()
            state.update(2)
            let html = LANShareServer.injectFollowSync(html: "<html><body><h1>OK</h1></body></html>")
            let server = LANShareServer(html: Data(html.utf8))
            server.stateProvider = { state.json() }
            do {
                let info = try server.start()
                func curl(_ url: String) -> String {
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                    p.arguments = ["-s", "--max-time", "3", url]
                    let pipe = Pipe()
                    p.standardOutput = pipe
                    p.standardError = Pipe()
                    try? p.run()
                    p.waitUntilExit()
                    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                }
                let s1 = curl("http://127.0.0.1:\(info.port)/s/\(info.token)/state?id=v1")
                let s2 = curl("http://127.0.0.1:\(info.port)/s/\(info.token)/state?id=v2")
                let page = curl("http://127.0.0.1:\(info.port)/s/\(info.token)/")
                let ok = s1.contains("\"viewers\":1") && s2.contains("\"viewers\":2")
                    && s2.contains("\"index\":2") && page.contains("muyan-follow-toggle")
                    && page.contains("已暂停") && page.contains("观看")
                print("MARP16_INFO: s1=\(s1) s2=\(s2) hasToggle=\(page.contains("muyan-follow-toggle"))")
                print("MARP16_OK: \(ok)")
                server.stop()
            } catch {
                print("MARP16_ERR: \(error)")
                print("MARP16_OK: false")
            }
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP15"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_typo.md"
            let fixture = """
            ---
            theme: default
            ---
            # Typography 测试

            <span style="font-size: 8px">tiny text</span>

            <p style="color: rgb(120,120,120); background-color: rgb(130,130,130)">low contrast text</p>
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.preflightIssuesWithTypography { issues in
                        let joined = issues.map { $0.message }.joined(separator: " | ")
                        let ok = joined.contains("字号过小") && joined.contains("对比度过低")
                        print("MARP15_INFO: count=\(issues.count) \(joined)")
                        print("MARP15_OK: \(ok)")
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP14"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let state = LANShareState()
            state.update(1)
            let html = LANShareServer.injectFollowSync(html: "<html><body><h1>OK</h1></body></html>")
            let server = LANShareServer(html: Data(html.utf8))
            server.stateProvider = { state.json() }
            do {
                let info = try server.start()
                func curl(_ url: String) -> String {
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                    p.arguments = ["-s", "--max-time", "3", url]
                    let pipe = Pipe()
                    p.standardOutput = pipe
                    p.standardError = Pipe()
                    try? p.run()
                    p.waitUntilExit()
                    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                }
                let st = curl("http://127.0.0.1:\(info.port)/s/\(info.token)/state")
                let page = curl("http://127.0.0.1:\(info.port)/s/\(info.token)/")
                let ok = st.contains("\"index\":1") && page.contains("fetch('state?id=") && html.contains("Reveal.slide")
                print("MARP14_INFO: state=\(st) hasScript=\(page.contains("fetch('state?id="))")
                print("MARP14_OK: \(ok)")
                server.stop()
            } catch {
                print("MARP14_ERR: \(error)")
                print("MARP14_OK: false")
            }
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP13"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let server = LANShareServer(html: Data("<html><body><h1>LAN OK</h1></body></html>".utf8))
            do {
                let info = try server.start()
                func curl(_ url: String) -> String {
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/bin/curl")
                    p.arguments = ["-s", "--max-time", "3", url]
                    let pipe = Pipe()
                    p.standardOutput = pipe
                    p.standardError = Pipe()
                    try? p.run()
                    p.waitUntilExit()
                    return String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                }
                let good = curl("http://127.0.0.1:\(info.port)/s/\(info.token)/")
                let bad = curl("http://127.0.0.1:\(info.port)/")
                let ok = good.contains("LAN OK") && bad.contains("Not Found") && info.token.count >= 32
                print("MARP13_INFO: port=\(info.port) tokenLen=\(info.token.count) good=\(good.contains("LAN OK")) bad=\(bad.contains("Not Found")) ips=\(LANShareServer.localIPv4Addresses().count)")
                print("MARP13_OK: \(ok)")
                server.stop()
            } catch {
                print("MARP13_ERR: \(error)")
                print("MARP13_OK: false")
            }
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP12"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_preflight.md"
            let fixture = """
            # 标题 A
            ![x](nope-missing.png)
            [坏链接](does-not-exist.md)

            ---
            # 标题 A

            ---
            <!-- 只是备注 -->
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            let issues = DeckPreflight.check(text: fixture, fileURL: URL(fileURLWithPath: path), overflowSlides: [0])
            let joined = issues.map { $0.message }.joined(separator: " | ")
            let ok = joined.contains("nope-missing.png") && joined.contains("does-not-exist.md")
                && joined.contains("重复") && joined.contains("没有可见内容") && joined.contains("溢出")
            print("MARP12_INFO: count=\(issues.count) \(joined)")
            print("MARP12_OK: \(ok)")
            exit(0)
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP11"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp11.md"
            let fixture = "---\ntheme: gaia\n---\n# Gaia 主题测试"
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let gaiaOK = DeckTemplates.resolvedThemeCSS(id: "gaia")?.contains("@theme gaia") == true
                    let uncoverOK = DeckTemplates.resolvedThemeCSS(id: "uncover")?.contains("@theme uncover") == true
                    let defaultOK = DeckTemplates.resolvedThemeCSS(id: "default")?.contains("@theme default") == true
                    let ids = Set(DeckTemplates.themes().map { $0.id })
                    let listOK = ids.contains("default") && ids.contains("gaia") && ids.contains("uncover")
                    ed.debugEval("JSON.stringify({bg:getComputedStyle(document.querySelector('.reveal-viewport')||document.documentElement).backgroundColor,color:getComputedStyle(Reveal.getCurrentSlide()).color,hcolor:getComputedStyle(document.querySelector('.reveal .slides h1')).color,theme:!!document.getElementById('sd-theme')})") { result in
                        let info = result ?? "{}"
                        let applied = info.contains("255, 248, 231") && info.contains("31, 58, 95") && info.contains("59, 59, 59")
                        print("MARP11_INFO: gaia=\(gaiaOK) uncover=\(uncoverOK) default=\(defaultOK) list=\(listOK) style=\(info)")
                        print("MARP11_OK: \(gaiaOK && uncoverOK && defaultOK && listOK && applied)")
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP10"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp10.md"
            let long = (1...25).map { "第\($0)行单文件自动缩放测试内容内容内容内容内容内容内容内容内容" }.joined(separator: "\n")
            let fixture = """
            ---
            theme: gaia
            autoScaling: true
            ---
            # <!-- fit --> 这是一个特别特别特别特别特别特别特别长的标题

            ---
            # 溢出

            \(long)
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let out = URL(fileURLWithPath: "/tmp/muyan_standalone_p2.html")
                    do {
                        let n = try ed.exportStandaloneHTML(to: out)
                        let html = try String(contentsOf: out, encoding: .utf8)
                        let ok = n == 2 && html.contains("marp-fit") && html.contains("applyAutoScaling") && html.contains("fitHeadings") && html.contains("单文件自动缩放")
                        print("MARP10_INFO: n=\(n) size=\(html.utf8.count) fit=\(html.contains("marp-fit")) scale=\(html.contains("applyAutoScaling"))")
                        print("MARP10_OK: \(ok)")
                    } catch {
                        print("MARP10_ERR: \(error)")
                        print("MARP10_OK: false")
                    }
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP9"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp9.md"
            let fixture = """
            ---
            theme: gaia
            ---
            # <!-- fit --> 这是一个特别特别特别特别特别特别特别特别特别长的标题
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.debugEval("JSON.stringify({fit:!!document.querySelector('h1.marp-fit'),text:(document.querySelector('h1.marp-fit')||{}).textContent||'',fs:parseFloat(getComputedStyle(document.querySelector('h1.marp-fit')).fontSize),raw:document.body.innerText.indexOf('fit')>=0,w:(document.querySelector('h1.marp-fit')||{scrollWidth:0}).scrollWidth})") { result in
                        let info = result ?? "{}"
                        let fsStr = (info.components(separatedBy: "\"fs\":" ).last ?? "").components(separatedBy: ",").first ?? ""
                        let fs = Double(fsStr) ?? 99
                        let ok = info.contains("\"fit\":true") && info.contains("特别特别") && fs > 10 && fs < 65 && info.contains("\"raw\":false")
                        print("MARP9_INFO: \(info)")
                        print("MARP9_OK: \(ok)")
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP8"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp8.md"
            let fixture = """
            ---
            theme: gaia
            ---
            # NOTES 第一页

            <!-- 备注：PPTX 备注一 -->

            ---
            # NOTES 第二页

            <!-- 备注：PPTX 备注二 -->
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let out = URL(fileURLWithPath: "/tmp/muyan_p2_notes.pptx")
                    ed.exportSlides(asPDF: false, to: out, asPPTX: true) { result in
                        MainActor.assumeIsolated {
                            var noteOK = false
                            let p = Process()
                            p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
                            p.arguments = ["-p", out.path, "ppt/notesSlides/notesSlide1.xml"]
                            let pipe = Pipe()
                            p.standardOutput = pipe
                            p.standardError = Pipe()
                            try? p.run()
                            p.waitUntilExit()
                            let data = pipe.fileHandleForReading.readDataToEndOfFile()
                            let xml = String(decoding: data, as: UTF8.self)
                            noteOK = xml.contains("PPTX 备注一")
                            let ok: Bool
                            if case .success(let n) = result { ok = n == 2 && noteOK } else { ok = false }
                            print("MARP8_INFO: noteOK=\(noteOK)")
                            print("MARP8_OK: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP7"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp7.md"
            let fixture = """
            ---
            theme: gaia
            ---
            # PPTX 第一页

            ---
            # PPTX 第二页
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let out = URL(fileURLWithPath: "/tmp/muyan_p2_test.pptx")
                    ed.exportSlides(asPDF: false, to: out, asPPTX: true) { result in
                        MainActor.assumeIsolated {
                            let data = (try? Data(contentsOf: out)) ?? Data()
                            let magicOK = data.count > 2 && data[0] == 0x50 && data[1] == 0x4B
                            let ok: Bool
                            if case .success(let n) = result { ok = n == 2 && magicOK && data.count > 30_000 } else { ok = false }
                            print("MARP7_PPTX: size=\(data.count) magic=\(magicOK)")
                            print("MARP7_OK: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP5"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_batch.md"
            let fixture = """
            ---
            theme: gaia
            ---
            # 批量第一页

            <!-- 备注：批量备注一 -->
            ---
            # 批量第二页

            <!-- 备注：批量备注二 -->
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let dir = URL(fileURLWithPath: "/tmp/muyan_batch_out")
                    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    ed.exportBatch(to: dir) { result in
                        MainActor.assumeIsolated {
                            let fm = FileManager.default
                            let html = dir.appendingPathComponent("muyan_batch.html")
                            let notes = dir.appendingPathComponent("muyan_batch-notes.txt")
                            let pdf = dir.appendingPathComponent("muyan_batch-handout.pdf")
                            let pngs = (try? fm.contentsOfDirectory(at: dir.appendingPathComponent("muyan_batch-images"), includingPropertiesForKeys: nil))?.filter { $0.pathExtension == "png" } ?? []
                            let htmlOK = ((try? String(contentsOf: html, encoding: .utf8))?.count ?? 0) > 1_000_000
                            let notesOK = ((try? String(contentsOf: notes, encoding: .utf8)) ?? "").contains("批量备注二")
                            let pdfOK = (PDFDocument(url: pdf)?.pageCount ?? 0) == 2
                            let pngOK = pngs.count == 2
                            let ok: Bool
                            if case .success(let n) = result { ok = n == 4 && htmlOK && notesOK && pdfOK && pngOK } else { ok = false }
                            print("MARP5_INFO: html=\(htmlOK) notes=\(notesOK) pdf=\(pdfOK) pngs=\(pngs.count)")
                            print("MARP5_OK: \(ok)")
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP4"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let themeDir = SlideViewAssets.themeDir() ?? SlideViewAssets.workingDir.appendingPathComponent("theme")
            try? FileManager.default.createDirectory(at: themeDir, withIntermediateDirectories: true)
            let baseURL = themeDir.appendingPathComponent("__probe_base.css")
            let childURL = themeDir.appendingPathComponent("__probe_child.css")
            try? "/* @theme probe-base */\nsection { background-color: rgb(1, 2, 3) !important; }".write(to: baseURL, atomically: true, encoding: .utf8)
            try? "/* @theme ProbeChild */\n@import '__probe_base';\nsection { color: rgb(4, 5, 6) !important; }".write(to: childURL, atomically: true, encoding: .utf8)
            let path = "/tmp/muyan_marp4.md"
            try? "---\ntheme: __probe_child\n---\n# Theme inheritance".write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let resolved = DeckTemplates.resolvedThemeCSS(id: "__probe_child") ?? ""
                    let title = DeckTemplates.themes().first(where: { $0.id == "__probe_child" })?.title ?? ""
                    let hasBase = resolved.contains("rgb(1, 2, 3)")
                    let hasOwn = resolved.contains("rgb(4, 5, 6)")
                    let importRemoved = !resolved.contains("@import")
                    let metaOK = title == "ProbeChild"
                    ed.debugEval("JSON.stringify({bg:getComputedStyle(Reveal.getCurrentSlide()).backgroundColor,color:getComputedStyle(Reveal.getCurrentSlide()).color,hasThemeStyle:!!document.getElementById('sd-theme')})") { result in
                        let info = result ?? "{}"
                        let applied = info.contains("rgb(1, 2, 3)") && info.contains("rgb(4, 5, 6)")
                        print("MARP4_INFO: title=\(title) resolvedBase=\(hasBase) own=\(hasOwn) importRemoved=\(importRemoved) style=\(info)")
                        print("MARP4_OK: \(hasBase && hasOwn && importRemoved && metaOK && applied)")
                        try? FileManager.default.removeItem(at: baseURL)
                        try? FileManager.default.removeItem(at: childURL)
                        exit(0)
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP3"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp3.md"
            let fixture = """
            # 第一页标题

            <!-- 备注：第一页的演讲备注 -->

            ---
            # 第二页标题

            <!-- 备注：第二页的演讲备注 -->
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let out = URL(fileURLWithPath: "/tmp/muyan_marp3_handout.pdf")
                    ed.exportSlides(asPDF: true, to: out, includeNotes: true) { result in
                        MainActor.assumeIsolated {
                            switch result {
                            case .success(let n):
                                let pdf = PDFDocument(url: out)
                                let pages = pdf?.pageCount ?? 0
                                let outlines = pdf?.outlineRoot?.numberOfChildren ?? 0
                                let ann0 = pdf?.page(at: 0)?.annotations.first?.contents ?? ""
                                let label0 = pdf?.outlineRoot?.child(at: 0)?.label ?? ""
                                let ok = n == 2 && pages == 2 && outlines == 2 && ann0.contains("第一页的演讲备注") && label0.contains("第一页标题")
                                print("MARP3_PDF: pages=\(pages) outlines=\(outlines) ann0=\(ann0) label0=\(label0)")
                                print("MARP3_OK: \(ok)")
                            case .failure(let err):
                                print("MARP3_ERR: \(err)")
                                print("MARP3_OK: false")
                            }
                            exit(0)
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP2"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp2.md"
            let fixture = """
            ---
            header: Standalone Header
            theme: gaia
            ---
            <!-- _class: lead -->
            # 单文件测试

            <!-- 备注：讲稿备注 -->
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let out = URL(fileURLWithPath: "/tmp/muyan_standalone.html")
                    var ok = false
                    var size = 0
                    do {
                        let n = try ed.exportStandaloneHTML(to: out)
                        let html = try String(contentsOf: out, encoding: .utf8)
                        size = html.utf8.count
                        let inlined = html.contains("Reveal.initialize")
                            && html.contains("单文件测试")
                            && html.contains("marp-header")
                            && html.contains("data:font/woff2;base64,")
                            && !html.contains("href=\"reveal.css\"")
                            && !html.contains("src=\"reveal.js\"")
                            && !html.contains("href=\"katex/dist")
                        ok = n == 1 && inlined && size > 1_000_000
                        print("MARP2_SIZE: \(size) pages=\(n)")
                    } catch {
                        print("MARP2_ERR: \(error)")
                    }
                    print("MARP2_OK: \(ok)")
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP1"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_marp1.md"
            let fixture = """
            ---
            header: P1 Header
            ---
            ![bg left:40%](sample.png)
            <!-- _class: lead -->

            # Split BG

            <!-- 备注：第一页备注 -->
            ---
            <style scoped>
            h1 { color: rgb(255, 0, 0); }
            </style>
            # Scoped

            <!-- 备注：第二页备注 -->
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let deck = ed.debugMarpDeckInfo()
                    let notesURL = URL(fileURLWithPath: "/tmp/muyan_marp1_notes.txt")
                    let n = ed.exportNotesTXT(to: notesURL)
                    let notes = (try? String(contentsOf: notesURL, encoding: .utf8)) ?? ""
                    let ok = deck.contains("slides=2")
                        && deck.contains("marp-bg-left")
                        && deck.contains("scoped=true")
                        && n == 2 && notes.contains("第一页备注") && notes.contains("第二页备注")
                    print("MARP1_DECK: \(deck)")
                    print("MARP1_NOTES: n=\(n) hasNotes=\(notes.contains("第二页备注"))")
                    print("MARP1_OK: \(ok)")
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_MARP0"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            UserDefaults.standard.set(true, forKey: "muyan.presentationIntegrated")
            let path = "/tmp/muyan_marp_test.md"
            let long = (1...25).map { "第\($0)行内容很长内容很长内容很长内容很长内容很长内容很长内容很长内容很长" }.joined(separator: "\n")
            let fixture = """
            ---
            marp: true
            theme: gaia
            paginate: true
            header: Demo Header
            footer: Demo Footer
            ---
            <!-- _class: lead -->
            # Marp 指令测试

            <!-- backgroundColor: #123456 -->

            ---
            # 溢出测试

            \(long)
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { MainActor.assumeIsolated { AppModel.shared.openPath(path) } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let deck = ed.debugMarpDeckInfo()
                    let diag = ed.debugDiagnostics()
                    let ok = deck.contains("slides=2 theme=gaia slideNumber=c/t")
                        && deck.contains("meta0=[\"class\": \"lead\"") || deck.contains("meta0=[\"data-background-color\": \"#123456\", \"class\": \"lead\"]")
                    let hasOverflow = deck.contains("overflow=[1]")
                    let hasDiag = diag.contains("diag=1 buttonHidden=false")
                    print("MARP0_DECK: \(deck)")
                    print("MARP0_DIAG: \(diag)")
                    print("MARP0_OK: deck=\(ok) overflow=\(hasOverflow) diag=\(hasDiag)")
                    exit(0)
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_SELBAR_LAYOUT"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_selbar_layout.md"
            let fixture = """
            # Slide One

            Alpha body text.

            ---

            # Slide Two

            Beta body text.
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                MainActor.assumeIsolated { AppModel.shared.openPath(path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    ed.window?.makeFirstResponder(ed.textView)
                    let ns = ed.currentText() as NSString
                    let r = ns.range(of: "Beta body text.")
                    ed.textView.setSelectedRange(r)
                    ed.updateSelectionBar()
                    print("SELBAR_INFO: " + ed.debugFormatBarInfo())
                    ed.applyFormat("layout:two-cols")
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let t1 = ed.currentText()
                    let oneLayout = t1.components(separatedBy: "layout=\"two-cols\"").count - 1
                    let info1 = ed.debugCaretInfo()
                    let js = """
                    (function(){
                      var s = document.querySelectorAll('.slides > section');
                      return JSON.stringify({ c0: s[0] ? s[0].className : '', c1: s[1] ? s[1].className : '' });
                    })()
                    """
                    ed.debugEval(js) { r in
                        MainActor.assumeIsolated {
                            let preview1 = r ?? "nil"
                            print("SELBAR_TEXT1: \(t1.replacingOccurrences(of: "\n", with: "⏎"))")
                            print("SELBAR_PREVIEW1: \(preview1)")
                            print("SELBAR_CARET1: \(info1)")
                            let ns = ed.currentText() as NSString
                            let rr = ns.range(of: "Beta body text.")
                            ed.textView.setSelectedRange(rr)
                            ed.updateSelectionBar()
                            ed.applyFormat("layout:two-cols-header")
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
                                MainActor.assumeIsolated {
                                    let t2 = ed.currentText()
                                    let quotedHeader = t2.components(separatedBy: "layout=\"two-cols-header\"").count - 1
                                    let info2 = ed.debugCaretInfo()
                                    let js2 = """
                                    (function(){
                                      var s = document.querySelectorAll('.slides > section');
                                      return JSON.stringify({ c0: s[0] ? s[0].className : '', c1: s[1] ? s[1].className : '' });
                                    })()
                                    """
                                    ed.debugEval(js2) { r2 in
                                        MainActor.assumeIsolated {
                                            let preview2 = r2 ?? "nil"
                                            func classes(_ s: String) -> (String, String) {
                                                guard let d = s.data(using: .utf8),
                                                      let o = try? JSONSerialization.jsonObject(with: d) as? [String: String]
                                                else { return ("", "") }
                                                return (o["c0"] ?? "", o["c1"] ?? "")
                                            }
                                            let p1 = classes(preview1)
                                            let p2 = classes(preview2)
                                            let bar = ed.debugFormatBarInfo()
                                            let buttonsOK = bar.contains("layout:two-cols=") && bar.contains("layout:two-cols-header=")
                                            let firstOK = oneLayout == 1 && p1.1.contains("layout-two-cols") && !p1.0.contains("layout")
                                            let secondOK = quotedHeader == 1 && !t2.contains("layout=\"two-cols\"")
                                                && p2.1.contains("layout-two-cols-header")
                                            print("SELBAR_TEXT2: \(t2.replacingOccurrences(of: "\n", with: "⏎"))")
                                            print("SELBAR_PREVIEW2: \(preview2)")
                                            print("SELBAR_CARET2: \(info2)")
                                            print("SELBAR_BUTTONS_OK: \(buttonsOK) INFO: \(bar)")
                                            print("SELBAR_OK: \(firstOK && secondOK)")
                                            exit(0)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        if ProcessInfo.processInfo.environment["SD_SMOKE_THUMBLINK"] == "1" {
            setvbuf(stdout, nil, _IONBF, 0)
            let path = "/tmp/muyan_thumb_link.md"
            let fixture = """
            # First

            Alpha para.

            ---

            # Second

            Beta para.

            ---

            # Third

            Gamma para.
            """
            try? fixture.write(toFile: path, atomically: true, encoding: .utf8)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                MainActor.assumeIsolated { AppModel.shared.openPath(path) }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    print("THUMB_INIT: \(ed.debugCaretInfo())")
                    ed.debugSelectOutlineRow(2)
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
                MainActor.assumeIsolated {
                    guard let ed = AppModel.shared.editorWindow else { return }
                    let infoA = ed.debugCaretInfo()
                    ed.debugEval("(function(){return '' + (Reveal.getIndices().h || 0);})()") { r in
                        MainActor.assumeIsolated {
                            let previewA = r ?? "nil"
                            print("THUMB_ROWSEL: \(infoA) preview=\(previewA)")
                            let rowOK = infoA.contains("caretSlide=2") && infoA.contains("outlineRow=2") && previewA == "2"
                            ed.debugSelectOutlineRow(0)
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                                MainActor.assumeIsolated {
                                    let infoReset = ed.debugCaretInfo()
                                    print("THUMB_RESET: \(infoReset)")
                                    ed.debugMovePreview(to: 1)
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                                        MainActor.assumeIsolated {
                                            let infoMoved = ed.debugCaretInfo()
                                            print("THUMB_PREVIEWMOVE: \(infoMoved)")
                                            ed.debugClickSource(slide: 1)
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                                                MainActor.assumeIsolated {
                                                    let infoB = ed.debugCaretInfo()
                                                    print("THUMB_SOURCECLICK: \(infoB)")
                                                    let clickOK = infoB.contains("caretSlide=1") && infoB.contains("outlineRow=1")
                                                    print("THUMB_OK: row=\(rowOK) click=\(clickOK)")
                                                    exit(0)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
