# 架构

## 总览

```mermaid
graph TD
    subgraph Editor["编辑面（写作）"]
        TV["MarkdownTextView\nNSTextView + 语法高亮"]
        HL["MarkdownHighlighter\n字体/颜色/段落每轮重绘"]
        ST["EditorStyle\n浅色纸感 / 深色"]
        SB["StatusBar / Toolbar\n页号 · 字数 · 主题/动画"]
    end

    subgraph Core["核心管线"]
        PIPE["MarkdownPipeline\nYams + cmark-gfm\n分页 / 备注 / meta"]
        IDX["slideIndex(forUTF16Offset:)\n光标→页号映射"]
        BR["RevealJSBridge\n模板 HTML + load/goto JS 载荷"]
    end

    subgraph Render["放映面（WKWebView）"]
        PRE["PreviewWebView\n编辑窗右侧"]
        AUD["观众窗（全屏被动）"]
        PRES["演讲者窗（备注/下一页/计时）"]
    end

    FS["FileWatcher\nFSEvents 目录监听"]
    SET["SettingsStore\nUserDefaults muyan.*"]
    TH["ThemeSheet / NewDeckSheet\n主题·动画·模板选择"]
    DOC["AppModel + Document\n当前文件/书签/三窗协调"]

    TV -- "300ms 防抖" --> PIPE
    TV -- "选区变化 120ms" --> IDX
    IDX -- "goto(i)" --> BR
    PIPE -- "slides[]/config" --> BR
    BR --> PRE
    BR --> AUD
    BR --> PRES
    FS -- "外部改动" --> DOC
    DOC -- "冲突策略" --> TV
    ST --> HL
    HL --> TV
    SB -- "applyTheme" --> PIPE
    TH --> BR
    TH -- "updateFrontmatter" --> TV
    SET --> ST
    SET --> TH
```

## 模块职责

| 文件 | 职责 |
|---|---|
| `main.swift` / `AppDelegate.swift` | 入口、菜单、快捷键、冒烟钩子（SD_SMOKE*） |
| `AppModel.swift` | 全局状态：当前 Document、三窗协调、打开/保存/冲突、新建/主题面板入口 |
| `MarkdownPipeline.swift` | Markdown→HTML：YAML、`---` 分页、备注/页级 meta、`updateFrontmatter`、`slideIndex` |
| `RevealJSBridge.swift` | WKWebView 模板（Reveal 4.3.1）+ `load/goto` JS 载荷 + 默认配置 |
| `PreviewWebView.swift` | 内嵌 deck 视图；资产 staging 与 `loadFileURL`；`push/goToSlide` |
| `EditorWindowController.swift` | 分栏编辑窗：高亮、防抖渲染、光标跟随、FSEvents、冲突横幅、状态栏、编辑命令（包裹/插入/图片导入） |
| `MarkdownTextView/Highlighter.swift` | 文本视图（列表续行/缩进/拖图目的地）与语法高亮 |
| `MarkdownEditing.swift` | 纯文本编辑函数：包裹、列表续行、表格/公式/代码模板、字数统计 |
| `EditorStyle.swift` | 编辑器调色板（浅/深）、字体构建、段落样式 |
| `EditorToolbar.swift` | 原生工具栏：新建/打开/主题▾/动画▾/观众窗/演讲者 |
| `DeckTemplates.swift` | 起步模板 ×4、主题元数据与说明、动画清单、主题发现 |
| `NewDeckSheet.swift` / `ThemeSheet.swift` | 新建面板 / 当前文档主题面板（均带实时预览） |
| `SettingsWindow.swift` | 设置（通用/编辑器/主题管理） |
| `SettingsStore.swift` / `L10n.swift` | 偏好持久化 / 中英双语 |
| `FileWatcher.swift` + `FSEventsShim/` | 目录级 FSEvents（C trampoline，sinceNow） |

## 关键数据流

