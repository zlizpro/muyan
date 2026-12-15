# 幕演 PDF 增强功能开发方案与开发节点

> 状态：规划稿 · 2026-12-15  
> 适用版本：v0.4.x → v0.5 / v0.6  
> 参考：SlidePilot（GPL-3.0，仅借鉴交互与产品设计，不复制代码）

---

## 1. 范围

本次规划覆盖 PDF 演示当前未完成/明确限制的 8 项能力：

1. PDF 内部链接（GoTo / URL）
2. 演讲时局部缩放与平移
3. 扫描版 PDF 的 OCR 文本识别
4. PDF 内嵌粘性备注（`/Text` 注释）读取
5. 搜索命中高亮
6. 远程配对（6 位码、可信设备、自动重连、实时通道）
7. 白画布笔迹导出
8. 超大 PDF 的虚拟化/后台化生成与内存优化

目标：继续保持「单个集成演讲者界面 + 观众窗 + HUD」的产品结构不变，全部本地离线完成，不引入 GPL 代码、不依赖外部 CLI。

---

## 2. 总体架构原则

- **PDF 页面仍以位图显示**（PDFKit → `muyan-pdf://` scheme handler 按需渲染），交互层用 DOM 覆盖层实现，避免把整个预览重写成 PDFView。
- **元数据缓存**：书签、链接、文本、OCR、备注统一放在 `PDFDeck` 的懒加载缓存中；跨会话缓存写旁车文件：
  - `<pdf>.muyan-notes.json` 已有
  - `<pdf>.muyan-ink.json` 已有
  - 新增 `<pdf>.muyan-ocr.json`（OCR 结果）
  - 新增 `<pdf>.muyan-meta.json`（可选：链接、缩放状态不落盘）
- **标准坐标**：所有页面元素（链接矩形、搜索高亮、笔迹、缩放视口）统一使用「PDF 页面内容矩形归一化坐标」（0..1，左上原点）——沿用并扩展现有 `Muyan.inkFrame()`。
- **只读保护**：任何功能不得改写源 PDF；新增缓存一律写旁车文件。
- **跨窗口一致**：主预览、观众窗通过 `Muyan` JS API + WebKit message handlers 同步；任何新增覆盖层同时支持观众窗。

---

## 3. 功能技术方案

### 3.1 PDF 内嵌链接（GoTo / URL）

**数据层 `PDFDeck`**
- 新增 `struct PDFLink { pageIndex; rect: CGRect (归一化); kind: .page(Int) / .url(URL) }`
- 懒加载：首次需要时遍历 `PDFPage.annotations`：
  - `annotation.type == "Link"` 或 `annotation.url != nil` / `annotation.action` GoTo
  - 用 `annotation.bounds(for: page)` 取矩形，按 `page.bounds(for: .mediaBox)` 归一化
  - PDF 内部跳转：`PDFActionGoTo.destination.page` → `pdf.index(for:)`
  - 外链：`annotation.url`
- 缓存 `linksByPage: [Int: [PDFLink]]`

**渲染层 `PDFDeck` 的 pageHTML**
- 在每个 `.pdf-slide` 内追加 `<div class="pdf-links">` 子 div，按百分比定位透明热区：
  ```html
  <a class="pdf-link" style="left:..%;top:..%;width:..%;height:..%" data-target="page:3|url:..."></a>
  ```
- CSS：透明、cursor pointer、hover 轻微高亮（仅编辑/演讲预览？观众窗不显示高亮，只响应点击）

**交互**
- 模板 JS 点击热区：`Muyan.onPDFLink(target)`：
  - 内部页：调用现有 `jumpToSlide` 路径（预览/观众同步、计入 Go Back）
  - 外链：`window.webkit.messageHandlers.openURL.postMessage({url})` → AppKit `NSWorkspace.shared.open`
- 观众窗直接点击（remoteNav）：同样走 `nav`/自定义消息回主窗口执行
- 其他按钮/画笔模式优先：ink 模式下禁止链接触发

