# 幕演 PDF 演示功能 · 开发方案

> 状态：P0 已完成并参照 SlidePilot 打磨（2026-12-15）；P1/P2 待排期  
> 参考资料：SlidePilot-Universal（GPL-3.0，仅借鉴产品交互，不复制代码）

## 1. 目标

让幕演直接打开 PDF 并作为幻灯片演示，复用现有唯一的「集成演讲者界面」与观众窗：

- 打开 `.pdf`（菜单、拖入/`open -a Muyan deck.pdf`、命令行路径）
- 编辑器窗口进入 PDF 模式：隐藏 Markdown 源码/大纲，预览区展示 PDF 页面
- 开始演讲（⌘⏎）后：预览 + 右侧 HUD + 观众窗 + 页码/下一页缩略图
- 直接复用：翻页（点击/键盘/观众窗操作）、黑屏（只黑观众窗并冻结）、激光笔、画笔批注（按页、旁车 JSON 自动保存）、计时、观众窗移动/全屏/热插拔、PNG/PDF 导出
- PDF 文件本身**只读**（不会被保存逻辑改写）

## 2. 技术分析

### 2.1 可复用系统库（零新增依赖）

| 技术 | 用途 | 现状 |
|---|---|---|
| **PDFKit** | 打开 PDF、页数、按页渲染、书签大纲（`PDFOutline`）、文本/注释读取（`PDFAnnotation` / `PDFSelection`） | 项目已 import PDFKit（导出 PDF 用 `PDFDocument`/`PDFPage`） |
| **CoreGraphics / AppKit** | `PDFPage.thumbnail(of:for:)` → `NSImage` → `NSBitmapImageRep` → PNG | 已使用 |
| **WebKit / WKWebView** | 现有 Reveal 模板渲染图片页、画笔 canvas、激光拖尾、黑屏覆盖层 | 已使用 |
| **FSEvents**（已有 shim） | PDF 重新编译后的自动刷新（P1） | 已有 FileWatcher |
| **现有导出链路** | `EditorWindowController.exportSlides` 通过 WKWebView 快照导出 PNG/PDF | 已使用 |

结论：**P0 不需要引入任何第三方库**，PDF 打开/渲染全部由 PDFKit 完成。

### 2.2 可选库评估

| 方案 | 评估 |
|---|---|
| **PDFKit 页渲染 → Reveal 图片 deck**（P0 选用） | 改动最小；直接复用全部演示界面/同步/批注逻辑；缺点是页面是位图（按高分辨率渲染保证清晰），无 PDF 链接。 |
| PDFKit 原生 `PDFView` 显示 + 自定义覆盖层（P2） | 矢量清晰度/缩放最好；但预览与观众窗的同步、画笔坐标、HUD 都要另写一套，成本高。 |
| PDF.js（WKWebView 内嵌 JS） | 额外 JS 体积、字体/离线资产复杂，且与现有 Reveal 桥重复，不选。 |
| Poppler / mutool CLI | 外部进程依赖、分发复杂，不选。 |

### 2.3 参考项目：SlidePilot-Universal

- 平台 macOS 26+ / iPadOS 26+，SwiftUI + PDFKit，面向 LaTeX Beamer PDF
- 亮点：PDF 自动刷新、PDF 书签大纲/缩略图/全文搜索、每页备注/画笔、幕布（黑/白/冻结）、指针外观、导出带笔迹 PDF、远程控制
- **License：GPL-3.0** ⚠️ 幕演是 MIT：只借鉴功能设计与快捷键习惯，不复制其代码/资源；如需引用其实现思路会在本文档注明来源，不产生代码级复制

## 3. 架构设计（P0 实现路径）

```
AppModel.openPDF(url)
   └─ PDFDeck(url)                      ← 新增：PDFKit 读取 + 逐页渲染 PNG（内存 base64）
        └─ MarkdownDeck(config, slides)  ← 复用现有 Slide 结构（每页一个 .pdf-slide 图片页）
Document(kind: .pdf, pdfDeck: PDFDeck)  ← Document 增加 pdfDeck / isPDF
   ├─ EditorWindowController (PDF 模式：隐藏左栏，预览显示 PDF 页)
   ├─ PreviewWebView / Reveal 模板     ← 新增 .pdf-slide CSS 适配任意页面比例
   ├─ PresentationHUD                  ← 完全复用（页码/计时/下一页/画笔/激光/黑屏）
   ├─ AudienceWindowController         ← 完全复用（观众窗同步、双向操作）
   └─ 旁车批注 JSON（<pdf>.muyan-ink.json）← 复用现有批注保存
```

