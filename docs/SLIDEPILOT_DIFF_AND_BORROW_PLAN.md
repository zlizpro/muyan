# SlidePilot 核对与借鉴计划（2026-12-16）

参考：https://github.com/SlidePilot/SlidePilot-Universal （GPL-3.0，仅借鉴产品思路与交互，不复制代码/资源）。
核对版本：main `95c596f`（App 2.2 准备，最新 Release 2.1）。

## 核对结论（差异摘要）

| 领域 | SlidePilot | 幕演 |
|---|---|---|
| 平台 | macOS 26 / iPadOS 26 / iOS 26，SwiftUI 原生 | macOS 14+，AppKit + WKWebView + Reveal |
| 输入 | PDF（Beamer 优先） | Markdown（可编辑）+ PDF 只读（PPTX 规划中） |
| 架构 | Core / Rendering / RemoteProtocol 多层纯逻辑包 + actor + Swift Testing + CI | 单 target，18 项单测 + DebugProbes |
| 窗口 | 多 PDF 多窗口、完整屏幕策略状态机 | 单文档（已拍板），单屏浮窗 / 多屏全屏 |
| 演讲者布局 | 4 种布局、3 槽位可换、可保存每文档布局 | 固定集成 HUD（预览 + 备注 + 下一页） |
| 导航 | 列表/网格/大纲 + 统一搜索框 + Beamer 帧 + Go Back | 书签/缩略图侧栏 + 独立搜索 + Go Back + OCR |
| 缩放 | 100–500%，三端同步，可见区域高清重绘 | 100–400%，双窗同步，缓存图放大（清晰度待升） |
| 计时 | 时钟/秒表/倒计时、自动开始、多级警告 | 秒表 + 目标变红（大按钮） |
| 幕布/控场 | 黑幕/白幕 + Freeze F + Break 倒计时互斥 | 黑屏/白屏 |
| 备注 | 富文本 RTF、Split Notes（半页）、帧共享、内嵌注释 | 纯文本备注、内嵌 `/Text` 只读 |
| 持久化 | 统一 companion + `.slidepilot` + 孤立数据管理 + 书签 | 旁车 notes/ink/ocr JSON |
| 远程 | Apple 设备互控，加密 + Bonjour + Keychain + 指针/缩放/计时 | 任意手机浏览器 HTTP/SSE + 6 位配对 token |
| 指针/笔迹 | 7 种指针 + 自定义；真实 PDF ink 注释导出 | 激光/自定义外观；导出 PDF 叠画（含白画布页） |
| 工程 | 功能 ID 目录、ADR、键位规则、快照/UI 测试 | CHANGELOG/PROGRESS + 探针 |

## 幕演保留的优势
- Markdown 编辑 + Reveal：KaTeX、Mermaid、highlight.js、fragment、Auto-Animate、纵向子页、主题/模板。
- 任意手机浏览器免装 App 遥控（含鸿蒙/Android）。
- PDF Vision OCR + 搜索高亮 + 链接热区 + 内嵌注释。
- MIT、macOS 14+、完全本地离线、免费。

## P9 · 演讲控制力（第一批）— ✅ 已完成（v0.6.0）
- [x] P9-1 Freeze Screen（F）：观众冻结在当前页，演讲者继续操作；解除后同步当前页/笔迹；HUD 大按钮 + 显示菜单 + 手机状态字段。
- [x] P9-2 Break 倒计时：HUD 大按钮菜单 5/10/15/30/自定义分钟；观众窗黑底大倒计时；Space/Return/Esc 结束；与黑/白/冻结互斥。
- [x] P9-3 统一输入上下文：HUD 备注/搜索框/弹窗输入时禁用 B/W/L/P/F 等 plain 快捷键，Esc 不结束演讲；抽出 `isTextInputActive()`。
- [x] P9-4 演示期间防息屏：IOKit `NoDisplaySleep` 断言，演讲/观众窗可见时持有，结束释放。
- [x] P9-5 验证：`SD_SMOKE_FREEZE` / `SD_SMOKE_BREAK` / `SD_SMOKE_INPUTCONTEXT` / 单测 + 打包发布。

## P9b · 演讲控制力（第二批）— ✅ 已完成（v0.6.1）
- [x] 计时器升级：时钟 + 秒表/倒计时模式、首次翻页自动开始、分级警告色、显示大小设置；手机可设置时间。
- [x] 高清缩放重渲染：缩放停止后按当前倍率重渲染可见页/区域，替代缓存图放大；手机远程缩放。
- [x] 结束页：最后一页后的“End of presentation / 演示结束”下一页占位。

## P10 · 数据与文档体验
- [x] 统一 `.muyan` 数据包导出/导入（notes/ink/ocr/settings）+ 已存文档数据管理/孤立数据清理。（v0.6.2）
- [x] PDF Split Notes：按页内关键字/设置切出观众半区与备注半区；笔迹坐标以观众半区为基准。（v0.6.4，菜单选备注在右/左/上/下半）
- [x] 导航器升级：浮动面板新增 列表/网格 切换（NSCollectionView 缩略图网格）+ 单输入框（数字=页码回车跳转；其他=全文搜索带 OCR/高亮）；大纲保留在主窗口侧边栏；⌘G 快捷键未单独绑定（v0.6.7）
- [x] Beamer 帧分组：识别连续 overlay 页，⇧→/⇧← 按帧跳转，同帧共享备注。（v0.6.5，文本层包含度≥85%）
- [x] 导出真实 PDF ink annotations 选项（v0.7.0：每笔一条 PDFAnnotationInk，白画布追加白页）。
- [x] 远程增强：手机指针、缩放、设置计时（v0.6.3）。
- [x] 远程 token 安全：10 分钟限时配对码 + 刷新配对码菜单 + `/api/rotate` 令牌轮换 + 配对限流 5 次/分钟（v0.6.6）；Keychain 迁移待 Developer ID 正式签名后再做，避免 ad-hoc 重签弹窗。

## 工程横切
- [x] 拆出 `MuyanCore` 库（PresentationTimerModel + RemotePairingPolicy/PairingAttemptLimiter）+ `MuyanCoreTests` 纯逻辑单测；HUD 与 RemoteControlServer 已改用（v0.7.0）。
- [ ] 继续拆 `MuyanRendering` / `MuyanRemote`（当前渲染/网络仍在 App 目标，后续渐进迁移）。
- [x] 新增 `.github/workflows/ci.yml`：push/PR 跑 `swift test` + `swift build -c release`（v0.7.0）。
- [x] 关键回归探针进 CI：`Scripts/regression.sh`（13 项：单测 + 10 个 GUI 探针 + 实时遥控配对/轮换 + fixture），CI 在 release build 后执行（v0.7.1）。
- [ ] 功能稳定 ID + ADR 记录关键决策（待后续）。
- [ ] 清理 README 手机遥控旧 `?k=` 段落；补充 P7 token 流程说明。
- [ ] Developer ID 签名/公证与沙盒评估（公开分发）。

## 原则
- 不复制 SlidePilot GPL 代码、SwiftUI 组件、图标或文档文本。
- 主要操作必须在 HUD/工具栏有可见标签按钮，快捷键作为补充。
- 每次改动跑 `swift test` + 探针，同步 CHANGELOG/PROGRESS 并推送。