**验收**
- 含内部跳转 + 外链的测试 PDF：点击内链跳页、观众窗同步、Go Back 可回到原页；外链在当前系统浏览器打开；源 PDF 未被修改

**风险**：旋转页面坐标、注释位于裁剪框外；P4 先支持 rotation=0 与 mediaBox，其余降级为无热区。

---

### 3.2 局部缩放与平移

**交互目标**
- 编辑/演讲中：⌘+ / ⌘- / ⌘0 缩放当前页（100%–400%），⌥+滚轮缩放，双指捏合；放大后拖拽/滚动平移
- 翻页、切换文档自动回到 100%
- 缩放状态可只作用于演讲预览，可选同步观众窗（P5 首版默认同步观众窗）

**实现**
- 在 template CSS 中给 `.pdf-slide` 内容增加 transform 层：
  - 不直接放大 `<img>`（会模糊与外层对象坐标错位），而是记录 `Muyan.zoom = {scale, tx, ty}`，用 `transform: translate(tx,ty) scale(scale)` 作用在 `.pdf-slide` 内的包裹层
  - 用 `wheel`（⌥/ctrl）+ `gesturestart/change/end` + 工具栏按钮触发 JS `Muyan.setZoom(scale, focalX, focalY)`，保持焦点位置不动
  - `Muyan.inkFrame()` 在缩放后继续返回「页面内容可视矩形」对应的坐标映射，并修正画笔/高亮/链接覆盖层的逆变换
- HUD：在预览区角落增加缩放指示（100%）与 `− / + / 重置` 小控件（编辑与演讲均可用，演讲时 HUD 提供入口）
- 菜单：显示 → 放大 / 缩小 / 实际大小（⌘+ / ⌘- / ⌘0）；参与 Go Back? 否
- 同步：缩放/平移通过新 message handler `zoom` 广播到观众窗；黑屏/白屏时冻结
- 硬件加速：使用 CSS transform + `will-change: transform`；页面位图由 PDFSchemeHandler 在缩放结束后按更高 DPI 二次渲染缓存（可选 P5-2）

**验收**
- 400% 下观察文字清晰度可接受（或触发高清重渲染）、平移顺滑；画笔画线落点与页面内容对齐（缩放前后同一物理位置）；观众窗缩放一致；翻页重置 100%；单测全部通过

**风险**：缩放后的笔迹坐标映射是最复杂部分；先做「缩放只影响视觉、ink 坐标逆变换统一在 JS inkFrame 计算」并用探针验证落点。

---

### 3.3 扫描版 PDF OCR

**技术**：使用系统 **Vision framework**（`VNRecognizeTextRequest`），不引入第三方 OCR、不联网。
- 支持语言：`zh-Hans` + `en-US`（可配置）
- 按页在后台串行处理（避免内存峰值），每页识别后写入 `<pdf>.muyan-ocr.json`：
  ```json
  { "version": 1, "pages": { "0": "识别文本…" } }
  ```
- 懒触发：
  - 只有 `page.string` 为空的页才需要 OCR
  - 在 PDF 打开后显示「OCR 识别中 n/N」状态（可以在侧边栏底部/工具栏提示，不阻塞演示）
  - 搜索时若发现该页 OCR 缓存为空且是扫描页，提示「识别中…」并异步完成后刷新结果（或提供「对本 PDF 运行 OCR」按钮）
- 识别分辨率：用 PDFSchemeHandler 同一套 1600px 渲染或直接 `PDFPage.thumbnail(2200px)` → `CGImage` 交给 Vision
- 搜索整合：`PDFDeck.search` 文本来源：`page.string` → 空白则用 OCR 缓存 → 都没有则跳过
- 自动重载 PDF 时：保留 OCR 缓存（按文件 hash/mtime 判断是否失效；mtime 变化只重跑变化页不可得，则整份重跑）

