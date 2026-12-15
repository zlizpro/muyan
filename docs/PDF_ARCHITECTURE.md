# 幕演 PDF 演示 · 开发框架与模块契约

配套方案：[PDF_PRESENTATION_PLAN.md](PDF_PRESENTATION_PLAN.md)

## 文件清单（P0）

| 文件 | 类型 | 职责 |
|---|---|---|
| `Sources/Muyan/PDFDeck.swift` | 新增 | `PDFDeck(url:)`：PDFKit → 逐页 PNG → `MarkdownDeck`（图片页）；`pageCount`、`isValid` |
| `Sources/Muyan/AppModel.swift` | 修改 | `Document` 增加 `pdfDeck/isPDF` 与 `deck` 分流；`openPDF(url:)`、`openFolder/openPath` 支持 `.pdf`；`save/applyNote/externalFileChanged` 对 PDF 保护 |
| `Sources/Muyan/EditorWindowController.swift` | 修改 | `isPDFMode`：隐藏左栏、源码只读、`renderToPreview` 使用 `doc.deck`、`save()`/`focusEditorForLiveEdit` 保护、演讲进出保持 PDF 布局 |
| `Sources/Muyan/RevealJSBridge.swift` | 修改 | CSS：`.pdf-slide` 全幅居中 `object-fit:contain`，`section:has(.pdf-slide)` 去 padding |
| `Scripts/build_app.sh` | 修改 | `Info.plist` 增加 PDF 文档类型（Viewer / Alternate） |
| `docs/RELEASE` / `README` | 后续 | P0 完成并验证后更新 |

## PDFDeck 契约

```swift
import AppKit
import PDFKit

final class PDFDeck {
    let url: URL
    let pageCount: Int
    let deck: MarkdownDeck
    init?(url: URL, maxDimension: CGFloat = 1600)
}
```

- 输入：任意可被 PDFKit 打开的 PDF（非加密/无密码；加密 PDF 打开失败则返回 nil）
- 输出：`MarkdownDeck`，`slides.count == pageCount`
- 每页 HTML：
  ```html
  <div class="pdf-slide"><img src="data:image/png;base64,..." alt="PDF page N"></div>
  ```
- 配置：`width=1280, height=720, margin=0, center=false, transition=none, backgroundTransition=none, theme=black, progress=true, slideNumber=false`
- 不写文件、不联网、不修改 PDF；页面图像缓存于内存（`PDFDeck` 生命周期内）

## 模板 CSS 契约（RevealJSBridge）

```css
.reveal .slides section:has(.pdf-slide) { padding: 0 !important; top: 0 !important; }
.pdf-slide { position:absolute; inset:0; display:flex; align-items:center; justify-content:center; background:#000; }
.pdf-slide img { width:100%; height:100%; object-fit:contain; display:block; }
```

## 文档模型

```swift
final class Document {
    let pdfDeck: PDFDeck?          // 非 nil 即 PDF 文档
    var isPDF: Bool { pdfDeck != nil }
    var deck: MarkdownDeck { pdfDeck?.deck ?? MarkdownPipeline.render(text: text) }
    func save() -> Bool { if isPDF { return false } ... }
}
```

不修改 PDF 的保障点：
- `Document.save()`、`EditorWindowController.save()`、自动保存全部在 PDF 模式早退
- `externalFileChanged()` 跳过 PDF（P1 再实现 PDF 变化热重载）
- 标题栏/状态栏显示文件名与「PDF」提示（后续可加）

## 复用模块接口（无需修改）

- `PreviewWebView.push(deck:)`：图片页 Reveal deck 正常加载/翻页
- `PresentationHUD`：页码、下一页缩略图（下一张 PDF 页图片）、计时、画笔/激光/黑屏
- `AudienceWindowController`：`reload(document:)` 与 `goTo(index)` 使用 `doc.deck` 的图片页
- 批注旁车：`inkSidecarURL` 对 `deck.pdf` → `deck.muyan-ink.json`
- `exportSlides(asPDF:to:)`：快照的是当前预览 webview，PDF 页导出同样受益

## P0 测试计划（探针）

环境变量 `SD_SMOKE_PDF=1`：
1. 用 AppKit 生成 3 页测试 PDF（PDFDocument/PDFPage image 绘制）到 `/tmp/muyan_pdf_test.pdf`
2. `AppModel.openPath` 打开 → 断言 `document.isPDF == true`
3. 断言 `deck.slides.count == 3`，预览 `Reveal.getTotalSlides() == 3`，`.pdf-slide img` 数量 == 1（当前页 DOM）
4. 开始演讲：`audienceWindow` 页码同步；`advancePresentation()` 两次：预览/观众 `h/v` 从 0→1→2
5. 黑屏：预览保持可见，观众 black=true，翻页被冻结
6. 激光/画笔：画笔在 PDF 页画一笔 → 旁车 `muyan_pdf_test.muyan-ink.json` 生成且 PDF 文件字节不变
7. Markdown 模式回归：重新打开现有示例 `.md` → 左栏恢复可见、deck 为 Markdown 页数（单测 18/18 通过）
