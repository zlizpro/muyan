# 幕演 PDF 演示 · P2 开发计划与进度

> 参考：SlidePilot（GPL-3.0，仅借鉴产品交互，不复制代码）  
> 日期：2026-12-15

## 本轮已完成（P2 核心）

| # | 功能 | SlidePilot 对应 | 状态 |
|---|---|---|---|
| P2-1 | PDF 全文搜索（PDFKit `page.string` 提取 + 跨页匹配，缩略图面板搜索框 + 结果列表 + 「下一个」循环 + 点击结果跳页） | LAY-06 搜索 | ✅ |
| P2-2 | 白屏 W（观众窗白色幕布，只白观众窗、冻结翻页；HUD「白屏」按钮 / 显示菜单 / W 键；与黑屏互斥） | CURTAIN 白幕 | ✅ |
| P2-3 | 画笔重做 ⇧Z（按页 redo 栈；HUD 画笔栏「重做」按钮 / 显示菜单 / ⇧Z；撤销/重做同步观众窗与旁车） | DRAW-05 Redo | ✅ |
| P2-4 | 白画布（每页独立白色画布，独立笔迹层，可切换回当前页） | DRAW-04 White Canvas | ✅ 已完成 |
| P2-5 | 跨页淡入 / 激光外观 / 手机遥控 | TRANS / POINTER / Remote | ✅ 已完成 |
| P2-6 | 大 PDF 内存优化（自适应分辨率） | PRE-02 | ✅ 基础完成（按页数 1600/1200/1000px） |

## P2-1 PDF 全文搜索
- `PDFDeck` 初始化时用 `PDFPage.string` 提取每页文本（扫描件无文本层返回空），提供 `search(_:limit:)`：
  - 大小写不敏感；每页可返回多处匹配；返回 `SearchHit { pageIndex, snippet }`（前后约 24/34 字符上下文，最多 100 条）
- `PDFNavigatorController` 顶部新增搜索框 + 「下一个」按钮 + 结果计数：
  - 未输入 = 页面缩略图模式（原功能）；输入后 = 搜索结果列表（缩略图 + 「第 N 页 · 片段」）
  - 回车跳转第一个结果；「下一个」循环跳转；点击结果跳页；自动同步当前页选择
- 入口：显示菜单「PDF 全文搜索…」；演讲中 HUD 页码 `▾` 菜单顶部「搜索 PDF…」；打开面板并聚焦搜索框
- 验证（SD_SMOKE_P2NEW）：2 页文本 PDF 搜索「关键词」→ hits=2 pages=[0,1]；UI `rows=2 hits=2 first=0 status=[2 个结果 · 第 1/2 个]`；下一个 → h=1

## P2-2 白屏 W
- Reveal 模板：`html.muyan-whiteout body::after` 白色全屏遮罩；JS `Muyan.setWhiteout`，导航键冻结条件加入 `whiteout`
- `AppModel.isWhitedOut` / `toggleWhiteout()`：仅黑/白观众窗，演讲者预览与 HUD 保持可见；与 blackout 互斥（进入白屏会先关黑屏，反之亦然）；进入时释放激光/画笔
- 入口：演讲中按 **W**；HUD 工具行第 5 个按钮「白屏」（68×60，激活显示「恢复」）；显示菜单「白屏 / 恢复（W）」
- 验证：editor preview `locked=true`（不遮盖），audience `{blackout:false, whiteout:true}`；HUD `恢复:68x60:state1`

## P2-3 画笔重做 ⇧Z
- 模板 JS：新增 `inkRedoBySlide` 按页 redo 栈；`undoInk` 把弹出的笔画压入 redo；`redoInk` 弹回；新笔画完成时清空该页 redo；`clearPageInk/clearInk/loadInkMap` 同步清空
- `PreviewWebView.redoInk` → `EditorWindowController.redoInk` → `AppModel.redoInk`
- 入口：演讲中 **⇧Z**（Z 仍撤销）；HUD 画笔栏「重做」按钮；显示菜单「重做上一笔批注（⇧Z）」；撤销/重做均广播观众窗并写入批注旁车
- 验证：画 2 笔 → undo `1` → redo `2`