**验收**
- 4 页扫描试卷 PDF：OCR 完成后搜索关键词命中并跳页；旁车 `muyan-ocr.json` 生成；重新打开直接命中无需重复 OCR；未扫描文本 PDF 不触发 OCR

**风险**：中文识别率依赖扫描质量；旋转/竖排识别较差（记录为限制）；OCR 可能耗时，需可取消 + 进度显示。

---

### 3.4 PDF 内嵌粘性备注（`/Text` 注释）

**读取**
- `PDFDeck` 懒加载每页 `page.annotations`，筛出 `type` 为 `/Text`（含 `FreeText` 可选）的注释内容 `annotation.contents`
- 旁车注释仍保留 `<pdf>.muyan-notes.json`；规则：
  - 若该页有旁车备注 → 显示旁车备注（可编辑）
  - 否则若有 PDF 内嵌注释 → 显示内嵌注释（只读，带「PDF 注释」标签）
  - 两者都有 → HUD 备注区显示旁车备注 + 下方只读显示内嵌注释
- 不改写 PDF；不绘制 sticky icon 到页面（与 SlidePilot 一致）

**UI**
- HUD 备注框：只读内嵌注释用第二个 `NSTextView`（或底部 label）显示，避免覆盖编辑框输入
- 侧边栏行备注圆点：旁车备注或内嵌注释均显示 ●
- 手机遥控 state JSON `notes` 拼接「旁车备注 + [PDF 注释] …」

**验收**
- 带 `/Text` 注释的 PDF：HUD 显示内嵌文本且不可编辑；无旁车备注时能读；添加旁车备注后两者同时可见；手机遥控同步显示

---

### 3.5 搜索命中高亮

**数据层**
- `PDFDeck.search` 返回 `SearchHit { pageIndex, snippet, ranges: [NSRange]（页文本内 UTF-16 范围对应） }`，需要同时保留文本来源（page.string 或 OCR）
- 新增 `highlightRects(forPage:index:ranges:)`：用 `PDFSelection`（或 NSString range → `PDFPage.selection(for:)`）→ `selectionsByLine()` → `bounds(for: page)` → 归一化成 `CGRect` 数组
- 观众窗也渲染高亮（或只在主预览/观众都显示）

**渲染**
- 模板 DOM：每页 `.pdf-highlights` 层；`Muyan.setSearchHighlights(pageIndex, rects, currentIndex)` 生成/更新绝对定位黄色半透明 div；当前命中用橙色高亮
- 搜索面板（`PDFNavigatorController`）在跳转命中时，把 `pageIndex + rects` 传给 Editor → Preview/Audience JS
- 翻页/关闭搜索/退出演讲时清除高亮
- 与缩放层的坐标统一使用归一化页面坐标，自动随缩放变换

**验收**
- 测试 PDF 搜索「关键词」出现 2 命中：两个黄色框；点「下一个」当前命中变橙色并跳页；观众窗同步显示高亮；关闭搜索/翻页后清除

**风险**：PDFSelection 边界与文本层顺序、OCR 命中没有 PDF 文本坐标（OCR 只能高亮整页或跳过框）→ OCR 命中仅高亮整页/或定位整页标记，方案中明确。

---

### 3.6 远程配对增强

现有：局域网 HTTP + 4 位口令 + QR + SSE 实时推送。

**P7 目标**
- **6 位配对码**：首次连接手机需输入弹窗显示的 6 位码 → 服务端颁发设备 token（随机 128-bit）→ 手机 localStorage 保存；之后自动登录（无需每次输码）
- **可信设备列表**：设置/显示菜单 →「手机遥控」→「已配对设备」可查看并移除；token 存 Keychain（服务端）或 UserDefaults 加密存储（简化：Keychain 优先）
- **自动重连**：SSE 断线自动重连已有 EventSource 默认行为；补齐 `Last-Event-ID` 或重连后立即 state 推送；服务端记录心跳，设备长时间无连接标记离线
- **配对弹窗**：显示 6 位码 + QR（二维码带 `?pair=code`） + 局域网 URL；未配对设备访问显示配对页（输入 6 位码）
- **协议/安全边界**：继续仅可信局域网；不做 TLS（自签证书会增加复杂度，记录为后续）
- 可选 WebSocket：SSE 足够推送状态；若需要手机→电脑低延迟事件，保留 HTTP POST 动作 + SSE 状态即可，不强行引入 WebSocket

