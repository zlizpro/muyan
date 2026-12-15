# 幕演（Muyan）

[English](README.en.md) | 简体中文

**本地优先的 macOS Markdown 演示 App**：内置 Markdown 编辑器 + Reveal.js 实时预览 + 集成演讲者界面 + 观众窗。纯 Swift 实现，零 Node、零浏览器依赖，资源全部内嵌，首次启动即可完全离线使用。

> 当前版本：**v0.4.0**（macOS 14+ · Apple Silicon arm64）

> **本项目使用 Hermes + deepseek-flash 编程工具开发（Hermes Agent + DeepSeek Flash）。** 欢迎感兴趣的朋友一起来增加新的功能、完善程序——欢迎提交 Issue 和 Pull Request！

## 功能亮点

### 写作与实时预览
- 内置 Markdown 编辑器：行号、语法高亮、光标跟随预览、自动保存、外部修改冲突提示
- 大纲侧栏、全库搜索（⌘⇧F）、演示库模板、新建面板（模板/主题/动画实时预览）
- 编辑器增强：表格 Tab 导航与格式化、代码围栏自动收尾、斜杠命令 `/`、打字机模式
- 右键选中文字 →「设为逐条出现 ▸」10 种 fragment 效果，无需手写 HTML

### Reveal 演讲能力
- **主题与动画**：11 套 Reveal 主题、6 种换页动画，支持导入自定义 CSS 主题
- **片段动画**：`fragment` 逐条出现、`data-fragment-index`，9 种动效（淡入上移/下移、左右滑入、放大进入、放大强调、删除线、红色高亮、先显后隐）
- **Auto-Animate**：`data-auto-animate` 跨页元素平滑变形（解析器支持无值布尔属性）
- **垂直子页**：`--` 分隔二维导航，与扁平页序、大纲、HUD、观众窗保持同步
- **代码逐行高亮**：`data-line-numbers="1-2|3|4"` 分步高亮
- **公式与图表**：KaTeX 数学公式、Mermaid 流程图、highlight.js 代码高亮（全部本地）
- **单页样式**：`<!-- .slide: ... -->` 逐页设置过渡、背景色/图、背景视频、iframe、背景过渡动画、自动翻页
- **自动播放**：整份 `autoSlide` 或单页 `data-autoslide`
- **搜索插件**：⌃⇧F 打开 Reveal 搜索，匹配高亮并回车循环跳转
- **总览与缩放**：HUD 总览按钮 / O；Reveal zoom 插件（Alt+点击）
- **导出**：PNG 逐页图片、PDF 整份导出（含垂直子页回归）
- **PDF 演示（P0/P1）**：可直接打开 `.pdf` 作为演示（PDFKit 渲染页面），复用集成演讲者界面、观众窗、HUD、黑屏、激光与画笔批注（旁车 `<pdf>.muyan-ink.json`）；支持 PDF 变化自动重载保留页码、HUD 页码 ▾ 书签/页面跳转菜单、每页备注旁车 `<pdf>.muyan-notes.json`、悬浮页面缩略图导航面板、PDF 全文搜索、导出带笔迹 PDF（保留原 PDF 矢量）；演示支持黑屏 B / 白屏 W、画笔撤销 Z / 重做 ⇧Z、白画布 ⌃⇧K、跨页淡入、激光外观（激光/圆点/圆环/自定义编辑器与配置导入导出）、局域网手机遥控（显示菜单「手机遥控…」：4 位口令 + 二维码 + 备注/计时同步 + SSE 实时推送）；PDF 大文件按需渲染与缓存淘汰；源 PDF 只读不修改
- **批注按页隔离并自动保存**：笔迹按页保存到 Markdown 旁的 `<文件名>.muyan-ink.json` 旁车文件（不修改 `.md` 源文件），下次开始演讲自动恢复；显示菜单 → 批注文件 可导出/导入 JSON、导出当前页含批注 PNG；「清除全部批注」同步删除旁车文件