### 3.1 PDFDeck（`Sources/Muyan/PDFDeck.swift`）

- `PDFDocument(url:)` 打开；失败或 0 页返回 nil
- 逐页：`page.thumbnail(of:for:.mediaBox)` 以长边 1600px 渲染 → PNG → base64 data URI
- 每页生成：
  ```html
  <div class="pdf-slide"><img src="data:image/png;base64,..." alt="PDF page N"></div>
  ```
- Deck 配置：`width:1280, height:720, margin:0, center:false, transition:none, backgroundTransition:none, theme:black, progress:true, slideNumber:false`
- 不修改 PDF；页面比例不同由 CSS `object-fit:contain` 居中留黑

### 3.2 Document / AppModel

- `Document` 增加 `let pdfDeck: PDFDeck?`、`var isPDF: Bool`、`save()` 对 PDF 直接返回 false（防止把空文本写进 PDF）
- `AppModel.openFolder()` 支持选 `.pdf`；`openPath()` 识别 `.pdf`；新增 `openPDF(url)`
- `applyNote` / `externalFileChanged` 对 PDF 跳过（P0 不做 PDF 备注/自动刷新）

### 3.3 编辑器与演讲模式（EditorWindowController）

- `isPDFMode` 时：隐藏左侧大纲/源码（`leftPane`），`textView` 只读且置空，预览全宽显示 PDF
- 演讲进入/退出：`enterPresentationMode` 保持左栏隐藏、HUD 悬浮在预览右侧；退出后仍隐藏左栏
- `renderToPreview` 使用 `doc.deck`（PDF 时来自 PDFDeck，不调用 MarkdownPipeline）
- `save()` 在 PDF 模式下不执行
- `outline`（页面列表）与备注编辑在 P0 暂不可用；P1 再补

### 3.4 复用与后续扩展

| 阶段 | 功能 | 依赖 |
|---|---|---|
| P0（本轮） | 打开 PDF → 集成演讲界面演示（预览/观众窗/HUD/画笔/激光/黑屏/页码/翻页/观众窗直接操作） | PDFKit + 现有全部模块 |
| P1 | 左侧 PDF 页缩略图列表、每页备注（旁车 `<pdf>.muyan-notes.json`）、PDF 变化自动 reload、导出带笔迹 PDF | PDFOutline/PDFAnnotation、FSEvents |
| P2 | PDF 书签大纲/全文搜索（PDFSelection）、白屏 W、redo、独立白画布、跨页淡入 | PDFKit、现有 Reveal 模板 |
| P3 | 指针外观、远程遥控（类 SlidePilot Remote） | 新模块 |

## 4. 风险与注意

1. **PDF 大文件内存**：把所有页面 PNG base64 塞进一个 HTML 载荷，页数多/分辨率高时内存大；P0 取长边 1600px，P1 改为按需渲染与缓存
2. **页面比例**：PDF 可能是 4:3 / 16:9 / A4；Reveal 固定 16:9 舞台内用 `object-fit:contain` 适配，留黑边；笔迹坐标目前按整个 webview 归一化，预览与观众窗宽高比不一致时存在对位偏差（P1 改为按实际页面矩形映射）
3. **只读保护**：任何保存路径都必须挡在 PDF 模式之外（Document.save / Editor.save / autosave / external change）
4. **License**：不引入 SlidePilot 的 GPL 代码；所有实现独立编写
5. **PDF 特性限制**：PDF 内嵌视频/链接/动画不支持；仅静态页面 + 幕演自己的画笔/激光/黑屏覆盖层

## 5. P0 验收标准

- 菜单/命令行打开 `.pdf` 进入 PDF 模式，预览显示第 1 页
- ⌘⏎ 开始演讲：HUD 页码 `1/N`、下一页缩略图显示第 2 页；`→` / 点击推进；观众窗同步页面
- 激光笔、画笔批注（按页隔离、旁车 JSON 自动保存/恢复）、黑屏（只黑观众窗并冻结翻页）在 PDF 页面工作
- `.pdf` 文件内容不被修改（mtime/内容不变）
- 原有 Markdown 功能回归通过（18 单测）