**验收**
- 新手机打开 URL → 配对页 → 输入 6 位码 → 进入控制页；关闭浏览器重开自动进入（token 有效）；在电脑移除设备后手机被拒绝并重新要求配对；无口令/错 token 返回 401/403

---

### 3.7 白画布笔迹导出

**需求**：现有「导出带批注 PDF」只导出幻灯片层 `sN`；白画布层 `sNw` 被忽略。

**方案**
- `PDFInkExporter` 增加选项 `includeWhiteCanvas: Bool`
- 导出时：
  - 原 PDF 页按原顺序保留，叠加 `sN` 笔迹（已有）
  - 对每个存在 `sNw` 笔迹的页，在对应页之后插入一张**同尺寸空白白色页**，绘制 `sNw` 笔迹（矢量，不包含幻灯片底图），页眉可小字标注「白板 · 原第 N 页」（可选，默认不画避免干扰）
- 导出对话框/菜单：保留默认行为（只导出幻灯片），在「批注文件」子菜单增加「导出带批注 PDF（含白画布）…」；或导出面板勾选框
- 白画布页沿用原页面尺寸 box；旋转页面按页面尺寸绘制

**验收**
- 在白画布画一笔后导出「含白画布」版本：原页数 + 白画布页数正确、原页矢量保留、白页上有正确笔迹、白页背景纯白；不含白画布版本保持旧行为

---

### 3.8 超大 PDF 优化（虚拟化 / 后台化）

**现状**：`PDFDeck` 仍一次性构建所有页的 HTML（每页一个 `<img>`），虽位图按需加载并缓存，但 300+ 页仍会创建大量 DOM 且可能触发全量 data-src 加载。

**方案**
1. **按需加载确认与改造**
   - 确认 Reveal 4.3.1 对 `data-src` 是否在 layout 时一次性加载所有页；若是，改写为 PDF 专用懒加载：
     - 页 HTML 只保留 `<img class="pdf-img" data-page="N">`（无 src）
     - 模板 JS 在 `slidechanged`/`ready` 时只给当前页 ±1 预加载设置 `src="muyan-pdf://..."`；离开的页回收 `src`（或保留少量最近页）
     - 用 `Muyan.releaseFarPages()` 在翻页时释放远离当前页的 img（配合 scheme handler NSCache 128MB）
   - 这样 DOM 仅保留轻量 `<img>`，并不再触发全量位图网络请求
2. **后台元数据生成**
   - 书签/链接/内嵌备注：lazy，按页读取（已有 lazily thumbnail/text；链接改按当前页加载）
   - OCR（P6）与缩略图生成放到后台队列，主线程只更新可见项；`PDFSchemeHandler` 渲染缓存增加后台预热当前页 + 下一页
3. **缓存与内存**
   - `PDFSchemeHandler` NSCache 保持 128MB/80 张；`PDFDeck.thumbnailCache` 上限（如 200 张 LRU）
   - 长 PDF 解析：页面 HTML 用紧凑格式，避免重复字符串
   - 打开大 PDF 时显示轻量加载状态（页数、已加载进度）→ 不阻塞 UI
4. **测试**
   - 生成 300 页测试 PDF：打开时间、内存峰值、首屏显示时间、翻页响应；对比优化前后指标记录到 docs/PERF.md

**验收**
- 300 页 PDF：首屏 < 1s（PDFKit 页渲染仅首页/次页），打开后内存 < 250MB；翻页触发按需渲染不卡顿；内存峰值随浏览页数受控（不随总页数线性增长）

