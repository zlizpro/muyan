import Foundation

/// Catalog of Reveal.js features with ready-to-insert markdown/HTML snippets.
/// Powers the Reveal cheat-sheet window (⌘/), the `/` slash menu and the
/// Insert ▸ Reveal submenu. Snippets use ⟪cursor⟫ to mark the caret spot.
struct RevealEntry: Identifiable {
    let id: String
    let category: String
    let title: String
    let detail: String
    let snippet: String
}

enum RevealCatalog {
    static let cursorToken = "⟪cursor⟫"

    static let categories: [String] = [
        L10n.t("全部", "All"),
        L10n.t("分页与备注", "Slides & Notes"),
        L10n.t("动画", "Fragments & Transitions"),
        L10n.t("背景", "Backgrounds"),
        L10n.t("布局", "Layout"),
        L10n.t("公式·图表·代码", "Math, Diagrams, Code"),
        L10n.t("全局配置", "Deck Settings"),
    ]

    static let entries: [RevealEntry] = [
        RevealEntry(id: "slide-break", category: L10n.t("分页与备注", "Slides & Notes"),
                    title: L10n.t("分页符", "Slide break"),
                    detail: L10n.t("单独一行三个减号，切到下一页", "Three dashes on their own line start a new slide"),
                    snippet: "\n---\n\n⟪cursor⟫"),
        RevealEntry(id: "speaker-note", category: L10n.t("分页与备注", "Slides & Notes"),
                    title: L10n.t("演讲者备注", "Speaker note"),
                    detail: L10n.t("只显示在演讲者控制台，观众看不到", "Shown only in the presenter console"),
                    snippet: "\n<!-- 备注：⟪cursor⟫ -->\n"),
        RevealEntry(id: "fragment", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("片段动画（点击出现）", "Fragment (click to reveal)"),
                    detail: L10n.t("每点一次/按一次方向键出现一项", "Appears on each click / arrow press"),
                    snippet: "<span class=\"fragment\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "fragment-index", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("分步编号片段", "Fragment with index"),
                    detail: L10n.t("用 data-fragment-index 控制出现顺序", "Control reveal order with data-fragment-index"),
                    snippet: "<span class=\"fragment\" data-fragment-index=\"1\">⟪cursor⟫第二段</span>"),
        RevealEntry(id: "slide-transition", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("单页换页动画", "Per-slide transition"),
                    detail: L10n.t("覆盖全局 transition，可选 slide/fade/zoom/convex/concave/none", "Override the deck transition for this slide only"),
                    snippet: "\n<!-- .slide: data-transition=\"zoom\" -->\n⟪cursor⟫"),
        RevealEntry(id: "bg-color", category: L10n.t("背景", "Backgrounds"),
                    title: L10n.t("单页背景色", "Slide background color"),
                    detail: L10n.t("给当前页设置纯色背景", "Solid background for this slide"),
                    snippet: "\n<!-- .slide: data-background=\"#111827\" -->\n⟪cursor⟫"),
        RevealEntry(id: "bg-image", category: L10n.t("背景", "Backgrounds"),
                    title: L10n.t("单页背景图", "Slide background image"),
                    detail: L10n.t("图片放在文档旁 assets/，使用相对路径", "Image in assets/ next to the deck"),
                    snippet: "\n<!-- .slide: data-background-image=\"assets/bg.jpg\" data-background-size=\"cover\" -->\n⟪cursor⟫"),
        RevealEntry(id: "bg-gradient", category: L10n.t("背景", "Backgrounds"),
                    title: L10n.t("渐变背景", "Gradient background"),
                    detail: L10n.t("linear-gradient 纯 CSS 渐变", "CSS linear-gradient background"),
                    snippet: "\n<!-- .slide: data-background-gradient=\"linear-gradient(135deg, #0f172a, #1e3a8a)\" -->\n⟪cursor⟫"),
        RevealEntry(id: "columns", category: L10n.t("布局", "Layout"),
                    title: L10n.t("两栏布局", "Two columns"),
                    detail: L10n.t("左右两栏并排，可直接在栏内写 Markdown", "Two side-by-side columns; markdown works inside"),
                    snippet: "\n<div style=\"display:flex; gap:32px; align-items:flex-start;\">\n<div style=\"flex:1\">\n\n⟪cursor⟫左栏内容\n\n</div>\n<div style=\"flex:1\">\n\n右栏内容\n\n</div>\n</div>\n"),
        RevealEntry(id: "columns-3", category: L10n.t("布局", "Layout"),
                    title: L10n.t("三栏布局", "Three columns"),
                    detail: L10n.t("三列等宽布局", "Three equal columns"),
                    snippet: "\n<div style=\"display:flex; gap:24px; align-items:flex-start;\">\n<div style=\"flex:1\">\n\n⟪cursor⟫第一栏\n\n</div>\n<div style=\"flex:1\">\n\n第二栏\n\n</div>\n<div style=\"flex:1\">\n\n第三栏\n\n</div>\n</div>\n"),
        RevealEntry(id: "callout", category: L10n.t("布局", "Layout"),
                    title: L10n.t("提示框", "Callout box"),
                    detail: L10n.t("带强调色左边框的半透明提示块", "Tinted callout block with an accent border"),
                    snippet: "\n> **提示：** ⟪cursor⟫这里写重点\n"),
        RevealEntry(id: "math-inline", category: L10n.t("公式·图表·代码", "Math, Diagrams, Code"),
                    title: L10n.t("行内公式", "Inline math"),
                    detail: L10n.t("用 $...$ 包裹 KaTeX 公式", "Wrap KaTeX math in $...$"),
                    snippet: "$⟪cursor⟫E = mc^2$"),
        RevealEntry(id: "math-block", category: L10n.t("公式·图表·代码", "Math, Diagrams, Code"),
                    title: L10n.t("块级公式", "Display math"),
                    detail: L10n.t("居中显示的公式块", "Centered display equation"),
                    snippet: "\n$$\n⟪cursor⟫\\int_0^1 x^2\\,dx = \\frac{1}{3}\n$$\n"),
        RevealEntry(id: "mermaid", category: L10n.t("公式·图表·代码", "Math, Diagrams, Code"),
                    title: L10n.t("Mermaid 图", "Mermaid diagram"),
                    detail: L10n.t("本地渲染流程图/时序图/甘特图", "Locally rendered flowcharts, sequence diagrams…"),
                    snippet: "\n```mermaid\ngraph TD\n  A[开始] --> B[⟪cursor⟫步骤]\n  B --> C[结束]\n```\n"),
        RevealEntry(id: "code-block", category: L10n.t("公式·图表·代码", "Math, Diagrams, Code"),
                    title: L10n.t("代码块（高亮）", "Highlighted code block"),
                    detail: L10n.t("标注语言后本地 highlight.js 自动高亮", "Highlighted locally by highlight.js"),
                    snippet: "\n```swift\n⟪cursor⟫print(\"Hello Muyan\")\n```\n"),
        RevealEntry(id: "config", category: L10n.t("全局配置", "Deck Settings"),
                    title: L10n.t("frontmatter 配置", "Frontmatter settings"),
                    detail: L10n.t("theme / transition / slideNumber / autoSlide 等放在文档开头 --- 之间", "theme / transition / slideNumber / autoSlide at the top of the deck"),
                    snippet: "---\ntheme: white\ntransition: slide\nslideNumber: c/t\nautoSlide: 0\n---\n\n⟪cursor⟫"),
    ]

    static func entry(id: String) -> RevealEntry? {
        entries.first { $0.id == id }
    }

    /// Snippet with the cursor marker removed and the caret offset inside it.
    static func prepared(_ entry: RevealEntry) -> (text: String, caret: Int) {
        let raw = entry.snippet
        if let r = raw.range(of: cursorToken) {
            let before = String(raw[..<r.lowerBound])
            let after = String(raw[r.upperBound...])
            return (before + after, (before as NSString).length)
        }
        return (raw, (raw as NSString).length)
    }
}
