# 幕演（Muyan）

纯 Swift 的桌面 Markdown 幻灯片 App：内置编辑器、实时 Reveal.js 预览、观众窗、演讲者模式（备注/计时器/快编面板规划中）。零 Node、零浏览器、首启即离线。

方案与决策记录：`~/wiki-tech/concepts/Muyan方案.md`。构建技能：`slidedeck-build`。

## 布局

```
Sources/
├── FSEventsShim/   C 封装（SDK 27 新回调签名：eventPaths 为 void*）
└── Muyan/
    ├── main.swift / AppDelegate.swift      入口 + 菜单
    ├── AppModel.swift                      Document + 三窗协调 + 冲突策略
    ├── MarkdownPipeline.swift                YAML(Yams) + --- 分页 + cmark-gfm→HTML + 备注/页级注释
    ├── RevealJSBridge.swift                 WKWebView 模板（Reveal 4.3.1）+ 热更新 JS 载荷
    ├── PreviewWebView.swift                 内嵌 Reveal 的 WKWebView + 资产定位
    ├── EditorWindowController.swift          分栏编辑窗（NSTextView + 预览 + 冲突提示条）
    ├── PresenterWindows.swift               观众窗（全屏）+ 演讲者窗（备注/计时器/导航）
    ├── DeckTemplates.swift                 起步模板 + 11 主题/6 动画清单
    ├── NewDeckSheet.swift                  新建面板（模板/主题色卡/实时预览）
    ├── MarkdownTextView.swift               编辑器控件
    ├── MarkdownHighlighter.swift            md 语法高亮（MiaoYan 性能分级思路）
    └── FileWatcher.swift                    FSEvents 目录级监听（300ms 防抖）
Assets/SlideView/reveal/   vendored Reveal.js 4.3.1 + 10 主题 + 插件 + KaTeX（~2.4MB）
sample/slides.md           示例幻灯片
Scripts/build_app.sh       release 构建 + .app 打包 + ad-hoc 签名
```

## 开发

```bash
swift run          # 开发运行（从工程目录，Assets 相对路径生效）
swift test         # 管线单测
bash Scripts/build_app.sh   # 打 .app 到 ~/Applications
```

## 工具栏

窗口顶部工具栏从左到右：**新建 · 打开 ｜ 主题 ▾ · 动画 ▾｜ 观众窗 · 演讲者窗**。
主题/动画下拉对当前文档**即时生效**（只改 frontmatter，可撤销）；⌘⇧T 打开带实时预览的大面板。

## 文档

- Wiki 索引：[docs/WIKI.md](docs/WIKI.md)
- 架构与数据流：[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 路线图：[docs/ROADMAP.md](docs/ROADMAP.md)
- 进度仪表盘：[docs/PROGRESS.md](docs/PROGRESS.md)
- 更新日志：[docs/CHANGELOG.md](docs/CHANGELOG.md)
- 维护规则：[docs/MAINTENANCE.md](docs/MAINTENANCE.md)

## 本地化

界面支持**简体中文 / English**，默认跟随系统语言；可在 设置 → 通用 → 语言 里覆盖（跟随系统 / 简体中文 / English，切换后重启生效）。模板内容、菜单、工具栏、面板、提示语全部双语。

## 设置（⌘,）

- **通用**：新幻灯片默认主题 / 默认换页动画 / 默认页码格式
- **编辑器**：字号（实时生效）、自动保存开关
- **主题管理**：内置 + 导入主题列表、导入 CSS…（可多选）、从 URL 下载、打开主题目录、删除导入主题、双击/按钮应用到当前文档

## 主题与动画

**内置**：Reveal.js 4.3.1 官方全集 —— 11 套主题（beige/black/blood/league/moon/night/serif/simple/sky/solarized/white）+ 6 种换页动画（none/fade/slide/convex/concave/zoom），工具栏直接切换。

**导入第三方主题**：把任意 Reveal 主题 CSS 放进

```
~/Library/Application Support/Muyan/reveal/theme/你的主题.css
```

重新打开「新建幻灯片」或「主题与动画」面板即出现在列表里（工具栏下拉在下次同步时刷新），选择后写入 frontmatter `theme: 你的主题`。导入的主题不会被应用更新覆盖（覆盖式同步，不删多余文件）。

**动画类**：除 6 种换页动画外，内容级动画开箱即用 —— fragments（`class="fragment fade-up"` 等逐个出现）、`data-auto-animate`（跨页元素自动补间）、`data-background-*` 背景过渡；`transitionSpeed: fast|slow` 可调换页速度。

## 快捷键

| 键 | 作用 |
|---|---|
| ⌘N | 新建幻灯片（选模板/主题/动画，实时预览） |
| ⌘O / ⌘S | 打开目录 / 保存 |
| ⌘\ | 切换分栏 |
| ⌘. | 焦点到预览（翻页） |
| F / P | 观众窗（全屏）/ 演讲者窗 |
| ← → Space | 翻页（预览聚焦时，Reveal 原生） |
| O / G / F / L / E | 总览 / 网格 / 全屏 / 黑屏 / 白屏（Reveal 原生） |
| H 或 ? | Reveal 命令速查浮层 |