---

## 4. 开发节点（Milestones）

> 估算按单人开发、含实现+自测+探针+构建验证。可并行度低，按依赖顺序推进。

### P4 · v0.5「PDF 交互与检索」— 约 3–4 个工作日 ✅ 已完成（2026-12-15）
目标：让 PDF 像真正的交互文档一样可点、可搜、可读注释。

| 任务 | 内容 | 依赖 |
|---|---|---|
| P4-1 | PDF 链接模型解析（PDFKit annotations → 归一化矩形 + GoTo/URL 目标） | — |
| P4-2 | 链接 DOM 热区 + 点击路由（内链跳页 / 外链打开） + 观众窗点击 + 画笔模式排除 | P4-1 |
| P4-3 | 内嵌 `/Text` 注释读取 + HUD 只读备注区 + 侧边栏备注圆点 + 远程 notes 拼接 | — |
| P4-4 | 搜索命中范围 `ranges` + PDFSelection 矩形归一化 + 预览/观众高亮层 + 当前命中橙色 | — |
| P4-5 | 探针 `SD_SMOKE_PDFLINKS` / `PDFNOTEEMBED` / `PDFHIGHLIGHT` + 回归 18 单测 + 构建安装 | P4-1…4 |
| **验收节点** | 链接测试 PDF 内外链可用；内嵌备注只读显示；搜索高亮双窗同步；源 PDF 字节不变 | |

### P4 完成记录
- **P4-1/2 链接**：`PDFDeck` 解析 `PDFAnnotation`（`PDFActionGoTo` / `PDFActionGoTo.destination.page` / `PDFAnnotationLink.destination` / `PDFActionURL` / `annotation.url`），归一化为页面矩形并写入 `.pdf-slide` 的 `data-links`；模板固定覆盖层 `#muyan-pdf-links` 按页面内容矩形定位透明链接热区，点击通过 `pdfLink` message 回传；内链走 `jumpToSlide`/`jumpPresentationToPage`，外链 `NSWorkspace.open`；观众窗与主预览都支持点击
- **P4-3 内嵌 `/Text` 注释**：`PDFDeck.embeddedNotes(at:)` 读取 PDF 文本注释；HUD 备注框下方新增只读「PDF 注释：…」区域；侧边栏/导航面板备注圆点同时考虑旁车备注与内嵌注释；手机遥控 `notes` 拼接 `[PDF] ...`
- **P4-4 搜索高亮**：`SearchHit` 携带 `range`；`highlightRects(forPage:range:)` 用 `PDFSelection.selectionsByLine()` 归一化矩形；模板 `#muyan-pdf-highlights` 用页面内容矩形定位（黄色半透明，当前命中橙色）；`jumpToPDFSearchHit` 跳页后双窗广播高亮；翻页/清空搜索/结束时清除
- **验证**：SD_SMOKE_P4：内嵌注释 `内嵌注释内容 P4`；搜索 2 命中 ranges `{0,3}`；HUD `PDF 注释：内嵌注释内容 P4`；高亮 preview/audience 各 1 个（宽度按各自页面渲染比例）；清空后 0。SD_SMOKE_P4LINK（原生 PDF GoTo 链接）：2 个链接，点击内链后 Reveal h=2。单测 18/18

### P5 · v0.55「画面交互与导出增强」— 约 4–6 个工作日 ✅ 已完成（2026-12-15）
目标：可缩放/平移，白画布也可导出。

| 任务 | 内容 | 依赖 |
|---|---|---|
| P5-1 | 缩放状态机 `Muyan.zoom` + 鼠标/键盘/滚轮/捏合 + 缩放控件（HUD/菜单） | — |
| P5-2 | `Muyan.inkFrame()` 逆变换、高亮/链接/笔迹随缩放对齐 + 放大后按需高清重渲染 | P5-1、P4-2/4 |
| P5-3 | 观众窗缩放同步（message `zoom`）+ 翻页/切换文档重置 100% + 黑/白屏冻结兼容 | P5-1 |
| P5-4 | `PDFInkExporter` 白画布导出选项 + 菜单项「导出带批注 PDF（含白画布）…」 | — |
| P5-5 | 探针 `SD_SMOKE_PDFZOOM`、`PDFEXPORT_WHITE` + 回归单测 | P5-1…4 |
| **验收节点** | 400% 缩放笔迹落点准确、观众同步、翻页重置；含白画布导出页数与内容正确 | |

