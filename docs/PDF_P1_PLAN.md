# 幕演 PDF 演示 · P1 开发计划与进度

> 参考：SlidePilot（GPL-3.0，仅借鉴产品交互，不复制代码）  
> 日期：2026-12-15

## P1 目标（对照 SlidePilot）

| # | 功能 | SlidePilot 对应 | 状态 |
|---|---|---|---|
| P1-1 | PDF 每页备注（HUD 可编辑，旁车 `<pdf>.muyan-notes.json` 自动保存/读取；PDF 重载保留） | NOTES | ✅ 已完成 |
| P1-2 | PDF 书签大纲 + 页面跳转菜单（HUD 页码旁 ▾；书签层级 + 全部页面） | LAY-06 / LAY-12 | ✅ 已完成 |
| P1-3 | PDF 变化自动重载并保留当前页 | DOC-08 | ✅ 已完成（P0 打磨） |
| P1-4 | 页面缩略图导航面板（点击跳页/当前页高亮） | LAY-06 / LAY-11 | ✅ 已完成（悬浮面板；显示菜单「PDF 页面缩略图」/ HUD 页码 ▾ →「页面缩略图…」） |
| P1-5 | 导出带笔迹 PDF（保留原 PDF 矢量） | DRAW-10 | ✅ 已完成（CoreGraphics 原页矢量 + 笔迹叠加；菜单「批注文件 → 导出带批注 PDF…」） |
| P1-6 | PDF 全文搜索（PDFSelection） | LAY-06 | ⏳ P2 |

## 本轮已完成内容

### P1-1 PDF 备注 sidecar
- `PDFDeck` 增加 `notesByPage`，`deck` 改为按需构建（Slides 的 notes 注入备注文本，不重渲染页面位图）
- 旁车文件：`<pdf>.muyan-notes.json`（`{"1": "..."}` 形式；空则删除）
- `AppModel.applyNote` 在 PDF 模式下写入 `PDFDeck.notesByPage` + 保存旁车，不触碰 PDF
- 打开 PDF 自动读取旁车备注；PDF 自动重载时保留备注
- HUD 备注框在 PDF 模式恢复可编辑（不再禁用）

### P1-2 PDF 书签 / 页面跳转
- `PDFDeck` 递归读取 `PDFOutline` → `outlineEntries`（标题、页码、层级）
- `AppModel.pdfJumpMenuItems()`：书签条目（按层级缩进） + 分隔线 + 全部页面
- HUD 页码旁新增 `▾` 按钮：点击弹出跳转菜单，选择即跳页（PPT/演讲模式均可）；无书签的 Markdown 文档自动隐藏
- 跳转走主预览 `Reveal.slide(index)`，观众窗/HUD 自动同步

## 验证（SD_SMOKE_PDFP1）

```
P1_OPEN        : outline=2 menu=7（4 页 + 2 书签 + 分隔）
P1_HUD         : notesEditable=true pageJumpVisible=true
P1_NOTES       : fileExists=true deckNotes=["这是第二页备注"] hudNotes=[这是第二页备注]
P1_JUMP        : h=3（跳至第 4 页）
P1_REOPEN_NOTES: ["这是第二页备注"]（重新打开 PDF 备注恢复）
```

## P1-4 / P1-5 完成记录

### P1-4 PDF 页面缩略图导航面板
- 新增 `PDFNavigatorController.swift`：悬浮 NSPanel（224×540，可缩放），NSTableView 行显示页面缩略图（长边 360px）+ 「第 N 页」+ 备注圆点 ●
- 当前页高亮并自动滚动；点击行跳转主预览（编辑/演讲均同步观众窗/HUD）
- `PDFDeck` 缓存小尺寸 `pageImages`（360px）供缩略图使用；不重复渲染大图
- 入口：显示菜单「PDF 页面缩略图」；演讲中 HUD 页码 `▾` 菜单顶部「页面缩略图…」；关闭面板可再用入口打开

### P1-5 导出带笔迹 PDF（保留矢量）
- 统一**画笔坐标映射**：新增 `Muyan.inkFrame()`；画笔坐标从「整窗口归一化」改为「当前幻灯片/PDF 页面实际内容矩形归一化」：
  - PDF 页：取 `.pdf-slide img` 的 `object-fit: contain` 内容矩形（去掉黑边/letterbox）
  - Markdown：取 `.reveal .slides` 舞台矩形
  - 预览窗口、观众窗、导出三处坐标统一，跨宽高比不再错位
- 新增 `PDFInkExporter.swift`：用 CoreGraphics 创建新 PDF，逐页 `drawPDFPage` 保留原矢量页面，再按页叠加侧车笔迹（颜色/粗细/荧光笔透明度/圆头线帽）；无笔迹时直接复制原 PDF
- 菜单「批注文件 → 导出带批注 PDF…（PDF 演示）」，默认文件名 `<原名>-annotated.pdf`，导出后 Finder 定位文件
- 验证（SD_SMOKE_PDFEXPORT）：2 页红/绿 PDF，在页 1 画蓝色横线（y=0.25）→ sidecar 坐标 0.1998,0.2481…；导出 2 页；渲染检测：页 1 y=25% 像素 (59,130,247) 蓝色、角落红；页 2 全绿
- 验证（SD_SMOKE_PDFP1B）：打开 3 页 PDF → 到第 2 页 → 打开缩略图面板 `visible=true rows=3 sel=1`；跳页 → `sel=2`；关闭 → `visible=false`

## 下一步（P2）

1. PDF 全文搜索（PDFSelection）并在搜索结果中跳转
2. 白屏 W、redo、独立白画布、跨页淡入
3. 指针外观 / 远程遥控（SlidePilot Remote 类）
