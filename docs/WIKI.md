# 幕演（Muyan）Wiki

> 本地优先的 Markdown 幻灯片 App · macOS · 纯 Swift + WKWebView 内嵌 Reveal.js
> 零 Node、零浏览器、完全离线。Slides are just Markdown.

## 快速索引

| 文档 | 内容 |
|---|---|
| [ARCHITECTURE.md](ARCHITECTURE.md) | 架构图、模块职责、数据流、关键决策 |
| [ROADMAP.md](ROADMAP.md) | 三梯队功能 backlog（带状态勾选） |
| [PROGRESS.md](PROGRESS.md) | 项目仪表盘：里程碑、功能矩阵、指标 |
| [CHANGELOG.md](CHANGELOG.md) | 按时间的功能/修复记录 |
| [MAINTENANCE.md](MAINTENANCE.md) | 文档更新规则（每完成一项必须同步） |

## 这是什么

- 写 `slides.md`，`---` 分页，`<!-- 备注 -->` 是演讲者备注
- 左边写、右边实时播；`⌘F` 观众窗、`⌘P` 演讲者窗（备注/下一页/计时器）
- 11 套 Reveal 主题 + 6 种换页动画，支持导入第三方主题 CSS
- 编辑器（写作面）与主题（放映面）彻底分离：编辑器永远是等宽 + 浅色纸感/深色

## 技术指纹

- Swift 6 / AppKit / SwiftPM，macOS 14+，arm64
- 渲染：swift-cmark-gfm（Markdown→HTML）+ Yams（frontmatter）+ Reveal.js 4.3.1（vendor 进 bundle）
- 热更新：NSTextView 300ms 防抖 + FSEvents 目录监听（双源）
- 光标跟随预览：`---` 分页索引器 → `Reveal.slide(i)`
- 配置：UserDefaults（`muyan.*`）；主题资产镜像到 `~/Library/Application Support/Muyan/reveal/`

## 当前状态

- 最新里程碑：**M1–M3 完成、M4 进行中**（欢迎页/示例/版本 0.4.0 已就位；Sparkle 待证书与 appcast）（编辑壳、三窗同步、备注双向、⌘E 快编、渲染全覆盖含 Mermaid、第三方声明）+ 编辑器第一/二/三梯队（状态栏/查找/快捷键/插入/拖图；点击跳源码/大纲/专注模式；frontmatter 补全/保存清理/拼写开关/大纲拖排）
- 单测：17/17；源码 ~5.9k 行；资产 ~5.7MB（含 mermaid 3.3MB）
- 导出：6 页 PDF/PNG 实测 2560×1440；最近文件与用户模板已接；演示流程收口为「开始演讲」一键（双屏自动分配/单屏降级/Esc 退出），结束后回到最后讲的一页，演讲者窗带下一页实时缩略图；多屏用无边框伪全屏避免本机黑屏；演讲者默认铺满本机屏，三个窗口独立关闭（最后关光才回编辑器）；放映期不隐藏鼠标；铺满的演示窗内提供可见关闭按钮与菜单入口；编辑器工具栏同一按钮可开始/结束演讲；默认「内建演讲模式」把讲者控制台并入编辑器窗口（预览铺满 + HUD 侧栏），演讲中可用 HUD 的「编辑本页/全文」或 ⌘E 直接改稿（页级编辑只动当前页、不跳页）
- 详见 [PROGRESS.md](PROGRESS.md)