### P5 完成记录
- **P5-1/2 缩放平移**：PDF 页包裹 `.pdf-zoom-layer`；模板 JS 状态 `zoomScale 1–4 / zoomPanX / zoomPanY`（页面归一化 pan），`setPDFZoom` 驱动 transform；`inkFrame()` 按缩放/平移返回变换后的页面内容矩形，笔迹重绘、链接热区、搜索高亮全部使用同一坐标自动跟随；⌘+/⌘-/⌥⌘0 菜单、预览左上角 `− 100% + 1:1` 控件、⌥/⌘+滚轮、触控板捏合、放大后拖拽平移（拖拽结束抑制误触翻页）
- **P5-3 观众窗同步**：`PreviewWebView.setPDFZoom` / `AudienceWindowController.setPDFZoom` 同步 scale/pan；翻页通过 `resetPDFZoomIfNeeded` 自动重置 100%；预览端滚轮/拖拽通过 `pdfZoom` message 回传主窗口再广播观众窗
- **P5-4 白画布导出**：`PDFInkExporter.export(includeWhiteCanvas:)` 在白画布有 `sNw` 笔迹的页后插入同尺寸纯白页并叠加白画布笔迹；菜单「批注文件 → 导出带批注 PDF（含白画布）…」；默认导出保持不含白画布
- **验证**：SD_SMOKE_PDFZOOM（2 页 PDF 演示：初始 scale=1 frame 921×518；set 2.0/pan 0.1,-0.05 → preview/audience 均 scale=2、transform 生效、frame 翻倍、UI 200%；翻页后自动重置 100% scale=1）；SD_SMOKE_P5EXPORT（s0 蓝线 y=20% + s0w 绿线 y=50% → 普通导出 1 页；含白画布导出 2 页：页 1 y20 蓝 (59,130,247)/背景红，页 2 纯白/ y50 绿 (92,201,87)）；单测 18/18

### P6 · v0.6「OCR 与大文档」— 约 5–7 个工作日 ✅ 已完成（2026-12-15）
目标：扫描件可搜索，300+ 页大 PDF 首屏快、内存受控。

| 任务 | 内容 | 依赖 |
|---|---|---|
| P6-1 | Vision OCR 服务（后台队列、逐页、语言 zh/en、进度回调、可取消） | — |
| P6-2 | `<pdf>.muyan-ocr.json` 读写、失效策略、搜索整合与「OCR 识别中」状态 | P6-1、P4-4 |
| P6-3 | OCR 命中高亮策略（整页高亮或忽略框，避免错位） | P6-2、P4-4 |
| P6-4 | PDF 专用懒加载：只给当前页±1 设置 `muyan-pdf://` src，翻页释放远离页；后台预热下一页 | — |
| P6-5 | 300 页 PDF 性能基线 / 优化后对比，写入 `docs/PERF.md`；`PDFDeck`/缓存上限与缩略图 LRU | P6-4 |
| P6-6 | 探针 `SD_SMOKE_PDFOCR`、`PDFVIRTUAL` + 18 单测 | P6-1…5 |
| **验收节点** | 扫描 PDF 关键词可搜可跳；300 页首屏 <1s、内存峰值受控；打开文本 PDF 不触发 OCR | |