### 集成演讲者界面（唯一演讲界面）
- 编辑器窗口即为演讲控制台：左侧提纲 + Markdown、中间预览、右侧 HUD
- HUD 工具栏一行四等分大按钮：**总览 / 画笔 / 激光 / 黑屏**（图标 + 文字 + 开启态高亮）
- 页码、计时（⏸ 暂停 / ↺ 重置 / ◎ 目标时长，超时变红）、可编辑备注、下一页缩略图、上一页/下一页/结束演讲
- **观众窗黑屏（B）**：只让观众窗变黑，本机预览/HUD 保持可见；黑屏期间冻结翻页、键盘、画笔、激光，恢复后回到原页
- **激光笔（L）**：带渐隐拖尾，同步观众窗
- **画笔批注（P）**：在预览画面按住拖动绘制，观众窗实时镜像；笔刷可选**圆珠笔**（实色圆头）或**荧光笔**（半透明宽笔画）；7 种颜色、3 档粗细，按笔画记忆；开启后 HUD 出现笔刷条，可**撤销上笔（Z）**、**清除本页**；显示菜单可「清除全部批注」
- 演讲中点击预览画面即可推进片段/翻页

### 观众窗
- 单屏：右上角 16:9 浮窗（不遮挡编辑器）；多屏：外接屏无边框全屏，支持显示器热插拔与按桌面/显示器移动
- **可直接操作**：左键/触屏点按下一页，右键上一页；方向键、空格、PageUp/PageDown、Home/End 导航；所有操作回传主演讲界面，编辑器、HUD、观众窗完全同步
- 窗口可自由移动桌面、切换全屏、退出/恢复

### 其他
- 简体中文 / English 双语界面，跟随系统语言可覆盖
- 浅色/深色外观、多种编辑器字号与行高
- 文件夹级 FSEvents 监听、自动保存、冲突提示横幅

## 技术栈

| 层 | 技术 |
|---|---|
| 语言 / 构建 | Swift 6（SwiftPM）、arm64、macOS 14+ |
| 界面 | AppKit（NSWindow / NSTextView / NSToolbar）、WKWebView |
| 幻灯片运行时 | Reveal.js 4.3.1（随 App 内嵌，含 highlight / math / notes / zoom / search 插件） |
| Markdown | cmark-gfm（`swift-cmark-gfm`）+ Yams（YAML frontmatter） |
| 公式/图表 | KaTeX 0.16.11、Mermaid 10.9.1、highlight.js |
| 其他 | FSEvents（C shim）、SkyLight 私有 API（桌面/显示器移动，dlsym 容错降级） |
| 分发 | SwiftPM release binary + 手工 .app bundle + ad-hoc 签名 + DMG（hdiutil） |
| AI 编程工具 | **Hermes Agent + deepseek-flash (DeepSeek Flash)** |

运行期**不访问网络**（背景 iframe 功能除外，由用户在文档中显式指定）。

## 安装（DMG）

