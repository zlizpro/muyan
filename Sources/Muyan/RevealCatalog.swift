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
        L10n.t("图片排版", "Image Layout"),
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
        RevealEntry(id: "img-center", category: L10n.t("图片排版", "Image Layout"),
                    title: L10n.t("图片居中放大", "Centered large image"),
                    detail: L10n.t("图片占页面约 70% 宽，自动居中，圆角描边", "About 70% width, centered with rounded corners"),
                    snippet: "\n<img src=\"assets/⟪cursor⟫图片.png\" style=\"display:block; width:70%; margin:0 auto; border-radius:12px;\">\n"),
        RevealEntry(id: "img-side", category: L10n.t("图片排版", "Image Layout"),
                    title: L10n.t("左文右图", "Text left, image right"),
                    detail: L10n.t("左边写要点，右边放图，垂直居中", "Bullets on the left, image vertically centered on the right"),
                    snippet: "\n<div style=\"display:flex; gap:32px; align-items:center;\">\n<div style=\"flex:1\">\n\n⟪cursor⟫左侧文字要点\n\n- 要点一\n- 要点二\n\n</div>\n<div style=\"flex:1\">\n<img src=\"assets/图片.png\" style=\"width:100%; border-radius:12px; box-shadow:0 8px 24px rgba(0,0,0,.25);\">\n</div>\n</div>\n"),
        RevealEntry(id: "img-pair", category: L10n.t("图片排版", "Image Layout"),
                    title: L10n.t("两张图并排", "Two images side by side"),
                    detail: L10n.t("左右各一张，等宽居中", "Two equal images side by side"),
                    snippet: "\n<div style=\"display:flex; gap:24px; justify-content:center; align-items:center;\">\n<img src=\"assets/⟪cursor⟫图1.png\" style=\"width:48%; border-radius:12px;\">\n<img src=\"assets/图2.png\" style=\"width:48%; border-radius:12px;\">\n</div>\n"),
        RevealEntry(id: "img-grid", category: L10n.t("图片排版", "Image Layout"),
                    title: L10n.t("三图 / 四图网格", "Image grid (2×2)"),
                    detail: L10n.t("两列网格，放 3–4 张图不拥挤", "Two-column grid for 3–4 images"),
                    snippet: "\n<div style=\"display:grid; grid-template-columns:1fr 1fr; gap:20px; align-items:center;\">\n<img src=\"assets/⟪cursor⟫图1.png\" style=\"width:100%; border-radius:10px;\">\n<img src=\"assets/图2.png\" style=\"width:100%; border-radius:10px;\">\n<img src=\"assets/图3.png\" style=\"width:100%; border-radius:10px;\">\n<img src=\"assets/图4.png\" style=\"width:100%; border-radius:10px;\">\n</div>\n"),
        RevealEntry(id: "img-caption", category: L10n.t("图片排版", "Image Layout"),
                    title: L10n.t("图片 + 图注", "Image with caption"),
                    detail: L10n.t("图片下方加小字说明", "Image with a small caption underneath"),
                    snippet: "\n<figure style=\"margin:0 auto; text-align:center;\">\n<img src=\"assets/⟪cursor⟫图片.png\" style=\"max-height:440px; width:auto; border-radius:12px;\">\n<figcaption style=\"font-size:0.55em; opacity:.7; margin-top:10px;\">图 1 · 在这里写图片说明</figcaption>\n</figure>\n"),
        RevealEntry(id: "img-fullbleed", category: L10n.t("图片排版", "Image Layout"),
                    title: L10n.t("图片铺满整页背景", "Full-bleed background image"),
                    detail: L10n.t("图片当整页背景，文字浮在上面", "Image as the slide background with text on top"),
                    snippet: "\n<!-- .slide: data-background-image=\"assets/⟪cursor⟫背景.jpg\" data-background-size=\"cover\" -->\n"),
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
        RevealEntry(id: "auto-animate", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("自动动画（两页平滑变形）", "Auto-Animate (two slides)"),
                    detail: L10n.t("两页都开启 data-auto-animate，相同 data-id 的元素会平滑移动/变形", "Both slides enable data-auto-animate; elements sharing data-id morph smoothly"),
                    snippet: "\n<!-- .slide: data-auto-animate -->\n\n## 自动动画 1\n\n<div data-id=\"box\" style=\"width:120px; height:120px; background:#22d3ee; border-radius:12px; margin:40px auto;\"></div>\n\n---\n\n<!-- .slide: data-auto-animate -->\n\n## 自动动画 2\n\n<div data-id=\"box\" style=\"width:100%; height:180px; background:#2563eb; border-radius:24px; margin:40px auto;\">⟪cursor⟫</div>\n"),
        RevealEntry(id: "auto-animate-flag", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("本页开启自动动画", "Enable Auto-Animate on this slide"),
                    detail: L10n.t("只加在本页；相邻两页都加才会发生变形动画", "Add to this slide; both neighbouring slides need it for morphing"),
                    snippet: "\n<!-- .slide: data-auto-animate -->\n⟪cursor⟫"),
        RevealEntry(id: "frag-fade-up", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：淡入上移", "Fragment: fade up"),
                    detail: L10n.t("从下方淡入", "Fades in from below"),
                    snippet: "<span class=\"fragment fade-up\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-fade-down", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：淡入下移", "Fragment: fade down"),
                    detail: L10n.t("从上方淡入", "Fades in from above"),
                    snippet: "<span class=\"fragment fade-down\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-fade-right", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：从左滑入", "Fragment: fade in from left"),
                    detail: L10n.t("水平从左边滑入", "Slides in from the left"),
                    snippet: "<span class=\"fragment fade-right\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-fade-left", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：从右滑入", "Fragment: fade in from right"),
                    detail: L10n.t("水平从右边滑入", "Slides in from the right"),
                    snippet: "<span class=\"fragment fade-left\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-zoom-in", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：放大进入", "Fragment: zoom in"),
                    detail: L10n.t("从很小放大到正常大小", "Scales up from tiny"),
                    snippet: "<span class=\"fragment zoom-in\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-grow", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：放大强调", "Fragment: grow"),
                    detail: L10n.t("出现后放大 1.3 倍作为强调", "Grows to 1.3× when revealed"),
                    snippet: "<span class=\"fragment grow\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-strike", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：删除线", "Fragment: strike"),
                    detail: L10n.t("出现时加上删除线", "Strikes through when revealed"),
                    snippet: "<span class=\"fragment strike\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-highlight-red", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：红色高亮", "Fragment: highlight red"),
                    detail: L10n.t("出现时文字变红强调", "Turns red when revealed"),
                    snippet: "<span class=\"fragment highlight-red\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "frag-fade-out", category: L10n.t("动画", "Fragments & Transitions"),
                    title: L10n.t("出现方式：先显示、点击后消失", "Fragment: fade out"),
                    detail: L10n.t("默认可见，点击时淡出隐藏", "Visible first, fades out on click"),
                    snippet: "<span class=\"fragment fade-out\">⟪cursor⟫文字</span>"),
        RevealEntry(id: "code-lines", category: L10n.t("公式·图表·代码", "Math, Diagrams, Code"),
                    title: L10n.t("代码逐行高亮", "Code with step-by-step line highlighting"),
                    detail: L10n.t("data-line-numbers 支持 1-2|3|4，按点击步进高亮", "data-line-numbers like 1-2|3|4 steps lines on click"),
                    snippet: "\n<pre><code data-trim data-line-numbers=\"1-2|3|4\" class=\"language-swift\">\n⟪cursor⟫let a = 1\nlet b = 2\nprint(a + b)\n</code></pre>\n"),
        RevealEntry(id: "bg-video", category: L10n.t("背景", "Backgrounds"),
                    title: L10n.t("单页背景视频（本地）", "Slide background video (local)"),
                    detail: L10n.t("视频放在文档旁 assets/，自动循环静音播放", "Video in assets/, loops muted"),
                    snippet: "\n<!-- .slide: data-background-video=\"assets/⟪cursor⟫video.mp4\", data-background-video-loop, data-background-video-muted -->\n"),
        RevealEntry(id: "bg-iframe", category: L10n.t("背景", "Backgrounds"),
                    title: L10n.t("单页背景网页 / iframe", "Slide background iframe"),
                    detail: L10n.t("嵌入在线页面（需要联网，离线请勿用）", "Embeds a web page (needs internet)"),
                    snippet: "\n<!-- .slide: data-background-iframe=\"https://example.com\", data-background-interactive -->\n⟪cursor⟫"),
        RevealEntry(id: "bg-transition", category: L10n.t("背景", "Backgrounds"),
                    title: L10n.t("背景切换动画", "Background transition"),
                    detail: L10n.t("本页换背景时的过渡：fade / slide / convex / concave / zoom / none", "Transition when this slide appears"),
                    snippet: "\n<!-- .slide: data-background-transition=\"fade\" -->\n⟪cursor⟫"),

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