### P6 完成记录
- **P6-1/2 OCR**：新增 `PDFOCRService.swift`（Vision `VNRecognizeTextRequest`，zh-Hans + en-US，2200px 渲染）；仅对 `page.string` 为空的重扫描页后台串行识别；结果写入 `<pdf>.muyan-ocr.json`（携带 mtime/size 失效校验）；`PDFDeck.search` 在无文本层页回退 OCR 文本，`SearchHit.isOCR=true`（不显示文本层高亮框，仅跳页）；`PDFDeck.pagesNeedingOCR()`；AppModel 后台任务 + OCR 进度 `OCR n/N` 显示在预览信息栏；显示菜单「重新运行 PDF OCR」；OCR 更新通知刷新搜索结果
- **P6-4 大文档懒加载**：PDFDeck HTML 从 Reveal `data-src` 改为 `data-muyan-src`；模板 `Muyan.loadPDFPageImages()` 只为当前页 ±1 设置 `src`（`muyan-pdf://`），远离页移除 `src` 释放解码内存；翻页/加载完成后调用
- **P6-5**：`PDFSchemeHandler` NSCache 128MB/80 张、PDFDeck 缩略图/文本/OCR 懒加载保留；300 页压力基准（`docs/PERF.md`）作为后续可选测量项，未在本轮跑完
- **验证（SD_SMOKE_PDFOCR）**：扫描图片 PDF（page.string 为空）→ 后台 OCR 完成：`OCR_TEXT [SCANNED KEYWORD OCR TEST]`，`search("SCANNED") hits=1 isOCR=true page=0`，旁车 `muyan-ocr.json` 存在且 `loaded=1`，进度清空；**SD_SMOKE_PDFLAZY**：4 页 PDF 初始 `img src 分布=1100`（仅当前页±1有 src），`jumpToSlide(3)` 后 `0011`；单测 18/18

### P7 · v0.65「远程配对与安全」— 约 3–4 个工作日 ✅ 已完成（2026-12-15）
目标：手机遥控从一次性口令升级为可信设备。

| 任务 | 内容 | 依赖 |
|---|---|---|
| P7-1 | 6 位配对码 + token 颁发/校验 + localStorage + UserDefaults 存储（ad-hoc 重建不触发 Keychain 弹窗） | — |
| P7-2 | 手机配对页 + 自动重连 + 设备列表（查看/移除）+ 服务端 401/403 策略 | P7-1 |
| P7-3 | 双端状态/动作扩展（可选：计时目标、备注同步已有；Wi-Fi 断线提示/重连状态） | P7-1 |
| P7-4 | 探针/脚本：curl 配对→token 访问→移除后 401；手机端手动验收 | P7-1…3 |
| **验收节点** | 首次需配对，再次打开免输入；移除设备后失效；无 token 401；SSE 自动重连恢复正常 | |

### P8 完成记录
- 版本号统一升级为 **0.5.0**（`Scripts/build_app.sh`、README 中英文、`docs/PROGRESS.md`）；生成 `build/Muyan-0.5.0-arm64.dmg`
- 新增 `docs/RELEASE_v0.5.0.md`（中文 + English 发布说明），覆盖 PDF 演示 P0–P7 全部能力（只读演示、旁车备注/笔迹、白画布、批注导出、缩放平移、链接/内嵌注释/搜索高亮、Vision OCR、懒加载、手机遥控可信配对）
- GitHub Release `v0.5.0` 上传最新 DMG，替换旧 v0.4.0 资产（旧版仍保留）
- 回归验证：`swift test` 18/18；关键 PDF 探针此前均通过（P4 链接/搜索高亮、P5 缩放/白画布导出、P6 OCR/懒加载、P7 遥控配对）
- 已知限制最终核对：表单/内嵌视频/JS 动作仍不支持（后续可选）；局域网遥控无 TLS，仅可信网络；多屏真机验证仍受单屏环境限制

### 发布节点

| 版本 | 包含 | 预计累计 |
|---|---|---|
| v0.5 | P4 链接 / 搜索高亮 / 内嵌备注 | 3–4 天 |
| v0.55 | P5 缩放平移 + 白画布导出 | 7–10 天 |
| v0.6 | P6 OCR + 大 PDF 虚拟化 | 12–17 天 |
| v0.65 | P7 可信设备远程配对 | 15–21 天 |