1. **编辑→预览**：输入 300ms → `MarkdownPipeline.render` → `loadCall(jumpTo:)` → `Muyan.load()`（destroy→重建 DOM→initialize→落在光标页）
2. **光标→预览**：选区变化 120ms → `slideIndex` → `Muyan.goto(i)`（不重渲染）
3. **外部改动→编辑**：FSEvents（300ms 防抖）→ 比对磁盘/缓冲 → 干净则静默重载，脏则冲突横幅
4. **主题应用**：工具栏/面板 → `updateFrontmatter` 只改头两行 → 走正常编辑管线（可撤销、自动保存）
5. **主题发现**：扫描 `~/Library/Application Support/Muyan/reveal/theme/*.css` → 未知文件生成通用卡片
6. **三窗同步**：演讲者窗 `slidechanged`（WKScriptMessage 桥）→ `AppModel.presenterMoved` → 观众窗 `goto`；渲染完成时 `publish(deck)` 推给观众/演讲者（必须显式 `jumpTo` 保页）
7. **备注回写**：暂停 NOTES 编辑 400ms → `updateNote` 只改该页注释 → 走编辑器管线
8. **快编面板**：⌘E 浮层全文档编辑 → 350ms 防抖 → `updateTextFromPresenter` → 编辑器整替 → 三窗跟随
9. **点击跳源码**：预览 click → `sourceclick{line,col,h}` → 页基址（`slideStartOffset`）+ 行号映射 → 光标定位（注意：sourcepos 是页内行号）
10. **大纲**：`slideTitles` → 侧栏表 → 选中即移动光标（光标反向同步高亮，有防循环标志）
11. **Mermaid**：`pre > code.language-mermaid` → `.mermaid` div → 本地 `mermaid.run`（主题明暗映射）
12. **资产 staging**：`__manifest.txt`（路径+大小）对比 → 变化才覆盖式同步（保留用户主题）
13. **首启引导**：didFinishLaunching → 无文档且未标记 → 欢迎页；三个入口复用 ⌘N/打开目录/示例拷贝
14. **导出**：逐页 `Reveal.slide(i)` → 0.28s → `takeSnapshot`（16:9 中心裁切）→ PNG 或 PDFKit 合成；导出期关转场、结束还原
15. **最近/模板**：UserDefaults `muyan.recentFiles` + 菜单代理动态生成；模板扫描 App Support/Muyan/templates
16. **演示模式**：`startPresentation()` 统一编排（屏幕分配/单屏降级/Esc 监听）；`endPresentation()` 关窗回编辑器，窗口关闭回调兜底；结束时 `jumpToSlide(讲者当前页)`
17. **下一页缩略图**：演讲者窗内第二个 PreviewWebView 载同一 deck，`nextTargetIndex()` 随翻页 goTo（末页钳制）
18. **观众窗放映形态**：borderless + 铺满副屏 + level mainMenu+1 + 忽略鼠标（不进原生全屏 Space，避免另一屏被压黑）；仅在该 displayID 隐藏光标
19. **演讲者形态**：默认普通可调窗口（titled|closable|resizable，最小 900×600）；可选「铺满本机屏」= borderless 伪全屏（原生全屏会把副屏压黑）。仅铺满时收起编辑器
20. **关窗语义（独立）**：三个窗口各关各的；`windowWillClose` 只检查另一个演示窗是否还开着，最后一个关掉才 `finishPresentation()` 恢复编辑器
27. **无闪重建**：模板 load() 先把 `#slides` 隐藏 → 初始化并 `Reveal.slide(target)` → rAF 后显示，避免初始化帧（第 1 页）被看到
26. **编辑冻结**：页编辑面板打开 → `slideEditFreeze`：忽略 slidechanged **且不重渲染**（仅静默更新缓冲与自动保存）；关闭时一次渲染并对齐预览/观众/HUD；Esc 由演讲总闸先判断面板是否打开
25. **演讲期渲染目标**：presentationMode 下 renderToPreview 的 jumpTo 永远取 HUD 当前页（隐藏编辑器光标不参与），避免任何重渲染把 deck 推回光标所在页
24. **页编辑面板**：`SlideEditPanelController`（NSPanel utility）只装当前页源码，300ms 防抖 → replaceSlide → preservingCaret 重渲染；关闭不影响演讲
23. **演讲分栏**：预览 trailing 约束在演讲时改指 HUD.leading（不再 overlay），HUD 高度 hug 内容；缩略图用 clean deck；预览关 slideNumber
22. **内建演讲模式**：`presentationIntegrated`（默认开）→ 编辑窗收/展（隐藏大纲、split=0）使预览全宽，`PresentationHUD` 浮层负责备注/缩略图/计时/翻页，`previewSlideChanged` 驱动观众窗；备注回写用 preservingCaret + suppressPreviewSync 防跳页
21. **关闭入口位置**：讲者窗为普通窗口时用标题栏红叉；只有铺满（无边框）时才需要面板内按钮。投影窗统一由「显示 → 打开/关闭观众窗」控制

## 固定决策（不要回退）

| 决策 | 原因 |
|---|---|
| Reveal.js 静态渲染，不上 Vite/Node | 离线、体积、启动速度 |
| 资产 stage 到 App Support + `loadFileURL` | `loadHTMLString` 下 file:// 子资源被拦 |
| 数学用 `RevealMath.KaTeX` + 本地 `katex/dist` | 默认 MathJax2 会拉 CDN |
| 编辑器永不跟随主题 | 写作面 ≠ 放映面；字体/颜色必须始终可读 |
| 高亮器每轮重绘 字体+颜色+段落 | 裸删属性会回退系统字体/黑色文字 |
| 配置只写 frontmatter | 非破坏、可撤销、文件自解释 |
| 模板不原地替换 | 会吃掉正文；模板只在新建/插页 |
