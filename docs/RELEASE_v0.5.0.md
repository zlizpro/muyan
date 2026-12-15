# 幕演 Muyan v0.5.0 · 简体中文

> 新增 **PDF 演示**：在同一个纯本地、无浏览器依赖的 macOS 演示 App 里，直接打开 PDF 并拥有完整演讲体验。

**下载**：`Muyan-0.5.0-arm64.dmg`（macOS 14+ · Apple Silicon arm64）

## 这个版本新增了什么

### PDF 演示（P0–P3）
- 打开 `.pdf` 即进入只读演示模式，全宽预览、隐藏 Markdown 工具栏
- PDF 每页生成封面图片页，复用现有演讲链路：观众窗同步、集成 HUD 演讲者控制台、计时器、下一页缩略图、黑屏/白屏、激光、画笔批注、白画布、跨页淡入
- 每页独立备注（写 `<pdf>.muyan-notes.json`，不改写源 PDF）
- PDF 书签大纲 / 缩略图侧边栏（顶栏「缩略图」按钮 / 显示菜单）
- 文件变化自动重载并保留当前页；只读提示与状态栏
- 大 PDF 自适应分辨率；`muyan-pdf://` 按需渲染 + NSCache 缓存

### PDF 交互与检索（P4）
- **PDF 链接**：内部跳转链接、外部 URL 链接点击热区与页面内容对齐；观众窗可点；画笔模式下禁点
- **内嵌 `/Text` 注释**：HUD 备注框下方只读显示「PDF 注释：…」，备注圆点同步
- **搜索命中高亮**：黄色高亮框，当前命中橙色；预览 + 观众窗同步；翻页自动清除

### 画面交互与导出增强（P5）
- **缩放与平移**：100%–400%；⌘+ / ⌘- / ⌥⌘0，或预览左上角 `− 100% + 1:1` 控件；⌥/⌘+滚轮、触控板捏合；放大后拖拽平移
- 笔迹、链接热区、搜索高亮坐标随缩放对齐；观众窗同步缩放；翻页自动重置
- **导出带批注 PDF** 保留原 PDF 矢量页并叠加页内笔迹；新增「导出带批注 PDF（含白画布）…」在对应页后追加纯白页 + 白画布笔迹

### 扫描件 OCR 与大文档（P6）
- 扫描版 PDF 自动在后台用系统 **Vision OCR**（简体中文 + 英文）识别，无需联网
- 识别结果缓存 `<pdf>.muyan-ocr.json`（mtime/size 失效校验）；OCR 页面可全文搜索
- 预览信息栏显示 `OCR n/N` 进度；显示菜单「重新运行 PDF OCR」
- 大 PDF 图片懒加载：仅为当前页 ±1 挂载位图，远离页释放解码内存

### 手机遥控可信配对（P7）
- 6 位配对码 + 二维码；扫码首次自动配对，或打开局域网地址手动输入
- 配对后颁发随机设备 token（localStorage），再次打开免输入
- 未授权 / 错误配对码返回 401 / 403；移除设备后立即失效
- 显示菜单「已配对遥控设备…」查看并移除设备
- 手机端控制：翻页、返回上页、白画布、计时、黑/白屏、结束演讲；备注与计时同步；SSE 自动重连

## 系统要求
- macOS 14 Sonoma 或更新版本
- Apple Silicon（arm64）

## 安装
1. 下载 `Muyan-0.5.0-arm64.dmg`
2. 打开 DMG，将 `Muyan.app` 拖入「应用程序」
3. 首次打开如遇 Gatekeeper 提示：右键 → 打开（应用为 ad-hoc 签名、非 App Store 分发）

## 开源协议
MIT License · 详见仓库 `LICENSE`

---

# Muyan v0.5.0 · English

> Adds **PDF presentation**: open a PDF directly in the same fully local, browser-free macOS presentation app with the full presenting experience.

**Download**: `Muyan-0.5.0-arm64.dmg` (macOS 14+ · Apple Silicon arm64)

## Highlights

### PDF Presentation (P0–P3)
- Open `.pdf` in read-only presentation mode with full-width preview; Markdown toolbars hidden
- Reuses the entire presentation chain: audience window, HUD presenter console, timer, next-slide thumbnail, black/white screens, laser, ink, white canvas, crossfade
- Per-page notes in `<pdf>.muyan-notes.json` (source PDF untouched)
- PDF outline / thumbnail sidebar; auto-reload on file change keeping the current page
- Adaptive resolution + `muyan-pdf://` on-demand page rendering with NSCache

### Interaction & Search (P4)
- **PDF links**: internal jumps and external URLs aligned to page content, clickable in preview and audience window
- **Embedded `/Text` annotations** shown read-only in the HUD
- **Search hit highlights** synced to preview + audience, cleared on slide change

### Zoom / Pan & Export (P5)
- Zoom 100%–400% with ⌘+/⌘-/⌥⌘0, preview controls, wheel/pinch, drag to pan; ink/links/highlights stay aligned; audience mirrors zoom
- Export annotated PDF (vector pages preserved) and export with white-canvas pages appended

### OCR & Large PDFs (P6)
- On-device Vision OCR (Simplified Chinese + English) for scanned pages, cached in `<pdf>.muyan-ocr.json`
- Lazy page images: only current page ±1 loaded

### Trusted Phone Remote (P7)
- 6-digit pairing code + QR; token stored in localStorage; 401/403 enforcement; paired-device manager; SSE auto-reconnect

## Requirements
- macOS 14+ · Apple Silicon (arm64)

## Install
Open the DMG and drag `Muyan.app` into Applications (ad-hoc signed; right-click → Open on first launch if prompted).

## License
MIT