1. 从 [Releases](https://github.com/zlizpro/muyan/releases) 下载最新 `Muyan-0.4.0-arm64.dmg`
2. 打开 DMG，把 **Muyan.app** 拖入 **Applications**
3. 首次启动若被 Gatekeeper 拦截（本应用为 ad-hoc 签名、未做 Apple 公证），在「应用程序」里**右键 → 打开**，或执行：

```bash
xattr -dr com.apple.quarantine /Applications/Muyan.app
```

当前 DMG 已带 Applications 快捷方式，拖入即完成安装。

## 从源码构建 / 打包

环境要求：macOS 14+、Apple Silicon、Xcode Command Line Tools（Swift 6）。

```bash
swift run                        # 开发运行
swift test                       # 单元测试（18 项）
bash Scripts/build_app.sh        # release 编译 + 打包 + ad-hoc 签名 + 安装到 /Applications
bash Scripts/make_dmg.sh         # 上一步 + 生成并校验 build/Muyan-0.4.0-arm64.dmg
```

- `Scripts/build_app.sh` 生成 `build/Muyan.app` 并复制到 `/Applications/Muyan.app`
- `Scripts/make_dmg.sh` 额外生成 UDZO 格式 DMG（内含 `Muyan.app` 与 `Applications` 链接）并执行 `hdiutil verify`

## 快捷键

| 键 | 作用 |
|---|---|
| ⌘N / ⌘O / ⌘S | 新建 / 打开 / 保存 |
| ⌘, | 设置 |
| ⌘⏎ | 开始 / 结束演讲（演讲界面集成在编辑器窗口内） |
| Esc | 结束演讲；本机全屏观众窗时先退出全屏 |
| ⌘0 | 显示编辑器窗口 |
| ⌘\\ | 切换分栏 |
| ⌘. | 焦点到预览 |
| ⌘⇧F | 演示库搜索 |
| ⌃⇧F | 在幻灯片中搜索（Reveal Search） |
| O | 总览模式 |
| B | 观众窗黑屏 / 恢复（黑屏时锁定导航） |
| L | 激光笔（演讲中） |
| P | 画笔批注（演讲中） |
| Z | 撤销上一笔批注（演讲中） |
| ← → ↑ ↓ / Space / PageUp / PageDown | 翻页（演讲中） |
| 观众窗内：左键 / 右键 | 下一页 / 上一页 |

## 项目结构

```
Sources/
├── FSEventsShim/            FSEvents C 封装（SDK 27 回调签名）
└── Muyan/
    ├── main.swift / AppDelegate.swift       入口 + 菜单
    ├── AppModel.swift                       Document + 演示状态 + 多窗协调
    ├── MarkdownPipeline.swift               YAML/frontmatter、--- 与 -- 分页、cmark-gfm→HTML
    ├── RevealJSBridge.swift                 Reveal 模板 + JS 桥（导航/片段/批注/激光/黑屏/搜索）
    ├── PreviewWebView.swift                 WKWebView 封装（消息桥、远程导航、预览模式）
    ├── EditorWindowController.swift         分栏编辑器 + 集成演讲者界面
    ├── PresentationHUD.swift                右侧 HUD（工具栏/计时/备注/下一页）
    ├── PresenterWindows.swift               观众窗（浮窗/全屏/显示器与桌面/悬停控件）
    ├── RevealCatalog.swift                  速查表目录（fragment/背景/Auto-Animate/代码行等）
    ├── RevealHelpWindow.swift               速查表窗口（⌘/）
    ├── MarkdownTextView.swift / MarkdownEditing.swift / MarkdownHighlighter.swift
    ├── DeckTemplates.swift / NewDeckSheet.swift / ThemeSheet.swift
    ├── DesktopSpaces.swift                  桌面枚举与移动（SkyLight）
    ├── LibrarySearchWindow.swift            全库搜索窗口
    ├── SettingsWindow.swift / SettingsStore.swift
    ├── WelcomeWindow.swift / EditorToolbar.swift / EditorStyle.swift
    ├── FileWatcher.swift / DeckHistory.swift / L10n.swift / DebugProbes.swift
Assets/SlideView/            Reveal.js 4.3.1 + 主题 + 插件 + KaTeX + Mermaid（内嵌离线）
Scripts/build_app.sh         release 构建 + .app 打包 + 签名 + 安装
Scripts/make_dmg.sh          DMG 打包 + 校验
Tests/                       MarkdownPipeline / 编辑 / 桥接单元测试
docs/                        ARCHITECTURE / CHANGELOG / PROGRESS / ROADMAP 等
```

## 文档

- 架构与数据流：[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 进度仪表盘：[docs/PROGRESS.md](docs/PROGRESS.md)
- 更新日志：[docs/CHANGELOG.md](docs/CHANGELOG.md)
- 路线图：[docs/ROADMAP.md](docs/ROADMAP.md)
- 第三方组件声明：[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## 参与贡献

欢迎感兴趣的朋友一起来增加新功能、完善程序！无论是功能建议、Bug 反馈、文档改进、UI 打磨、测试还是 Pull Request 都非常欢迎。

1. Fork 本仓库并创建功能分支
2. 提交 PR 前先跑 `swift test`
3. 较大的改动建议先开 Issue 讨论
4. 提交即表示你的贡献以本项目的 MIT License 授权

## License

- 项目代码采用 **MIT License**，见 [LICENSE](LICENSE)（Copyright © 2026 zlizpro）
- 内嵌第三方组件遵循各自许可证：Reveal.js / KaTeX / Mermaid（MIT）、highlight.js（BSD-3-Clause）、cmark-gfm（BSD-2-Clause）、Yams（MIT）等，详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## 已知限制

- 仅支持 macOS 14+、Apple Silicon（arm64）
- ad-hoc 签名，未做 Apple 开发者公证（首次启动需右键打开）
- 不实现多设备遥控（Multiplex）；背景 iframe 需要联网