## P2-4 白画布（SlidePilot DRAW-04）
- Reveal 模板新增 `#muyan-whiteboard` 全屏白底层（z-index 99996，位于幻灯片之上、画笔层 99997 之下）；`html.muyan-whitecanvas` 显示
- 每页两个画笔层：普通 `sN` 与白画布 `sNw`；白画布激活时 `Muyan.inkKey()` 自动带 `w` 后缀，笔迹互不混合；撤销/重做/清页都按当前可见画布操作
- 同步：`whiteCanvas` 状态通过 `PreviewWebView.setWhiteCanvas`/`AudienceWindowController.setWhiteCanvas` 广播，`inkRedraw` 消息带 `white` 标记，观众窗按 `sNw` 重绘；实时笔画走 `drawInk` 直接同步
- 入口：演讲中按 **⌃⇧K**；HUD 画笔栏新增「白画布」开关（pushOnPushOff，`whiteCanvas=1`）；显示菜单「白画布（⌃⇧K）」
- 旁车 JSON 增加 `s0w` 等白画布键；导出带批注 PDF 只取 `sN`（白画布笔迹不混入 PDF）
- 验证（SD_SMOKE_WC）：开启后 editor/audience 均 `muyan-whitecanvas`、`wb=block`、`key=s0w`；画一笔 n=1、旁车含 s0w；关闭回到 `key=s0` n=0；再开 n=1；undo 0 → redo 1；快照角落 (255,255,255) 白色

## P2-5 跨页淡入 / 激光外观 / 手机遥控
### 跨页淡入
- 显示菜单新增「跨页淡入（0.4s）」开关（UserDefaults `muyan.crossfade`）；开启后 `RevealJSBridge.loadCall` 强制注入 `transition: fade`（`fade` 0.4s），作用于 Markdown 与 PDF 演示；切换即时重渲染预览
- 验证：默认 `transition=slide` → 开启 `fade` → 关闭 `slide`

### 激光外观（指针外观）
- 模板新增激光样式 class：`pointer-dot`（18px 黑芯白边圆点）、`pointer-ring`（30px 红色圆环）；默认红色激光
- 预览与观众窗同步（`PreviewWebView.setLaserStyle` / `AudienceWindowController.setLaserStyle`），设置存 `muyan.laserStyle`
- 入口：显示菜单 →「激光外观 ▸ 红色激光 / 白色圆点 / 红色圆环」（带勾选状态）
- 验证：dot → preview/audience 均 `pointer-dot 18px`；ring → 均 `pointer-ring 30px`；默认恢复 14px

### 手机遥控（局域网 HTTP）
- 新增 `RemoteControlServer.swift`（Network.framework NWListener，无第三方库）：默认端口 8765，提供手机浏览器控制页 `/` 与状态/动作 API：
  - `/api/state` 返回 `{presenting, slide, total, black, white, whiteCanvas}`
  - `/api/next` `/prev` `/back` `/black` `/white` `/whitecanvas` `/start` `/end`
  - 手机页面：上一页/下一页/返回上页/白画布/黑屏/白屏/结束演讲，800ms 轮询状态
- 入口：显示菜单「手机遥控…（局域网）」；开启后弹窗显示 `http://<局域网IP>:8765` 并可复制链接；再次点击停止
- 安全提示：仅用于可信局域网，无密码保护
- 验证：启动演讲后 curl 实测 state slide=1/total=3 → next slide=2 → next slide=3 → prev slide=2 → white=true/false → `/` 返回 HTML → end presenting=false

## P2-6 大 PDF 内存优化
- `PDFDeck` 自适应页面渲染分辨率：≤60 页 1600px；61–150 页 1200px；>150 页 1000px（缩略图固定 360px）
- 后续 P3：按需/渐进式页面位图渲染（大文件进一步降内存）

## 下一步（P3）

1. 大 PDF 渐进式/按需渲染与位图缓存淘汰
2. 远程遥控增强（配对/密码、二维码、备注与计时同步）
3. 指针编辑器（自定义形状/颜色/大小）