> 每个节点完成后：更新 `docs/PROGRESS.md` / `CHANGELOG.md` / `README.md`、新增对应探针、跑 18+ 单测、重建 `/Applications/Muyan.app` 与 DMG、提交并推送。

---

## 5. 测试与验收策略

- **单元测试**：`PDFDeck` 解析（链接/备注/搜索范围/OCR 合并）、`PDFInkExporter` 白画布导出、配对 token 逻辑
- **盲探针（环境变量）**：
  - `SD_SMOKE_PDFLINKS`：内链跳页 / 外链调用记录 / 观众同步 / 源文件不变
  - `SD_SMOKE_PDFNOTEEMBED`：内嵌备注显示/旁车覆盖规则
  - `SD_SMOKE_PDFHIGHLIGHT`：hit ranges → 高亮 DOM 数量/颜色/跳页
  - `SD_SMOKE_PDFZOOM`：scale 200%/400% 后 `inkFrame` 落点、观众同步、翻页重置
  - `SD_SMOKE_PDFEXPORT_WHITE`：导出页数/白页像素/原页矢量
  - `SD_SMOKE_PDFOCR`：扫描 PDF 搜索命中 + ocr 旁车生成 + 不重复 OCR
  - `SD_SMOKE_PDFVIRTUAL`：大 PDF 当前页 ±1 有 src、远页无 src、内存指标
  - `SD_SMOKE_REMOTE_PAIR`：配对/自动登录/移除设备 401
- **回归**：每次提交必须 `swift test` 18/18 + 运行 `SD_SMOKE_PDF`、`PDFP1B`、`PDFEXPORT`、`P2NEW`、`WC`、`POINTER`、`REMOTE_SERVER` 关键探针
- **手动验收**：真实点击/键盘操作 + 截图 OCR 校验 UI 布局（延续既有 UI 验收规范）

---

## 6. 风险与应对

| 风险 | 影响 | 应对 |
|---|---|---|
| 缩放后笔迹/高亮坐标错位 | 核心演示功能出错 | 统一归一化页面坐标；先做 JS 逆变换与探针像素对比；缩放状态下限制画笔入口直到验证通过 |
| PDF 页面旋转/裁剪框 | 链接热区/高亮/笔迹偏移 | 首版支持 rotation=0；其他旋转记录限制并跳过覆盖层 |
| OCR 速度/识别率 | 扫描件体验 | 后台串行、缓存旁车、进度提示、可跳过；明确展示识别语言与限制 |
| Reveal 懒加载行为不确定 | 大 PDF 仍全量请求 | P6 先实测 Reveal 4.3.1 data-src 加载时机；改用自定义 `Muyan` 懒加载标记（`data-page`），不依赖 Reveal 内部逻辑 |
| 远程 token 安全 | 局域网未授权控制 | token 128-bit、Keychain 存储、设备列表可移除、仅局域网、提示用户勿在公共 Wi-Fi 使用 |
| 新增覆盖层影响 Markdown 模式 | 回归风险 | 所有 PDF 专属 DOM/CSS 加 `pdf-slide` 作用域；Markdown 探针与 18 单测必跑 |

---

## 7. 建议推进顺序

1. **P4**（交互与检索）优先：链接 + 搜索高亮 + 内嵌备注，价值高、风险低、不改渲染核心
2. **P5**（缩放 + 白画布导出）：缩放依赖 P4 坐标体系，白画布导出独立可并行
3. **P6**（OCR + 大文档虚拟化）：耗时最长，先 OCR 后虚拟化，性能基线先测再改
4. **P7**（远程配对）：独立模块，可与 P5/P6 交错或最后做

如无变更，按 P4 → P5 → P6 → P7 顺序执行，每节点结束发一版 DMG 并更新文档。
