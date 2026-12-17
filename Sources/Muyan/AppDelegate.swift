import AppKit
import PDFKit
import Foundation
import UniformTypeIdentifiers

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSMenuItemValidation {
    private var recentMenu: NSMenu?
    private var audienceSpaceMenu: NSMenu?
    private var historyMenu: NSMenu?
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
        NotificationCenter.default.addObserver(self, selector: #selector(languageChangedObserver),
                                               name: L10n.changedNotification, object: nil)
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

        installDebugProbes()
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

    @objc private func languageChangedObserver() {
        buildMenus()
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
        let openItem = fileMenu.addItem(withTitle: L10n.t("打开文件或目录…", "Open File or Folder…"), action: #selector(openFolder), keyEquivalent: "o")
        openItem.target = self
        let recentItem = fileMenu.addItem(withTitle: L10n.t("打开最近", "Open Recent"), action: nil, keyEquivalent: "")
        let recent = NSMenu(title: L10n.t("打开最近", "Open Recent"))
        recent.delegate = self
        recentItem.submenu = recent
        recentMenu = recent
        let templatesItem = fileMenu.addItem(withTitle: L10n.t("打开用户模板目录…", "Open User Templates Folder…"), action: #selector(openTemplatesFolder), keyEquivalent: "")
        templatesItem.target = self
        fileMenu.addItem(.separator())
        let saveItem = fileMenu.addItem(withTitle: L10n.t("保存", "Save"), action: #selector(save), keyEquivalent: "s")
        saveItem.target = self
        let historyItem = fileMenu.addItem(withTitle: L10n.t("历史版本", "Version History"), action: nil, keyEquivalent: "")
        let hist = NSMenu(title: L10n.t("历史版本", "Version History"))
        hist.delegate = self
        historyMenu = hist
        historyItem.submenu = hist
        let exportRoot = fileMenu.addItem(withTitle: L10n.t("导出", "Export"), action: nil, keyEquivalent: "")
        let exportMenu = NSMenu(title: L10n.t("导出", "Export"))
        exportRoot.submenu = exportMenu
        let exportCenterItem = exportMenu.addItem(withTitle: L10n.t("导出中心…", "Export Center…"), action: #selector(exportCenterAction), keyEquivalent: "")
        exportCenterItem.target = self
        exportMenu.addItem(.separator())
        let exportPDFItem = exportMenu.addItem(withTitle: L10n.t("导出 PDF…", "Export PDF…"), action: #selector(exportPDFAction), keyEquivalent: "")
        exportPDFItem.target = self
        let exportRangeItem = exportMenu.addItem(withTitle: L10n.t("导出 PDF（指定页码范围）…", "Export PDF (Slide Range)…"), action: #selector(exportPDFRangeAction), keyEquivalent: "")
        exportRangeItem.target = self
        let exportSlidePNGItem = exportMenu.addItem(withTitle: L10n.t("导出当前页 PNG…", "Export Current Slide as PNG…"), action: #selector(exportCurrentSlidePNGAction), keyEquivalent: "")
        exportSlidePNGItem.target = self
        let exportImagesItem = exportMenu.addItem(withTitle: L10n.t("导出图片序列…", "Export Image Sequence…"), action: #selector(exportImagesAction), keyEquivalent: "")
        exportImagesItem.target = self
        let exportHandoutItem = exportMenu.addItem(withTitle: L10n.t("导出 PDF（含演讲备注与书签）…", "Export PDF (Notes + Outlines)…"), action: #selector(exportPDFNotesAction), keyEquivalent: "")
        exportHandoutItem.target = self
        let exportFragPDF = exportMenu.addItem(withTitle: L10n.t("导出 PDF（每个动画片段单独一页）…", "Export PDF (One Page per Fragment)…"), action: #selector(exportPDFFragmentsAction), keyEquivalent: "")
        exportFragPDF.target = self
        let exportBatchItem = exportMenu.addItem(withTitle: L10n.t("批量导出到文件夹…（HTML / 备注 / PDF / PNG）", "Batch Export to Folder… (HTML / Notes / PDF / PNG)"), action: #selector(exportBatchAction), keyEquivalent: "")
        exportBatchItem.target = self
        let exportPPTXItem = exportMenu.addItem(withTitle: L10n.t("导出 PowerPoint（PPTX）…", "Export PowerPoint (PPTX)…"), action: #selector(exportPPTXAction), keyEquivalent: "")
        exportPPTXItem.target = self
        let exportEditableItem = exportMenu.addItem(withTitle: L10n.t("导出 PowerPoint（可编辑文字）…", "Export PowerPoint (Editable Text)…"), action: #selector(exportEditablePPTXAction), keyEquivalent: "")
        exportEditableItem.target = self
        let exportThemeItem = exportMenu.addItem(withTitle: L10n.t("导出当前主题 CSS…", "Export Current Theme CSS…"), action: #selector(exportThemeCSSAction), keyEquivalent: "")
        exportThemeItem.target = self
        exportMenu.addItem(.separator())
        let preflightItem = exportMenu.addItem(withTitle: L10n.t("导出前体检…", "Preflight Check…"), action: #selector(preflightAction), keyEquivalent: "")
        preflightItem.target = self
        let shareCenterItem = exportMenu.addItem(withTitle: L10n.t("分享中心…（遥控 / 局域网 / HTML / 数据包）", "Share Center… (remote / LAN / HTML / package)"), action: #selector(shareCenterAction), keyEquivalent: "")
        shareCenterItem.target = self
        exportMenu.addItem(.separator())
        let lanShareItem = exportMenu.addItem(withTitle: L10n.t("分享到局域网…（手机浏览）", "Share on LAN… (phone browser)"), action: #selector(lanShareAction), keyEquivalent: "")
        lanShareItem.target = self
        let smartNotesItem = exportMenu.addItem(withTitle: L10n.t("生成演讲备注草稿…", "Generate Speaker-Note Drafts…"), action: #selector(smartNotesAction), keyEquivalent: "")
        smartNotesItem.target = self
        let exportNotesItem = exportMenu.addItem(withTitle: L10n.t("导出演讲备注（TXT）…", "Export Speaker Notes (TXT)…"), action: #selector(exportNotesTXTAction), keyEquivalent: "")
        exportNotesItem.target = self
        let exportHTMLItem = exportMenu.addItem(withTitle: L10n.t("导出单文件 HTML…", "Export Standalone HTML…"), action: #selector(exportStandaloneHTMLAction), keyEquivalent: "")
        exportHTMLItem.target = self
        exportMenu.addItem(.separator())
        let annPDF = exportMenu.addItem(withTitle: L10n.t("导出带批注 PDF…（PDF 演示）", "Export Annotated PDF… (PDF decks)"), action: #selector(exportAnnotatedPDFAction), keyEquivalent: "")
        annPDF.target = self
        let annPDFWhite = exportMenu.addItem(withTitle: L10n.t("导出带批注 PDF（含白画布）…", "Export Annotated PDF (with White Canvas)…"), action: #selector(exportAnnotatedPDFWhiteAction), keyEquivalent: "")
        annPDFWhite.target = self
        let annPDFInk = exportMenu.addItem(withTitle: L10n.t("导出可编辑墨迹注释 PDF…", "Export PDF with Editable Ink Annotations…"), action: #selector(exportAnnotatedPDFInkAction), keyEquivalent: "")
        annPDFInk.target = self
        let annPNG = exportMenu.addItem(withTitle: L10n.t("导出当前页（含批注）PNG…", "Export Current Slide (with ink) as PNG…"), action: #selector(exportAnnotatedPNGAction), keyEquivalent: "")
        annPNG.target = self
        let annExport = exportMenu.addItem(withTitle: L10n.t("导出批注数据（JSON）…", "Export Annotations (JSON)…"), action: #selector(exportAnnotationsJSONAction), keyEquivalent: "")
        annExport.target = self
        let exportData = exportMenu.addItem(withTitle: L10n.t("导出数据包（.muyan）…", "Export Data Package (.muyan)…"), action: #selector(exportDataPackageAction), keyEquivalent: "")
        exportData.target = self
        let importRoot = fileMenu.addItem(withTitle: L10n.t("导入", "Import"), action: nil, keyEquivalent: "")
        let importMenu = NSMenu(title: L10n.t("导入", "Import"))
        importRoot.submenu = importMenu
        let annImport = importMenu.addItem(withTitle: L10n.t("导入批注数据…", "Import Annotations…"), action: #selector(importAnnotationsJSONAction), keyEquivalent: "")
        annImport.target = self
        let importData = importMenu.addItem(withTitle: L10n.t("导入数据包（.muyan）…", "Import Data Package (.muyan)…"), action: #selector(importDataPackageAction), keyEquivalent: "")
        importData.target = self
        let storedData = fileMenu.addItem(withTitle: L10n.t("已存文档数据…", "Stored Document Data…"), action: #selector(showStoredDataAction), keyEquivalent: "")
        storedData.target = self
        saveItem.target = self

        // View (workspace / page appearance only; presentation controls live in 演示)
        let viewItem = NSMenuItem()
        mainMenu.addItem(viewItem)
        let viewMenu = NSMenu(title: L10n.t("显示", "View"))
        viewItem.submenu = viewMenu
        let splitItem = viewMenu.addItem(withTitle: L10n.t("切换分栏 (编辑 | 预览)", "Toggle Split (Editor | Preview)"), action: #selector(toggleSplit), keyEquivalent: "\\")
        splitItem.target = self
        let outlineItem = viewMenu.addItem(withTitle: L10n.t("页面大纲", "Outline"), action: #selector(toggleOutlineAction), keyEquivalent: "O")
        outlineItem.target = self
        let zenItem = viewMenu.addItem(withTitle: L10n.t("专注模式", "Focus Mode"), action: #selector(toggleFocusAction), keyEquivalent: "D")
        zenItem.target = self
        let focusItem = viewMenu.addItem(withTitle: L10n.t("焦点到预览（翻页键）", "Focus Preview (Arrow Keys)"), action: #selector(focusPreview), keyEquivalent: ".")
        focusItem.target = self
        let typewriterItem = viewMenu.addItem(withTitle: L10n.t("打字机模式", "Typewriter Mode"), action: #selector(toggleTypewriterAction), keyEquivalent: "")
        typewriterItem.target = self
        typewriterItem.state = SettingsStore.typewriter ? .on : .off
        let foldItem = viewMenu.addItem(withTitle: L10n.t("折叠设置块（简洁视图）", "Fold Settings Blocks (Simple View)"), action: #selector(toggleDirectiveFoldAction(_:)), keyEquivalent: "")
        foldItem.target = self
        foldItem.state = SettingsStore.foldDirectiveBlocks ? .on : .off
        viewMenu.addItem(.separator())
        let paletteItem = viewMenu.addItem(withTitle: L10n.t("命令…", "Commands…"), action: #selector(showCommandPaletteAction), keyEquivalent: "p")
        paletteItem.keyEquivalentModifierMask = [.command, .shift]
        paletteItem.target = self
        let slideSettingsItem = viewMenu.addItem(withTitle: L10n.t("本页设置…", "Slide Settings…"), action: #selector(showSlideSettingsAction), keyEquivalent: "")
        slideSettingsItem.target = self
        let themeCenterItem = viewMenu.addItem(withTitle: L10n.t("主题中心…", "Theme Center…"), action: #selector(themeCenterAction), keyEquivalent: "")
        themeCenterItem.target = self
        let themeItem = viewMenu.addItem(withTitle: L10n.t("主题与动画…（快速切换）", "Theme & Transition… (quick)"), action: #selector(themeSheetAction), keyEquivalent: "T")
        themeItem.target = self
        viewMenu.addItem(.separator())
        let reloadItem = viewMenu.addItem(withTitle: L10n.t("重新渲染", "Re-render"), action: #selector(reload), keyEquivalent: "r")
        reloadItem.target = self
        let editorItem = viewMenu.addItem(withTitle: L10n.t("编辑器窗口", "Editor Window"), action: #selector(showEditorAction), keyEquivalent: "0")
        editorItem.target = self

        // 演示 (start/stop, presentation controls, tools, audience/remote, PDF)
        let presentationItem = NSMenuItem()
        mainMenu.addItem(presentationItem)
        let presentationMenu = NSMenu(title: L10n.t("演示", "Presentation"))
        presentationItem.submenu = presentationMenu
        let startItem = presentationMenu.addItem(withTitle: L10n.t("开始演讲", "Start Presenting"), action: #selector(startPresentationAction), keyEquivalent: "\r")
        startItem.keyEquivalentModifierMask = [.command]
        startItem.target = self
        let endItem = presentationMenu.addItem(withTitle: L10n.t("结束演讲", "End Talk"), action: #selector(endPresentationAction), keyEquivalent: "")
        endItem.target = self
        presentationMenu.addItem(.separator())

        // 演讲控制
        let controlsRoot = presentationMenu.addItem(withTitle: L10n.t("演讲控制", "Presentation Controls"), action: nil, keyEquivalent: "")
        let controlsMenu = NSMenu(title: L10n.t("演讲控制", "Presentation Controls"))
        controlsRoot.submenu = controlsMenu
        let blackoutItem = controlsMenu.addItem(withTitle: L10n.t("黑屏 / 恢复（演讲中按 B）", "Black Screen / Resume (B while presenting)"), action: #selector(toggleBlackoutAction), keyEquivalent: "")
        blackoutItem.target = self
        let whiteoutItem = controlsMenu.addItem(withTitle: L10n.t("白屏 / 恢复（演讲中按 W）", "White Screen / Resume (W while presenting)"), action: #selector(toggleWhiteoutAction), keyEquivalent: "")
        whiteoutItem.target = self
        let whiteCanvasItem = controlsMenu.addItem(withTitle: L10n.t("白画布（⌃⇧K）", "White Canvas (⌃⇧K)"), action: #selector(toggleWhiteCanvasAction), keyEquivalent: "")
        whiteCanvasItem.target = self
        let freezeItem = controlsMenu.addItem(withTitle: L10n.t("冻结 / 解除冻结观众画面（F）", "Freeze / Unfreeze Audience (F)"), action: #selector(toggleFreezeAction), keyEquivalent: "")
        freezeItem.target = self
        let breakRoot = controlsMenu.addItem(withTitle: L10n.t("休息倒计时", "Break Countdown"), action: nil, keyEquivalent: "")
        let breakMenu = NSMenu(title: L10n.t("休息倒计时", "Break Countdown"))
        for m in [5, 10, 15, 30] {
            let it = breakMenu.addItem(withTitle: L10n.t("\(m) 分钟", "\(m) minutes"), action: #selector(startBreakAction(_:)), keyEquivalent: "")
            it.target = self
            it.tag = m
        }
        breakMenu.addItem(.separator())
        let endBreakItem = breakMenu.addItem(withTitle: L10n.t("结束休息", "End Break"), action: #selector(endBreakAction), keyEquivalent: "")
        endBreakItem.target = self
        breakRoot.submenu = breakMenu

        // 绘图与指针
        let drawingRoot = presentationMenu.addItem(withTitle: L10n.t("绘图与指针", "Drawing & Pointer"), action: nil, keyEquivalent: "")
        let drawingMenu = NSMenu(title: L10n.t("绘图与指针", "Drawing & Pointer"))
        drawingRoot.submenu = drawingMenu
        let overviewItem = drawingMenu.addItem(withTitle: L10n.t("总览模式（O）", "Overview Mode (O)"), action: #selector(toggleOverviewAction), keyEquivalent: "")
        overviewItem.target = self
        let laserItem = drawingMenu.addItem(withTitle: L10n.t("激光笔（L）", "Laser Pointer (L)"), action: #selector(toggleLaserAction), keyEquivalent: "")
        laserItem.target = self
        let laserStyleRoot = drawingMenu.addItem(withTitle: L10n.t("激光外观", "Laser Style"), action: nil, keyEquivalent: "")
        let laserStyleMenu = NSMenu(title: L10n.t("激光外观", "Laser Style"))
        let savedStyle = UserDefaults.standard.string(forKey: "muyan.laserStyle") ?? "laser"
        for (title, id) in [(L10n.t("红色激光（默认）", "Red Laser (default)"), "laser"),
                             (L10n.t("白色圆点", "White Dot"), "dot"),
                             (L10n.t("红色圆环", "Red Ring"), "ring")] {
            let mi = NSMenuItem(title: title, action: #selector(laserStyleAction(_:)), keyEquivalent: "")
            mi.target = self
            mi.representedObject = id
            mi.state = (savedStyle == id) ? .on : .off
            laserStyleMenu.addItem(mi)
        }
        laserStyleMenu.addItem(.separator())
        let customPointer = NSMenuItem(title: L10n.t("自定义外观…", "Custom Appearance…"), action: #selector(showPointerSettingsAction), keyEquivalent: "")
        customPointer.target = self
        laserStyleMenu.addItem(customPointer)
        laserStyleMenu.addItem(.separator())
        let exportPointer = NSMenuItem(title: L10n.t("导出外观配置…", "Export Appearance…"), action: #selector(exportPointerConfigAction), keyEquivalent: "")
        exportPointer.target = self
        laserStyleMenu.addItem(exportPointer)
        let importPointer = NSMenuItem(title: L10n.t("导入外观配置…", "Import Appearance…"), action: #selector(importPointerConfigAction), keyEquivalent: "")
        importPointer.target = self
        laserStyleMenu.addItem(importPointer)
        laserStyleRoot.submenu = laserStyleMenu
        let inkItem = drawingMenu.addItem(withTitle: L10n.t("画笔批注（P）", "Ink Annotation (P)"), action: #selector(toggleInkAction), keyEquivalent: "")
        inkItem.target = self
        let inkColorRoot = drawingMenu.addItem(withTitle: L10n.t("画笔颜色", "Ink Color"), action: nil, keyEquivalent: "")
        let inkColorMenu = NSMenu(title: L10n.t("画笔颜色", "Ink Color"))
        let inkColors: [(String, String)] = [
            (L10n.t("红色", "Red"), "#ff3b30"),
            (L10n.t("黄色", "Yellow"), "#ffd60a"),
            (L10n.t("绿色", "Green"), "#32d74b"),
            (L10n.t("蓝色", "Blue"), "#0a84ff"),
            (L10n.t("紫色", "Purple"), "#bf5af2"),
            (L10n.t("白色", "White"), "#ffffff"),
            (L10n.t("黑色", "Black"), "#000000"),
        ]
        for (name, hex) in inkColors {
            let it = inkColorMenu.addItem(withTitle: name, action: #selector(setInkColorAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = hex
        }
        inkColorRoot.submenu = inkColorMenu
        let inkWidthRoot = drawingMenu.addItem(withTitle: L10n.t("画笔粗细", "Ink Width"), action: nil, keyEquivalent: "")
        let inkWidthMenu = NSMenu(title: L10n.t("画笔粗细", "Ink Width"))
        for (name, w) in [(L10n.t("细", "Thin"), 2.0), (L10n.t("中", "Medium"), 4.0), (L10n.t("粗", "Thick"), 8.0)] {
            let it = inkWidthMenu.addItem(withTitle: name, action: #selector(setInkWidthAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = NSNumber(value: w)
        }
        inkWidthRoot.submenu = inkWidthMenu
        let undoInkItem = drawingMenu.addItem(withTitle: L10n.t("撤销上一笔批注（Z）", "Undo Last Stroke (Z)"), action: #selector(undoInkAction), keyEquivalent: "")
        undoInkItem.target = self
        let redoInkItem = drawingMenu.addItem(withTitle: L10n.t("重做上一笔批注（⇧Z）", "Redo Last Stroke (⇧Z)"), action: #selector(redoInkAction), keyEquivalent: "")
        redoInkItem.target = self
        let clearInkItem = drawingMenu.addItem(withTitle: L10n.t("清除全部批注", "Clear All Annotations"), action: #selector(clearInkAction), keyEquivalent: "")
        clearInkItem.target = self

        // 观众与遥控
        let audienceRemoteRoot = presentationMenu.addItem(withTitle: L10n.t("观众与遥控", "Audience & Remote"), action: nil, keyEquivalent: "")
        let audienceRemoteMenu = NSMenu(title: L10n.t("观众与遥控", "Audience & Remote"))
        audienceRemoteRoot.submenu = audienceRemoteMenu
        let audienceRoot = audienceRemoteMenu.addItem(withTitle: L10n.t("观众窗", "Audience"), action: nil, keyEquivalent: "")
        let audienceMenu = NSMenu(title: L10n.t("观众窗", "Audience"))
        audienceRoot.submenu = audienceMenu
        let toggleAudienceItem = audienceMenu.addItem(withTitle: L10n.t("打开 / 关闭观众窗", "Toggle Audience Window"), action: #selector(toggleAudienceAction), keyEquivalent: "")
        toggleAudienceItem.target = self
        let audFillItem = audienceMenu.addItem(withTitle: L10n.t("切换全屏", "Toggle Fullscreen"), action: #selector(toggleAudienceFullscreen), keyEquivalent: "")
        audFillItem.target = self
        let moveAudienceItem = audienceMenu.addItem(withTitle: L10n.t("移到…", "Move to…"), action: nil, keyEquivalent: "")
        let spaceMenu = NSMenu(title: L10n.t("移到…", "Move to…"))
        spaceMenu.delegate = self
        audienceSpaceMenu = spaceMenu
        moveAudienceItem.submenu = spaceMenu
        audienceRemoteMenu.addItem(.separator())
        let remoteItem = audienceRemoteMenu.addItem(withTitle: L10n.t("手机遥控…（局域网）", "Phone Remote… (LAN)"), action: #selector(toggleRemoteAction(_:)), keyEquivalent: "")
        remoteItem.target = self
        let refreshCodeItem = audienceRemoteMenu.addItem(withTitle: L10n.t("刷新手机遥控配对码…", "Refresh Phone Remote Pairing Code…"), action: #selector(refreshRemoteCodeAction), keyEquivalent: "")
        refreshCodeItem.target = self
        let pairedItem = audienceRemoteMenu.addItem(withTitle: L10n.t("已配对遥控设备…", "Paired Remote Devices…"), action: #selector(showPairedDevicesAction), keyEquivalent: "")
        pairedItem.target = self

        // PDF
        let pdfRoot = presentationMenu.addItem(withTitle: L10n.t("PDF", "PDF"), action: nil, keyEquivalent: "")
        let pdfMenu = NSMenu(title: L10n.t("PDF", "PDF"))
        pdfRoot.submenu = pdfMenu
        let splitRoot = pdfMenu.addItem(withTitle: L10n.t("PDF 分屏备注", "PDF Split Notes"), action: nil, keyEquivalent: "")
        let splitMenu = NSMenu(title: L10n.t("PDF 分屏备注", "PDF Split Notes"))
        for mode in PDFSplitNotesMode.allCases {
            let it = splitMenu.addItem(withTitle: mode.label, action: #selector(setSplitNotesAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = mode.rawValue
            it.state = (AppModel.shared.currentSplitNotesMode == mode) ? .on : .off
        }
        splitRoot.submenu = splitMenu
        let nextFrameItem = pdfMenu.addItem(withTitle: L10n.t("PDF 下一帧（⇧→）", "PDF Next Frame (⇧→)"), action: #selector(nextFrameAction), keyEquivalent: "")
        nextFrameItem.target = self
        let prevFrameItem = pdfMenu.addItem(withTitle: L10n.t("PDF 上一帧（⇧←）", "PDF Previous Frame (⇧←)"), action: #selector(previousFrameAction), keyEquivalent: "")
        prevFrameItem.target = self
        let searchPDFItem = pdfMenu.addItem(withTitle: L10n.t("PDF 全文搜索…", "PDF Full-Text Search…"), action: #selector(pdfSearchAction), keyEquivalent: "")
        searchPDFItem.target = self
        let thumbsItem = pdfMenu.addItem(withTitle: L10n.t("PDF 页面缩略图", "PDF Page Thumbnails"), action: #selector(pdfThumbnailsAction), keyEquivalent: "")
        thumbsItem.target = self
        let rerunOCRItem = pdfMenu.addItem(withTitle: L10n.t("重新运行 PDF OCR", "Re-run PDF OCR"), action: #selector(rerunPDFOCRAction), keyEquivalent: "")
        rerunOCRItem.target = self
        pdfMenu.addItem(.separator())
        let zoomInItem = pdfMenu.addItem(withTitle: L10n.t("放大 PDF（⌘+）", "Zoom In PDF (⌘+)"), action: #selector(zoomInPDFAction), keyEquivalent: "+")
        zoomInItem.target = self
        let zoomOutItem = pdfMenu.addItem(withTitle: L10n.t("缩小 PDF（⌘-）", "Zoom Out PDF (⌘-)"), action: #selector(zoomOutPDFAction), keyEquivalent: "-")
        zoomOutItem.target = self
        let zoomResetItem = pdfMenu.addItem(withTitle: L10n.t("PDF 实际大小（⌥⌘0）", "Actual Size PDF (⌥⌘0)"), action: #selector(zoomResetPDFAction), keyEquivalent: "0")
        zoomResetItem.keyEquivalentModifierMask = [.command, .option]
        zoomResetItem.target = self

        presentationMenu.addItem(.separator())
        let splitLayoutRoot = presentationMenu.addItem(withTitle: L10n.t("演讲分栏", "Presenter Split"), action: nil, keyEquivalent: "")
        let splitLayoutMenu = NSMenu(title: L10n.t("演讲分栏", "Presenter Split"))
        let splitSide = splitLayoutMenu.addItem(withTitle: L10n.t("左右并排（编辑 | 预览）", "Side by side (Editor | Preview)"), action: #selector(setPresentationSplitSideAction), keyEquivalent: "")
        splitSide.target = self
        let splitVertical = splitLayoutMenu.addItem(withTitle: L10n.t("上方预览 · 下方编辑", "Preview on top, editor below"), action: #selector(setPresentationSplitVerticalAction), keyEquivalent: "")
        splitVertical.target = self
        splitLayoutRoot.submenu = splitLayoutMenu
        let crossfadeItem = presentationMenu.addItem(withTitle: L10n.t("跨页淡入（0.4s）", "Crossfade Slides (0.4s)"), action: #selector(toggleCrossfadeAction(_:)), keyEquivalent: "")
        crossfadeItem.target = self
        crossfadeItem.state = SettingsStore.crossfade ? .on : .off
        let autoSlideRoot = presentationMenu.addItem(withTitle: L10n.t("整份自动轮播", "Auto-Advance Deck"), action: nil, keyEquivalent: "")
        let autoSlideMenu = NSMenu(title: L10n.t("整份自动轮播", "Auto-Advance Deck"))
        for sec in [0, 3, 5, 10, 30] {
            let title = sec == 0 ? L10n.t("关闭自动轮播", "Off") : L10n.t("每 \(sec) 秒翻页", "Advance every \(sec)s")
            let it = autoSlideMenu.addItem(withTitle: title, action: #selector(setDeckAutoSlideAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = NSNumber(value: sec)
        }
        autoSlideRoot.submenu = autoSlideMenu
        let goBackItem = presentationMenu.addItem(withTitle: L10n.t("返回上一页（⌃G）", "Go Back (⌃G)"), action: #selector(goBackPresentationAction), keyEquivalent: "g")
        goBackItem.keyEquivalentModifierMask = [.control]
        goBackItem.target = self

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
        let slideSearchItem = editMenu.addItem(withTitle: L10n.t("在幻灯片中搜索…（⌃⇧F）", "Search Slides… (⌃⇧F)"),
                                               action: #selector(searchSlidesAction), keyEquivalent: "f")
        slideSearchItem.keyEquivalentModifierMask = [.control, .shift]
        slideSearchItem.target = self
        let findPrev = editMenu.addItem(withTitle: L10n.t("查找上一个", "Find Previous"),
                                        action: #selector(NSTextView.performTextFinderAction(_:)), keyEquivalent: "G")
        findPrev.target = nil
        findPrev.tag = Int(NSFindPanelAction.previous.rawValue)
        editMenu.addItem(.separator())
        let unifiedSearch = editMenu.addItem(withTitle: L10n.t("搜索…（当前文档 / 演示 / 文件夹）", "Search… (Document / Presentation / Folder)"), action: #selector(showUnifiedSearchAction), keyEquivalent: "f")
        unifiedSearch.keyEquivalentModifierMask = [.command, .shift]
        unifiedSearch.target = self
        let librarySearch = editMenu.addItem(withTitle: L10n.t("在演示库中搜索…（旧入口）", "Search Library… (legacy)"), action: #selector(showLibrarySearchAction), keyEquivalent: "f")
        librarySearch.keyEquivalentModifierMask = [.command, .option, .shift]
        librarySearch.target = self
        editMenu.addItem(.separator())
        let editSlideItem = editMenu.addItem(withTitle: L10n.t("编辑当前页", "Edit Current Slide"), action: #selector(editSlideAction), keyEquivalent: "e")
        editSlideItem.target = self

        // Insert
        let insertItem = NSMenuItem()
        mainMenu.addItem(insertItem)
        let insertMenu = NSMenu(title: L10n.t("插入", "Insert"))
        insertItem.submenu = insertMenu
        for (title, sel, key) in [
            (L10n.t("分页 ---", "Slide Break ---"), #selector(insertSlideBreakAction), ""),
            (L10n.t("垂直子页 --", "Vertical Sub-slide --"), #selector(insertVerticalSlideBreakAction), ""),
            (L10n.t("格式化表格", "Format Table"), #selector(formatTableAction), ""),
            (L10n.t("演讲者备注", "Speaker Note"), #selector(insertSpeakerNoteAction), ""),
            (L10n.t("Muyan 指令块", "Muyan Directive Block"), #selector(insertMuyanBlockAction), ""),
            ("-", Selector(("noop")), ""),
            (L10n.t("图片…", "Image…"), #selector(insertImageAction), ""),
            (L10n.t("表格", "Table"), #selector(insertTableAction), ""),
            (L10n.t("公式块", "Math Block"), #selector(insertMathBlockAction), ""),
            (L10n.t("代码块…", "Code Block…"), #selector(insertCodeBlockAction), ""),
            (L10n.t("Mermaid 图", "Mermaid Diagram"), #selector(insertMermaidAction), ""),
        ] {
            if title == "-" { insertMenu.addItem(.separator()); continue }
            let it = insertMenu.addItem(withTitle: title, action: sel, keyEquivalent: key)
            it.target = self
        }
        insertMenu.addItem(.separator())
        // Muyan canonical directives submenu (values come from DirectiveRegistry).
        let muyanRoot = insertMenu.addItem(withTitle: L10n.t("Muyan 指令", "Muyan Directives"), action: nil, keyEquivalent: "")
        let muyanMenu = NSMenu(title: L10n.t("Muyan 指令", "Muyan Directives"))
        func addMuyanChoice(_ title: String, key: String, values: [String]) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            for v in values where v != "default" {
                let it = m.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: key), action: #selector(insertMuyanDirectiveAction(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(key)=\(v)"
            }
            item.submenu = m
            muyanMenu.addItem(item)
        }
        if let layouts = DirectiveRegistry.allowedValues("layout", scope: .slide) { addMuyanChoice(L10n.t("布局 Layout", "Layout"), key: "layout", values: layouts) }
        if let transitions = DirectiveRegistry.allowedValues("transition", scope: .slide) { addMuyanChoice(L10n.t("换页 Transition", "Transition"), key: "transition", values: transitions) }
        if let vis = DirectiveRegistry.allowedValues("visibility", scope: .slide) { addMuyanChoice(L10n.t("可见性 Visibility", "Visibility"), key: "visibility", values: vis) }
        if let pg = DirectiveRegistry.allowedValues("paginate", scope: .slide) { addMuyanChoice(L10n.t("页码 Paginate", "Paginate"), key: "paginate", values: pg) }
        if let list = DirectiveRegistry.allowedValues("list", scope: .slide) { addMuyanChoice(L10n.t("列表 List", "List"), key: "list", values: list) }
        for (key, label) in [("autoScaling", L10n.t("自动缩放", "Auto scaling")), ("autoAnimate", L10n.t("自动动画", "Auto animate"))] {
            let item = NSMenuItem(title: label, action: nil, keyEquivalent: "")
            let m = NSMenu(title: label)
            for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
                let it = m.addItem(withTitle: title, action: #selector(insertMuyanDirectiveAction(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(key)=\(v)"
            }
            item.submenu = m
            muyanMenu.addItem(item)
        }
        let bgItem = NSMenuItem(title: L10n.t("背景 Background", "Background"), action: nil, keyEquivalent: "")
        let bgMenu = NSMenu(title: L10n.t("背景", "Background"))
        for (kind, title) in [("gradient", L10n.t("渐变背景", "Gradient background")),
                              ("color", L10n.t("纯色背景", "Solid color background")),
                              ("image", L10n.t("图片背景", "Image background"))] {
            let it = bgMenu.addItem(withTitle: title, action: #selector(insertMuyanBackgroundAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = kind
        }
        bgItem.submenu = bgMenu
        muyanMenu.addItem(bgItem)
        let deckItem = NSMenuItem(title: L10n.t("文档配置 Deck ▸", "Deck Config ▸"), action: nil, keyEquivalent: "")
        let deckMenu = NSMenu(title: L10n.t("文档配置", "Deck Config"))
        func addDeckChoice(_ title: String, key: String, values: [String]) {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let m = NSMenu(title: title)
            for v in values {
                let it = m.addItem(withTitle: DirectiveRegistry.localizedValueTitle(v, key: key), action: #selector(insertMuyanDeckDirectiveAction(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = "\(key)=\(v)"
            }
            item.submenu = m
            deckMenu.addItem(item)
        }
        addDeckChoice(L10n.t("画幅 Size", "Size"), key: "size", values: ["16:9", "4:3", "9:16"])
        if let t = DirectiveRegistry.allowedValues("transition", scope: .deck) { addDeckChoice(L10n.t("换页 Transition", "Transition"), key: "transition", values: t) }
        if let t = DirectiveRegistry.allowedValues("backgroundTransition", scope: .deck) { addDeckChoice(L10n.t("背景切换 Background transition", "Background transition"), key: "backgroundTransition", values: t) }
        if let a = DirectiveRegistry.allowedValues("arrowMode", scope: .deck) { addDeckChoice(L10n.t("方向键 Arrow mode", "Arrow mode"), key: "arrowMode", values: a) }
        if let c = DirectiveRegistry.allowedValues("codeTheme", scope: .deck) { addDeckChoice(L10n.t("代码主题 Code theme", "Code theme"), key: "codeTheme", values: c) }
        if let m = DirectiveRegistry.allowedValues("marpListFragments", scope: .deck) { addDeckChoice(L10n.t("列表策略 List policy", "List policy"), key: "marpListFragments", values: m) }
        let scaling = NSMenuItem(title: L10n.t("自动缩放 Auto scaling", "Auto scaling"), action: nil, keyEquivalent: "")
        let sm = NSMenu(title: L10n.t("自动缩放", "Auto scaling"))
        for (v, title) in [("true", L10n.t("开启", "On")), ("false", L10n.t("关闭", "Off"))] {
            let it = sm.addItem(withTitle: title, action: #selector(insertMuyanDeckDirectiveAction(_:)), keyEquivalent: "")
            it.target = self
            it.representedObject = "autoScaling=\(v)"
        }
        scaling.submenu = sm
        deckMenu.addItem(scaling)
        deckItem.submenu = deckMenu
        muyanMenu.addItem(deckItem)
        muyanRoot.submenu = muyanMenu
        insertMenu.addItem(.separator())
        let revealRoot = insertMenu.addItem(withTitle: L10n.t("Reveal 组件", "Reveal Components"), action: nil, keyEquivalent: "")
        let revealMenu = NSMenu(title: L10n.t("Reveal 组件", "Reveal Components"))
        // Top-level Insert already covers these basic blocks; avoid duplicating
        // them in the component tree.
        let alreadyInInsert: Set<String> = ["slide-break", "vertical-break", "speaker-note", "mermaid", "code-block", "math-block"]
        let allCategory = L10n.t("全部", "All")
        for cat in RevealCatalog.categories where cat != allCategory {
            let entries = RevealCatalog.entries.filter { $0.category == cat && !alreadyInInsert.contains($0.id) }
            guard !entries.isEmpty else { continue }
            let sub = NSMenu(title: cat)
            for e in entries {
                let it = sub.addItem(withTitle: e.title, action: #selector(insertRevealByIdAction(_:)), keyEquivalent: "")
                it.target = self
                it.representedObject = e.id
                it.toolTip = e.detail
            }
            let subItem = NSMenuItem(title: cat, action: nil, keyEquivalent: "")
            subItem.submenu = sub
            revealMenu.addItem(subItem)
        }
        revealRoot.submenu = revealMenu

        // Help
        let helpItem = NSMenuItem()
        mainMenu.addItem(helpItem)
        let helpMenu = NSMenu(title: L10n.t("帮助", "Help"))
        helpItem.submenu = helpMenu
        let revealHelp = helpMenu.addItem(withTitle: L10n.t("Reveal 速查表…", "Reveal Cheat Sheet…"), action: #selector(showRevealHelpAction), keyEquivalent: "/")
        let guideItem = helpMenu.addItem(withTitle: L10n.t("三步上手…", "3-Step Guide…"), action: #selector(showEditingGuideAction), keyEquivalent: "")
        _ = revealHelp; _ = guideItem
        revealHelp.target = self
        let shortcuts = helpMenu.addItem(withTitle: L10n.t("演讲快捷键…", "Presentation Shortcuts…"), action: #selector(showPresentationShortcutsAction), keyEquivalent: "")
        shortcuts.target = self

        NSApplication.shared.mainMenu = mainMenu
    }

    // MARK: - actions

    @objc func newDeck() { AppModel.shared.presentNewDeck() }
    @objc func themeSheetAction() { AppModel.shared.presentThemeSheet() }
    @objc func themeCenterAction() { AppModel.shared.showThemeCenter() }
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

    // Editing forwards (menu → editor window)
    // MARK: - recent files menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === audienceSpaceMenu {
            fillAudienceSpaceMenu(menu)
            return
        }
        if menu === historyMenu {
            fillHistoryMenu(menu)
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

    private func fillHistoryMenu(_ menu: NSMenu) {
        menu.removeAllItems()
        guard let url = AppModel.shared.document?.fileURL else {
            let it = menu.addItem(withTitle: L10n.t("（未打开文档）", "(No document)"), action: nil, keyEquivalent: "")
            it.isEnabled = false
            return
        }
        let snaps = DeckHistory.snapshots(for: url)
        if snaps.isEmpty {
            let it = menu.addItem(withTitle: L10n.t("（暂无历史版本，保存后生成）", "(No versions yet — saved on each save)"), action: nil, keyEquivalent: "")
            it.isEnabled = false
            return
        }
        for snap in snaps {
            let item = menu.addItem(withTitle: DeckHistory.label(for: snap), action: #selector(restoreHistoryItem(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = snap
        }
    }

    @objc private func restoreHistoryItem(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL else { return }
        AppModel.shared.editorWindow?.restoreFromHistory(url)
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

    @objc func exportCenterAction() { AppModel.shared.editorWindow?.presentExportCenter() }
    @objc func shareCenterAction() { AppModel.shared.editorWindow?.presentShareCenter() }
    @objc func exportPDFAction() { AppModel.shared.editorWindow?.presentExport(asPDF: true) }
    @objc func exportPDFRangeAction() { AppModel.shared.editorWindow?.presentExportPDFRange() }
    @objc func exportCurrentSlidePNGAction() { AppModel.shared.editorWindow?.presentExportCurrentSlidePNG() }
    @objc func exportPDFNotesAction() { AppModel.shared.editorWindow?.presentExportPDFWithNotes() }
    @objc func exportPDFFragmentsAction() { AppModel.shared.editorWindow?.presentExportPDFWithFragments() }
    @objc func exportBatchAction() { AppModel.shared.editorWindow?.presentBatchExport() }
    @objc func exportPPTXAction() { AppModel.shared.editorWindow?.presentExportPPTX() }
    @objc func exportEditablePPTXAction() { AppModel.shared.editorWindow?.presentExportEditablePPTX() }
    @objc func exportThemeCSSAction() { AppModel.shared.editorWindow?.presentExportThemeCSS() }
    @objc func preflightAction() { AppModel.shared.editorWindow?.presentPreflight() }
    @objc func lanShareAction() { AppModel.shared.editorWindow?.presentLANShare() }
    @objc func smartNotesAction() { AppModel.shared.editorWindow?.presentSmartNotesDraft() }
    @objc func exportImagesAction() { AppModel.shared.editorWindow?.presentExport(asPDF: false) }
    @objc func exportNotesTXTAction() { AppModel.shared.editorWindow?.presentExportNotesTXT() }
    @objc func exportStandaloneHTMLAction() { AppModel.shared.editorWindow?.presentExportStandaloneHTML() }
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
    @objc func insertVerticalSlideBreakAction() { AppModel.shared.editorWindow?.insertVerticalSlideBreak() }

    @objc func formatTableAction() { AppModel.shared.editorWindow?.formatTableAtCaret() }

    @objc func insertMermaidAction() { AppModel.shared.editorWindow?.insertMermaid() }

    @objc func toggleTypewriterAction(_ sender: NSMenuItem) {
        let on = !SettingsStore.typewriter
        SettingsStore.typewriter = on
        sender.state = on ? .on : .off
        AppModel.shared.editorWindow?.applyTypewriterSetting()
    }

    @objc func showUnifiedSearchAction() { AppModel.shared.showUnifiedSearch(scope: 0) }
    @objc func showLibrarySearchAction() { AppModel.shared.showLibrarySearch() }

    @objc func showRevealHelpAction() { AppModel.shared.showRevealHelp() }
    @objc func showEditingGuideAction() { AppModel.shared.showEditingGuideIfNeeded(force: true) }
    @objc func showPresentationShortcutsAction() {
        let zh = L10n.isZh
        let title = zh ? "演讲快捷键（幕演）" : "Presentation Shortcuts (Muyan)"
        let body = zh ? """
        播放与片段
        → / ↓ / 空格 / PageDown / N / J：下一步（先显示下一条片段，再翻页）
        ← / ↑ / PageUp / Shift+空格 / P / H / K：上一步（先撤回上一条片段）
        Alt + 方向键：跳过片段直接翻页
        Shift + ← / →：跳到第一页 / 最后一页（仅 Markdown 演示）
        ↑ / ↓：进入垂直子页时切换子页
        Home / End：第一张 / 最后一张横向页
        O：总览；Esc：结束休息 / 退出填充 / 结束演讲

        演讲工具（演讲中，且焦点不在备注框时）
        B：黑屏    W：白屏    F：冻结观众
        L：激光笔  P：画笔    Z：撤销墨迹    Shift+Z：重做墨迹
        Ctrl+Shift+K：白画布

        提示
        • 演讲者 HUD 的 ← ↑ ↓ → 会显示当前可走的方向与垂直层数
        • 片段进度用 ○● 显示；「下一步」预览会显示真实的下一步画面
        • 在备注框里输入时，方向键用于移动文字光标；点击预览后方向键才控制翻页
        """ : """
        Playback & fragments
        → / ↓ / Space / PageDown / N / J: next (reveal next fragment first, then next slide)
        ← / ↑ / PageUp / Shift+Space / P / H / K: previous (undo last fragment first)
        Alt + arrows: skip fragments and move directly
        Shift + ← / →: jump to first / last slide (Markdown decks)
        ↑ / ↓: move between vertical sub-slides when inside a vertical stack
        Home / End: first / last horizontal slide
        O: overview; Esc: end break / fill / presentation

        Presentation tools (while presenting, focus outside notes)
        B: blackout    W: whiteout    F: freeze audience
        L: laser       P: ink         Z: undo ink    Shift+Z: redo ink
        Ctrl+Shift+K: white canvas

        Tips
        • The presenter HUD compass shows available directions and vertical position
        • Fragment progress uses ○●; the next preview shows the real next step
        • While typing in notes, arrows move the text cursor; click the preview first
        """
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = body
        alert.addButton(withTitle: zh ? "好" : "OK")
        alert.runModal()
    }

    @objc func showSlideSettingsAction() { AppModel.shared.editorWindow?.showCurrentSlideSettings() }
    @objc func showCommandPaletteAction() { AppModel.shared.editorWindow?.showCommandPalette() }
    @objc func toggleDirectiveFoldAction(_ sender: NSMenuItem) {
        let newValue = sender.state != .on
        sender.state = newValue ? .on : .off
        SettingsStore.foldDirectiveBlocks = newValue
        AppModel.shared.editorWindow?.setDirectiveFoldingEnabled(newValue)
    }

    @objc func toggleBlackoutAction() { AppModel.shared.toggleBlackout() }

    @objc func toggleWhiteoutAction() { AppModel.shared.toggleWhiteout() }

    @objc func toggleWhiteCanvasAction() { AppModel.shared.toggleWhiteCanvas() }
    @objc func toggleFreezeAction() { AppModel.shared.toggleFreezeAudience() }
    @objc func startBreakAction(_ sender: NSMenuItem) { AppModel.shared.startBreak(minutes: sender.tag) }
    @objc func endBreakAction() { AppModel.shared.endBreak() }

    @objc func toggleCrossfadeAction(_ sender: NSMenuItem) {
        AppModel.shared.toggleCrossfadeSetting()
        sender.state = SettingsStore.crossfade ? .on : .off
    }

    @objc func toggleRemoteAction(_ sender: NSMenuItem) {
        AppModel.shared.toggleRemoteControl()
        sender.state = AppModel.shared.isRemoteControlOn ? .on : .off
    }

    @objc func showPointerSettingsAction() { AppModel.shared.showPointerSettings() }

    @objc func exportPointerConfigAction() {
        let panel = NSSavePanel()
        panel.title = L10n.t("导出指针外观配置", "Export Pointer Appearance")
        panel.nameFieldStringValue = "muyan-pointer.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if !AppModel.shared.exportPointerConfig(to: url) {
            let a = NSAlert(); a.messageText = L10n.t("导出失败", "Export failed"); a.runModal()
        }
    }

    @objc func importPointerConfigAction() {
        let panel = NSOpenPanel()
        panel.title = L10n.t("导入指针外观配置", "Import Pointer Appearance")
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if !AppModel.shared.importPointerConfig(from: url) {
            let a = NSAlert(); a.messageText = L10n.t("导入失败", "Import failed")
            a.informativeText = L10n.t("配置文件不是有效的指针外观 JSON。", "Not a valid pointer appearance JSON.")
            a.runModal()
        }
    }

    @objc func laserStyleAction(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        AppModel.shared.setLaserStyle(id)
        sender.menu?.items.forEach { $0.state = (($0.representedObject as? String) == id) ? .on : .off }
    }

    @objc func toggleOverviewAction() { AppModel.shared.editorWindow?.toggleOverviewPresentation() }

    @objc func toggleLaserAction() { AppModel.shared.toggleLaser() }

    @objc func toggleInkAction() { AppModel.shared.toggleInk() }

    @objc func clearInkAction() { AppModel.shared.clearInk() }

    private func deckBaseName() -> String {
        AppModel.shared.document?.fileURL.deletingPathExtension().lastPathComponent ?? "slides"
    }

    @objc func exportAnnotatedPDFInkAction() {
        guard let doc = AppModel.shared.document, doc.isPDF else {
            NSAlert(error: L10n.t("只有 PDF 文档支持导出。", "Only PDF decks can be exported.")).runModal()
            return
        }
        let panel = NSSavePanel()
        panel.title = L10n.t("导出可编辑墨迹注释 PDF", "Export PDF with Ink Annotations")
        let base = doc.fileURL.deletingPathExtension().lastPathComponent
        panel.nameFieldStringValue = "\(base)-annotated-ink.pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if AppModel.shared.exportAnnotatedPDFWithInkAnnotations(to: url, includeWhiteCanvas: true) {
            let a = NSAlert(); a.messageText = L10n.t("已导出", "Exported")
            a.informativeText = url.path; a.runModal()
        }
    }

    @objc func exportAnnotatedPDFAction() { exportPDF(includeWhite: false) }

    @objc func exportAnnotatedPDFWhiteAction() { exportPDF(includeWhite: true) }

    private func exportPDF(includeWhite: Bool) {
        guard let doc = AppModel.shared.document, doc.isPDF else {
            let a = NSAlert()
            a.messageText = L10n.t("当前不是 PDF 演示", "Not a PDF deck")
            a.informativeText = L10n.t("请先打开一个 PDF 文件。", "Open a PDF first.")
            a.runModal()
            return
        }
        let panel = NSSavePanel()
        panel.title = L10n.t("导出带批注 PDF", "Export Annotated PDF")
        let base = doc.fileURL.deletingPathExtension().lastPathComponent
        panel.nameFieldStringValue = includeWhite ? "\(base)-annotated-white.pdf" : "\(base)-annotated.pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if AppModel.shared.exportAnnotatedPDF(to: url, includeWhiteCanvas: includeWhite) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            let a = NSAlert()
            a.messageText = L10n.t("导出失败", "Export failed")
            a.informativeText = L10n.t("无法写出带批注 PDF。", "Could not write annotated PDF.")
            a.runModal()
        }
    }

    @objc func exportAnnotatedPNGAction() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = deckBaseName() + "-annotated.png"
        panel.allowedContentTypes = [.png]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        AppModel.shared.exportAnnotatedPNG(to: url) { ok in
            if !ok {
                let a = NSAlert()
                a.messageText = L10n.t("导出失败", "Export failed")
                a.informativeText = L10n.t("没有可导出的批注或图片写入失败。", "No annotations to export or PNG write failed.")
                a.runModal()
            }
        }
    }

    @objc func exportAnnotationsJSONAction() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = deckBaseName() + ".muyan-ink.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        AppModel.shared.exportAnnotations(to: url) { ok in
            if !ok {
                let a = NSAlert()
                a.messageText = L10n.t("导出失败", "Export failed")
                a.informativeText = L10n.t("当前没有批注可导出。", "There are no annotations to export.")
                a.runModal()
            }
        }
    }

    @objc func importAnnotationsJSONAction() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        AppModel.shared.importAnnotations(from: url) { ok in
            if !ok {
                let a = NSAlert()
                a.messageText = L10n.t("导入失败", "Import failed")
                a.informativeText = L10n.t("文件不是有效的批注 JSON。", "The file is not valid annotation JSON.")
                a.runModal()
            }
        }
    }

    @objc func undoInkAction() { AppModel.shared.undoInk() }

    @objc func redoInkAction() { AppModel.shared.redoInk() }

    @objc func setInkColorAction(_ sender: NSMenuItem) {
        if let hex = sender.representedObject as? String { AppModel.shared.setInkColor(hex) }
    }

    @objc func setInkWidthAction(_ sender: NSMenuItem) {
        if let w = (sender.representedObject as? NSNumber)?.doubleValue { AppModel.shared.setInkWidth(w) }
    }

    @objc func searchSlidesAction() { AppModel.shared.editorWindow?.openSlideSearch() }

    @objc func setDeckAutoSlideAction(_ sender: NSMenuItem) {
        let sec = (sender.representedObject as? NSNumber)?.intValue ?? 0
        AppModel.shared.editorWindow?.setDeckAutoSlide(seconds: sec)
    }

    @objc func insertRevealByIdAction(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        AppModel.shared.editorWindow?.insertRevealSnippet(id)
    }
    @objc func insertSpeakerNoteAction() { AppModel.shared.editorWindow?.insertSpeakerNote() }
    @objc func insertMuyanBlockAction() { AppModel.shared.editorWindow?.insertMuyanBlock() }
    @objc func insertMuyanDeckDirectiveAction(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String, let eq = spec.firstIndex(of: "=") else { return }
        AppModel.shared.editorWindow?.insertOrUpdateMuyanDeckDirective(key: String(spec[..<eq]), value: String(spec[spec.index(after: eq)...]))
    }
    @objc func insertMuyanBackgroundAction(_ sender: NSMenuItem) {
        guard let kind = sender.representedObject as? String else { return }
        AppModel.shared.editorWindow?.insertOrUpdateMuyanBackground(kind: kind)
    }
    @objc func insertMuyanDirectiveAction(_ sender: NSMenuItem) {
        guard let spec = sender.representedObject as? String, let eq = spec.firstIndex(of: "=") else { return }
        AppModel.shared.editorWindow?.insertOrUpdateMuyanDirective(key: String(spec[..<eq]), value: String(spec[spec.index(after: eq)...]))
    }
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
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        guard let action = menuItem.action else { return true }
        let presentingOnly: [Selector] = [
            #selector(toggleBlackoutAction), #selector(toggleWhiteoutAction),
            #selector(toggleWhiteCanvasAction), #selector(toggleFreezeAction),
            #selector(startBreakAction(_:)), #selector(endBreakAction),
            #selector(toggleOverviewAction), #selector(toggleLaserAction),
            #selector(toggleInkAction), #selector(setInkColorAction(_:)),
            #selector(setInkWidthAction(_:)), #selector(undoInkAction),
            #selector(redoInkAction), #selector(clearInkAction),
            #selector(goBackPresentationAction), #selector(laserStyleAction(_:)),
            #selector(showPointerSettingsAction), #selector(exportPointerConfigAction),
            #selector(importPointerConfigAction), #selector(toggleCrossfadeAction(_:)),
            #selector(toggleAudienceAction), #selector(toggleAudienceFullscreen),
        ]
        let pdfOnly: [Selector] = [
            #selector(nextFrameAction), #selector(previousFrameAction),
            #selector(pdfSearchAction), #selector(pdfThumbnailsAction),
            #selector(rerunPDFOCRAction), #selector(setSplitNotesAction(_:)),
            #selector(zoomInPDFAction), #selector(zoomOutPDFAction),
            #selector(zoomResetPDFAction),
        ]
        if action == #selector(toggleOutlineAction) {
            menuItem.state = (AppModel.shared.editorWindow?.isOutlineVisible ?? true) ? .on : .off
            return true
        }
        if action == #selector(startPresentationAction) {
            return AppModel.shared.document != nil && !AppModel.shared.isPresenting
        }
        if action == #selector(toggleRemoteAction(_:)) || action == #selector(refreshRemoteCodeAction) {
            return AppModel.shared.document != nil || AppModel.shared.isRemoteControlOn
        }
        if action == #selector(endPresentationAction) {
            return AppModel.shared.isPresenting
        }
        if presentingOnly.contains(action) {
            return AppModel.shared.isPresenting
        }
        if pdfOnly.contains(action) {
            return AppModel.shared.document?.isPDF == true
        }
        if action == #selector(setPresentationSplitSideAction) || action == #selector(setPresentationSplitVerticalAction) {
            let vertical = action == #selector(setPresentationSplitVerticalAction)
            menuItem.state = (SettingsStore.presentationSplitVertical == vertical) ? .on : .off
            return true
        }
        return true
    }

    @objc func setPresentationSplitSideAction() {
        SettingsStore.presentationSplitVertical = false
        NotificationCenter.default.post(name: .muyanPresentationSplitChanged, object: nil)
    }
    @objc func setPresentationSplitVerticalAction() {
        SettingsStore.presentationSplitVertical = true
        NotificationCenter.default.post(name: .muyanPresentationSplitChanged, object: nil)
    }

    @objc func startPresentationAction() { AppModel.shared.startPresentation() }
    @objc func endPresentationAction() { AppModel.shared.endPresentation() }

    @objc func goBackPresentationAction() { AppModel.shared.goBackPresentation() }

    @objc func pdfThumbnailsAction() { AppModel.shared.togglePDFThumbnails() }

    @objc func pdfSearchAction() { AppModel.shared.showPDFSearch() }

    @objc func nextFrameAction() { AppModel.shared.nextFramePresentation() }
    @objc func previousFrameAction() { AppModel.shared.previousFramePresentation() }

    @objc func setSplitNotesAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let mode = PDFSplitNotesMode(rawValue: raw) else { return }
        AppModel.shared.setSplitNotesMode(mode)
        if let items = sender.menu?.items {
            for it in items { it.state = ((it.representedObject as? String) == mode.rawValue) ? .on : .off }
        }
    }

    @objc func showPairedDevicesAction() { AppModel.shared.showPairedRemoteDevices() }
    @objc func refreshRemoteCodeAction() { _ = AppModel.shared.refreshRemotePairingCode(showAlert: true) }
    @objc func exportDataPackageAction() { AppModel.shared.showExportDataPackagePanel() }
    @objc func importDataPackageAction() { AppModel.shared.showImportDataPackagePanel() }
    @objc func showStoredDataAction() { AppModel.shared.showStoredDataManager() }

    @objc func rerunPDFOCRAction() { AppModel.shared.rerunPDFOCR() }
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
        var addedSpace = false
        for d in displays {
            let mine = spaces.filter { $0.displayID == d.id }
            if mine.isEmpty { continue }
            let header = NSMenuItem(title: L10n.t("桌面 · \(d.label)", "Desktops · \(d.label)"), action: nil, keyEquivalent: "")
            header.isEnabled = false
            menu.addItem(header)
            for space in mine {
                let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                let item = menu.addItem(withTitle: space.label + suffix, action: #selector(moveAudienceToSpace(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: space.id)
            }
            addedSpace = true
        }
        if !addedSpace {
            if spaces.isEmpty {
                let empty = menu.addItem(withTitle: L10n.t("（没有可用桌面）", "(No desktops)"), action: nil, keyEquivalent: "")
                empty.isEnabled = false
            } else {
                for space in spaces {
                    let suffix = space.isCurrent ? L10n.t("（当前）", " (current)") : ""
                    let item = menu.addItem(withTitle: space.label + suffix, action: #selector(moveAudienceToSpace(_:)), keyEquivalent: "")
                    item.target = self
                    item.representedObject = NSNumber(value: space.id)
                }
            }
        }
    }

    @objc func showEditorAction() { AppModel.shared.showEditorWindow() }

    @objc func zoomInPDFAction() { AppModel.shared.zoomPDF(by: 0.25) }
    @objc func zoomOutPDFAction() { AppModel.shared.zoomPDF(by: -0.25) }
    @objc func zoomResetPDFAction() { AppModel.shared.setPDFZoom(scale: 1, panX: 0, panY: 0) }
    @objc func toggleAudienceAction() { AppModel.shared.toggleAudienceWindow() }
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

}


final class TickBox: @unchecked Sendable {
    var tick = 0
}
