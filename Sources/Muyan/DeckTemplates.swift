import Foundation

/// Starter templates for the "New Deck" flow. Each generator stamps the
/// chosen theme/transition into the YAML frontmatter, so the new file
/// opens with the exact look the user picked in the sheet.
enum DeckTemplates {
    struct Theme: Equatable, Sendable {
        let id: String      // reveal.css theme file name
        let title: String   // display name
        let bg: String      // swatch background (hex)
        let fg: String      // swatch foreground (hex)
    }

    /// Built-in metadata for the 11 official Reveal themes (swatch colors).
    static let knownThemes: [Theme] = [
        .init(id: "black",     title: "Black",     bg: "191919", fg: "FFFFFF"),
        .init(id: "white",     title: "White",     bg: "FFFFFF", fg: "222222"),
        .init(id: "beige",     title: "Beige",     bg: "F7F3DE", fg: "333333"),
        .init(id: "night",     title: "Night",     bg: "111111", fg: "EEEEEE"),
        .init(id: "moon",      title: "Moon",      bg: "002B36", fg: "93A1A1"),
        .init(id: "sky",       title: "Sky",       bg: "F7F9FB", fg: "333333"),
        .init(id: "serif",     title: "Serif",     bg: "F0F1EB", fg: "000000"),
        .init(id: "simple",    title: "Simple",    bg: "FFFFFF", fg: "000000"),
        .init(id: "league",    title: "League",    bg: "2B2B2B", fg: "EEEEEE"),
        .init(id: "blood",     title: "Blood",     bg: "222222", fg: "EEEEEE"),
        .init(id: "solarized", title: "Solarized", bg: "FDF6E3", fg: "657B83"),
        .init(id: "default",   title: "Default",   bg: "FFFFFF", fg: "0288D1"),
        .init(id: "gaia",      title: "Gaia",      bg: "FFF8E7", fg: "C0392B"),
        .init(id: "uncover",   title: "Uncover",   bg: "151515", fg: "FF6E40"),
    ]

    /// One-line human description of a theme's look (localized).
    static func description(for id: String) -> String {
        switch id {
        case "black":     return L10n.t("深色 · 白字", "Dark · white text")
        case "white":     return L10n.t("浅色 · 黑字", "Light · black text")
        case "beige":     return L10n.t("米色 · 暖调纸张", "Beige · warm paper")
        case "night":     return L10n.t("夜色 · 柔和深灰", "Night · soft dark gray")
        case "moon":      return L10n.t("月光 · 青蓝深底", "Moon · teal on dark")
        case "sky":       return L10n.t("天空 · 清透浅蓝", "Sky · airy light blue")
        case "serif":     return L10n.t("衬线 · 书卷气质", "Serif · bookish")
        case "simple":    return L10n.t("极简 · 黑白分明", "Simple · stark black & white")
        case "league":    return L10n.t("暗灰 · 哥特标题", "League · gothic headlines")
        case "blood":     return L10n.t("深红 · 戏剧张力", "Blood · dramatic red")
        case "solarized": return L10n.t("日光 · 暖米黄", "Solarized · warm cream")
        case "default":   return L10n.t("白底 · 蓝色标题（Marp 风格）", "White · blue headings (Marp style)")
        case "gaia":      return L10n.t("暖米 · 红蓝标题（Marp 风格）", "Warm cream · red & blue headings (Marp style)")
        case "uncover":   return L10n.t("炭黑 · 白色粗标题（Marp 风格）", "Charcoal · bold white type (Marp style)")
        default:          return L10n.t("自定义主题", "Custom theme")
        }
    }

    /// Display label used in dropdowns/lists: "Black · 深色 · 白字".
    static func label(for theme: Theme) -> String {
        let d = description(for: theme.id)
        return d.isEmpty ? theme.title : "\(theme.title) · \(d)"
    }

    /// All themes found in the theme directory — official 11 plus any CSS
    /// the user drops in (~/Library/Application Support/Muyan/reveal/theme).
    static func themes() -> [Theme] {
        guard let dir = SlideViewAssets.themeDir(),
              let files = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else {
            return knownThemes
        }
        let ids = files.filter { $0.pathExtension.lowercased() == "css" }
            .map { $0.deletingPathExtension().lastPathComponent }
            .sorted()
        guard !ids.isEmpty else { return knownThemes }
        return ids.map { id in
            if let known = knownThemes.first(where: { $0.id == id }) { return known }
            let meta = themeMetadata(id: id)
            let title = meta.name ?? (id.prefix(1).uppercased() + id.dropFirst())
            return Theme(id: id, title: title, bg: "3A3A3A", fg: "EEEEEE")
        }
    }

    // MARK: - Marp-style @theme metadata + inheritance

    static func themeURL(for id: String) -> URL? {
        let file = id.hasSuffix(".css") ? id : id + ".css"
        if let dir = SlideViewAssets.themeDir() {
            let u = dir.appendingPathComponent(file)
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        if let dir = SlideViewAssets.sourceRevealDir()?.appendingPathComponent("theme") {
            let u = dir.appendingPathComponent(file)
            if FileManager.default.fileExists(atPath: u.path) { return u }
        }
        return nil
    }

    /// Parse `/* @theme name */` metadata from a theme CSS file.
    static func themeMetadata(id: String) -> (name: String?, css: String?) {
        guard let url = themeURL(for: id), let css = try? String(contentsOf: url, encoding: .utf8) else {
            return (nil, nil)
        }
        var name: String?
        if let re = try? NSRegularExpression(pattern: #"@theme\s+([A-Za-z0-9_-]+)"#),
           let m = re.firstMatch(in: css, range: NSRange(location: 0, length: (css as NSString).length)) {
            name = (css as NSString).substring(with: m.range(at: 1))
        }
        return (name, css)
    }

    static func themeNeedsResolution(id: String) -> Bool {
        guard let css = themeMetadata(id: id).css else { return false }
        return css.contains("@import")
    }

    /// Resolve a theme CSS with Marp-style `@import 'base'` / `@import-theme`
    /// inheritance inlined. Handles cycles and maps Marp built-in names.
    static func resolvedThemeCSS(id: String) -> String? {
        resolveTheme(id: id, visited: [], depth: 0)
    }

    private static func resolveTheme(id rawID: String, visited: Set<String>, depth: Int) -> String? {
        guard depth <= 6 else { return nil }
        var id = rawID.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "@", with: "")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "\"", with: "")
        if id.hasPrefix("theme/") { id.removeFirst(6) }
        if id.hasSuffix(".css") { id.removeLast(4) }
        let alias = ["default": "default", "gaia": "gaia", "uncover": "uncover"]
        if themeURL(for: id) == nil, let mapped = alias[id.lowercased()] { id = mapped }
        guard !visited.contains(id), let url = themeURL(for: id),
              let css = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        var nextVisited = visited
        nextVisited.insert(id)
        guard let re = try? NSRegularExpression(pattern: #"@import(?:-theme)?\s+(?:url\(\s*)?[\"']?([^\"')\s;]+)[\"']?\s*\)?\s*;?"#) else {
            return css
        }
        let ns = css as NSString
        let matches = re.matches(in: css, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return css }
        var out = ""
        var last = 0
        for m in matches {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let importID = ns.substring(with: m.range(at: 1))
            if let parent = resolveTheme(id: importID, visited: nextVisited, depth: depth + 1) {
                out += parent + "\n"
            }
            last = NSMaxRange(m.range)
        }
        out += ns.substring(from: last)
        return out
    }

    static var transitions: [(id: String, title: String)] {
        [
            ("slide", L10n.t("平移 Slide", "Slide")),
            ("fade", L10n.t("淡入 Fade", "Fade")),
            ("zoom", L10n.t("缩放 Zoom", "Zoom")),
            ("convex", L10n.t("凸面 Convex", "Convex")),
            ("concave", L10n.t("凹面 Concave", "Concave")),
            ("none", L10n.t("无动画 None", "None")),
        ]
    }

    // MARK: - templates

    struct Template: Sendable {
        let id: String
        let title: String
        let subtitle: String
        let build: @Sendable (_ theme: String, _ transition: String) -> String
    }

    private static func frontmatter(_ theme: String, _ transition: String) -> String {
        """
        ---
        theme: \(theme)
        transition: \(transition)
        slideNumber: \(SettingsStore.defaultSlideNumber)
        ---
        """
    }

    /// Directory users can drop their own .md templates into.
    static func userTemplatesDir() -> URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Muyan/templates", isDirectory: true)
    }

    /// Built-ins plus any user template files found in the templates folder.
    static var all: [Template] { builtins + userTemplates() }

    private static func userTemplates() -> [Template] {
        let fm = FileManager.default
        let dir = userTemplatesDir()
        guard let files = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { return [] }
        return files
            .filter { $0.pathExtension.lowercased() == "md" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            .map { url in
                let raw = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
                let name = url.deletingPathExtension().lastPathComponent
                let title = firstHeading(in: raw) ?? name
                return Template(
                    id: "user:" + name,
                    title: title,
                    subtitle: L10n.t("用户模板 · \(url.lastPathComponent)", "User template · \(url.lastPathComponent)")
                ) { theme, tr in
                    if raw.hasPrefix("---") { return raw }
                    return frontmatter(theme, tr) + "\n" + raw
                }
            }
    }

    private static func firstHeading(in text: String) -> String? {
        for line in text.components(separatedBy: "\n") {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("#") {
                return String(t.drop(while: { $0 == "#" })).trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }

    /// Demo deck covering every Reveal feature the editor understands.
    private static let revealKitTemplate = Template(
        id: "reveal-kit",
        title: L10n.t("Reveal 功能总览", "Reveal Feature Tour"),
        subtitle: L10n.t("片段动画、背景、两栏、公式、图表、代码、备注一次看全", "Fragments, backgrounds, columns, math, diagrams, code and notes")
    ) { theme, tr in
        """
        \(frontmatter(theme, tr))

        # Reveal 功能总览

        这份模板演示幕演支持的全部 Reveal 写法，照抄改字即可。

        <span class="fragment">这是片段动画：按方向键才出现</span>

        <!-- 备注：这是演讲者备注，只显示在右侧演讲控制台 -->

        ---

        ## 片段动画与顺序

        - 第一项直接显示
        - <span class="fragment">第二项：点击出现</span>
        - <span class="fragment" data-fragment-index="1">先出现（index=1）</span>
        - <span class="fragment" data-fragment-index="2">后出现（index=2）</span>

        ---
        <!-- .slide: data-background="#0f172a" -->

        ## 单页背景色

        用 `<!-- .slide: data-background="#0f172a" -->` 给这一页换底色。

        ---
        <!-- .slide: data-background-gradient="linear-gradient(135deg, #0f172a, #1e3a8a)" -->
        <!-- .slide: data-transition="zoom" -->

        ## 渐变背景 + 单页动画

        这一页的换页动画是 zoom。

        ---

        ## 两栏布局

        <div style="display:flex; gap:32px; align-items:flex-start;">
        <div style="flex:1">

        **左栏**

        - 要点一
        - 要点二

        </div>
        <div style="flex:1">

        **右栏**

        - 要点三
        - 要点四

        </div>
        </div>

        ---

        ## 公式与图表

        行内公式 $E = mc^2$，块级公式：

        $$
        \\int_0^1 x^2\\,dx = \\frac{1}{3}
        $$

        ```mermaid
        graph TD
          A[开始] --> B[编辑 Markdown]
          B --> C[现场演示]
        ```

        ---

        ## 代码高亮

        ```swift
        struct Slide { let title: String }
        let deck = [Slide(title: "hello")]
        ```

        ---

        ## 表格与收尾

        | 功能 | 写法 |
        | --- | --- |
        | 分页 | `---` |
        | 备注 | `<!-- 备注：... -->` |
        | 片段 | `<span class="fragment">…</span>` |

        <!-- 备注：收尾提醒——需要速查就按 ⌘/ -->
        """
    }

    /// Canonical Muyan syntax starter (markdown-first, concise directives).
    private static let muyanKitTemplate = Template(
        id: "muyan-kit",
        title: L10n.t("幕演原生语法", "Muyan Native Syntax"),
        subtitle: L10n.t("一套简洁的 muyan 指令：布局、背景、动画、备注", "One concise Muyan syntax: layout, backgrounds, animation, notes")
    ) { theme, tr in
        """
        ---
        muyan:
          version: 1
          theme: \(theme)
          transition: \(tr)
          size: "16:9"
          slideNumber: c/t
          globalLayers:
            top: "**幕演 Muyan** · 原生语法"
            bottom: "{{page}} / {{total}}"
          defaults:
            transition: fade
        ---

        ```muyan
        layout: cover
        background:
          gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
        notes: |
          开场白：先说结论，再展开。按方向键继续。
        ```

        # 幕演原生语法

        一份 Markdown，一套指令，边写边演示。

        ---

        ```muyan
        layout: two-cols
        transition: zoom
        list: steps
        ```

        ## 一套指令就够

        * 布局：`layout`
        
        * 背景：`background`

        * 动画：`transition` / `autoAnimate`

        * 可见性：`visibility`

        ---

        ```muyan
        layout: center
        background:
          gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
        autoAnimate: true
        visibility: uncounted
        ```

        ## 自动动画

        <div data-id="box" style="width:120px;height:120px;background:#38bdf8;border-radius:16px;margin:24px auto;"></div>

        ---

        ```muyan
        layout: section
        background: "#111827"
        color: "#f8fafc"
        paginate: skip
        notes: "收尾提醒：需要速查按 ⌘/，随时修改随时演示。"
        ```

        # 收尾

        继续写下一段 Markdown，预览会立刻更新。
        """
    }

    private static func noviceTemplate(id: String, title: String, subtitle: String,
                                       coverTitle: String, coverSub: String,
                                       agenda: [String], pages: [(String, [String])], closing: String) -> Template {
        Template(id: id, title: title, subtitle: subtitle) { theme, tr in
            var out = """
            ---
            muyan:
              version: 1
              theme: \(theme)
              transition: \(tr)
              size: "16:9"
              slideNumber: c/t
            ---

            ```muyan
            layout: cover
            background:
              gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
            ```

            # \(coverTitle)

            \(coverSub)

            ---

            ```muyan
            layout: center
            ```

            # 目录

            """
            for (i, item) in agenda.enumerated() {
                out += "\(i + 1). \(item)\n"
            }
            for (pageTitle, bullets) in pages {
                out += "\n---\n\n```muyan\nlayout: default\nlist: steps\n```\n\n## \(pageTitle)\n\n"
                for b in bullets { out += "- \(b)\n" }
            }
            out += "\n---\n\n```muyan\nlayout: end\n```\n\n# \(closing)\n\n谢谢\n"
            return out
        }
    }

    private static let noviceTemplates: [Template] = [
        noviceTemplate(id: "novice-report", title: L10n.t("工作汇报", "Work Report"),
                       subtitle: L10n.t("封面、目录、进展、计划、结束页", "Cover, agenda, progress, plan, closing"),
                       coverTitle: L10n.t("工作汇报", "Work Report"), coverSub: L10n.t("汇报人 / 日期", "Presenter / Date"),
                       agenda: [L10n.t("本期进展", "Progress"), L10n.t("关键数据", "Key metrics"), L10n.t("下步计划", "Next steps")],
                       pages: [(L10n.t("本期进展", "Progress"), [L10n.t("完成事项一", "Done item 1"), L10n.t("完成事项二", "Done item 2")]),
                               (L10n.t("下步计划", "Next steps"), [L10n.t("计划一", "Plan item 1"), L10n.t("计划二", "Plan item 2")])],
                       closing: L10n.t("谢谢", "Thank you")),
        noviceTemplate(id: "novice-course", title: L10n.t("教学课件", "Lesson Deck"),
                       subtitle: L10n.t("学习目标、知识点、例题、总结", "Objectives, key points, example, summary"),
                       coverTitle: L10n.t("课程标题", "Lesson title"), coverSub: L10n.t("学科 / 年级", "Subject / Grade"),
                       agenda: [L10n.t("学习目标", "Objectives"), L10n.t("核心知识点", "Key concepts"), L10n.t("练习与总结", "Practice & summary")],
                       pages: [(L10n.t("核心知识点", "Key concepts"), [L10n.t("知识点一", "Concept 1"), L10n.t("知识点二", "Concept 2")]),
                               (L10n.t("练习与总结", "Practice & summary"), [L10n.t("例题", "Example"), L10n.t("小结", "Summary")])],
                       closing: L10n.t("下课", "End of lesson")),
        noviceTemplate(id: "novice-talk", title: L10n.t("分享演讲", "Talk"),
                       subtitle: L10n.t("故事线、观点、案例、结尾", "Story, ideas, cases, ending"),
                       coverTitle: L10n.t("分享主题", "Talk title"), coverSub: L10n.t("分享人 / 活动", "Speaker / Event"),
                       agenda: [L10n.t("为什么", "Why"), L10n.t("是什么", "What"), L10n.t("怎么做", "How")],
                       pages: [(L10n.t("观点", "Ideas"), [L10n.t("观点一", "Idea 1"), L10n.t("观点二", "Idea 2")]),
                               (L10n.t("案例", "Case study"), [L10n.t("案例一", "Case 1"), L10n.t("启发", "Takeaway")])],
                       closing: L10n.t("感谢聆听", "Thanks for listening")),
        noviceTemplate(id: "novice-product", title: L10n.t("产品介绍", "Product Intro"),
                       subtitle: L10n.t("痛点、方案、亮点、行动", "Pain, solution, highlights, CTA"),
                       coverTitle: L10n.t("产品名称", "Product name"), coverSub: L10n.t("一句话价值主张", "One-line value proposition"),
                       agenda: [L10n.t("用户痛点", "Problem"), L10n.t("产品方案", "Solution"), L10n.t("核心亮点", "Highlights")],
                       pages: [(L10n.t("产品方案", "Solution"), [L10n.t("能力一", "Capability 1"), L10n.t("能力二", "Capability 2")]),
                               (L10n.t("核心亮点", "Highlights"), [L10n.t("亮点一", "Highlight 1"), L10n.t("亮点二", "Highlight 2")])],
                       closing: L10n.t("立即体验", "Get started")),
    ]

    private static let builtins: [Template] = [
        revealKitTemplate,
        muyanKitTemplate,
    ] + noviceTemplates + [
        Template(
            id: "blank",
            title: L10n.t("空白", "Blank"),
            subtitle: L10n.t("一个标题页，自由发挥", "One title slide, make it yours")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 标题

            副标题或作者名

            <!-- 备注：开场白 -->
            """ : """
            \(frontmatter(theme, tr))

            # Title

            Subtitle or author

            <!-- Notes: opening line -->
            """
        },

        Template(
            id: "classic",
            title: L10n.t("经典结构", "Classic"),
            subtitle: L10n.t("标题 · 目录 · 内容 · 结尾", "Title · TOC · Content · Closing")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 演示标题

            2026 · 演讲人

            <!-- 备注：开场 -->

            ---

            ## 目录

            - 背景
            - 方案
            - 总结

            ---

            ## 第一部分

            要点一

            要点二

            <!-- 备注：这一页多讲一个例子 -->

            ---

            ## 第二部分

            - 细节 A
            - 细节 B

            ---

            ## 谢谢

            提问时间
            """ : """
            \(frontmatter(theme, tr))

            # Presentation Title

            2026 · Speaker

            <!-- Notes: opening -->

            ---

            ## Agenda

            - Background
            - Solution
            - Summary

            ---

            ## Part One

            Point one

            Point two

            <!-- Notes: add an example on this slide -->

            ---

            ## Part Two

            - Detail A
            - Detail B

            ---

            ## Thank You

            Questions welcome
            """
        },

        Template(
            id: "lesson",
            title: L10n.t("教学课件", "Lesson"),
            subtitle: L10n.t("知识点 · 例题 · 小结（带备注位）", "Objectives · Examples · Summary (with notes)")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 课程标题

            第 X 课 · 学科

            <!-- 备注：检查学生的先备知识 -->

            ---

            ## 学习目标

            1. 目标一
            2. 目标二

            <!-- 备注：读完目标，问学生有没有疑问 -->

            ---

            ## 知识点

            定义 + 注意事项

            <!-- 备注：板书配合 -->

            ---

            ## 例题

            题目 → 解 → 验证

            <!-- 备注：先让学生自己试 2 分钟 -->

            ---

            ## 小结

            - 回顾要点
            - 布置作业
            """ : """
            \(frontmatter(theme, tr))

            # Course Title

            Lesson X · Subject

            <!-- Notes: check prior knowledge -->

            ---

            ## Objectives

            1. Objective one
            2. Objective two

            <!-- Notes: ask if anything is unclear -->

            ---

            ## Key Points

            Definition + caveats

            <!-- Notes: whiteboard along -->

            ---

            ## Worked Example

            Problem → Solution → Verify

            <!-- Notes: let students try for 2 minutes first -->

            ---

            ## Summary

            - Recap key points
            - Assign homework
            """
        },

        Template(
            id: "pitch",
            title: L10n.t("产品提案", "Pitch"),
            subtitle: L10n.t("问题 · 方案 · 数据 · 下一步", "Problem · Solution · Data · Next Steps")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 提案标题

            团队 / 日期

            <!-- 备注：一句话说明今天要争取什么 -->

            ---

            ## 问题

            现状与痛点

            ---

            ## 方案

            我们打算怎么做

            ---

            ## 数据

            | 指标 | 现状 | 目标 |
            |---|---|---|
            | — | — | — |

            ---

            ## 下一步

            1. 行动项一
            2. 行动项二

            ---

            ## Q & A
            """ : """
            \(frontmatter(theme, tr))

            # Proposal Title

            Team / Date

            <!-- Notes: one sentence on what you're asking for -->

            ---

            ## Problem

            Current state and pain points

            ---

            ## Solution

            What we plan to do

            ---

            ## Data

            | Metric | Now | Target |
            |---|---|---|
            | — | — | — |

            ---

            ## Next Steps

            1. Action item one
            2. Action item two

            ---

            ## Q & A
            """
        },

        Template(
            id: "tech",
            title: L10n.t("技术分享", "Tech Talk"),
            subtitle: L10n.t("背景 · 原理 · 架构 · Demo · 踩坑", "Context · How it works · Architecture · Demo · Pitfalls")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 技术主题

            团队 / 日期

            <!-- 备注：一句话说清听众能带走什么 -->

            ---

            ## 为什么要做

            - 业务背景
            - 现有方案的痛点

            ---

            ## 核心原理

            用一张图讲清楚：

            ```mermaid
            flowchart LR
              A[输入] --> B[处理] --> C[输出]
            ```

            <!-- 备注：先讲直觉，再讲细节 -->

            ---

            ## 架构与取舍

            | 方案 | 优点 | 代价 |
            |---|---|---|
            | 方案 A | — | — |
            | 方案 B | — | — |

            ---

            ## Demo

            1. 打开…
            2. 点击…
            3. 看到…

            ---

            ## 踩过的坑

            - 坑一：现象 → 原因 → 解法
            - 坑二：现象 → 原因 → 解法

            ---

            ## Q & A
            """ : """
            \(frontmatter(theme, tr))

            # Tech Topic

            Team / Date

            <!-- Notes: what should the audience take away -->

            ---

            ## Why

            - Business context
            - Pain points of the current approach

            ---

            ## How it works

            One diagram is worth a thousand words:

            ```mermaid
            flowchart LR
              A[Input] --> B[Process] --> C[Output]
            ```

            <!-- Notes: intuition first, details later -->

            ---

            ## Architecture and trade-offs

            | Option | Pros | Cost |
            |---|---|---|
            | A | — | — |
            | B | — | — |

            ---

            ## Demo

            1. Open…
            2. Click…
            3. Observe…

            ---

            ## Pitfalls

            - Pitfall 1: symptom → cause → fix
            - Pitfall 2: symptom → cause → fix

            ---

            ## Q & A
            """
        },

        Template(
            id: "academic",
            title: L10n.t("学术报告", "Academic Talk"),
            subtitle: L10n.t("问题 · 方法 · 结果 · 讨论", "Question · Method · Results · Discussion")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 研究标题

            作者 / 单位

            <!-- 备注：用一句话说出研究问题 -->

            ---

            ## 研究问题

            - 我们想知道什么
            - 为什么重要

            ---

            ## 方法

            数据、样本、实验设计

            $$y = f(x) + \\varepsilon$$

            ---

            ## 结果

            | 指标 | 基线 | 本方法 |
            |---|---|---|
            | 准确率 | — | — |
            | 耗时 | — | — |

            <!-- 备注：先给结论，再解释表 -->

            ---

            ## 讨论与局限

            - 解释力
            - 局限
            - 下一步

            ---

            ## 谢谢

            欢迎提问
            """ : """
            \(frontmatter(theme, tr))

            # Research Title

            Author / Affiliation

            <!-- Notes: state the research question in one sentence -->

            ---

            ## Research question

            - What we want to know
            - Why it matters

            ---

            ## Method

            Data, sample, design

            $$y = f(x) + \\varepsilon$$

            ---

            ## Results

            | Metric | Baseline | Ours |
            |---|---|---|
            | Accuracy | — | — |
            | Time | — | — |

            <!-- Notes: conclusion first, then the table -->

            ---

            ## Discussion and limits

            - Interpretation
            - Limitations
            - Next steps

            ---

            ## Thank you

            Questions welcome
            """
        },

        Template(
            id: "defense",
            title: L10n.t("开题答辩", "Proposal Defense"),
            subtitle: L10n.t("选题 · 现状 · 方案 · 创新 · 计划", "Topic · Prior work · Plan · Contributions · Timeline")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 论文题目

            姓名 / 导师 / 日期

            ---

            ## 选题背景

            - 领域现状
            - 待解决的问题

            ---

            ## 研究现状

            - 已有工作 A
            - 已有工作 B
            - 空白点

            ---

            ## 研究方案

            1. 阶段一：…
            2. 阶段二：…
            3. 阶段三：…

            ---

            ## 创新点

            - 创新一
            - 创新二

            ---

            ## 进度计划

            | 时间 | 任务 | 产出 |
            |---|---|---|
            | 第 1 学期 | — | — |
            | 第 2 学期 | — | — |

            ---

            ## 请各位老师指正
            """ : """
            \(frontmatter(theme, tr))

            # Thesis Title

            Name / Advisor / Date

            ---

            ## Background

            - State of the field
            - The open problem

            ---

            ## Prior work

            - Work A
            - Work B
            - The gap

            ---

            ## Plan

            1. Phase one: …
            2. Phase two: …
            3. Phase three: …

            ---

            ## Contributions

            - Contribution one
            - Contribution two

            ---

            ## Timeline

            | Term | Task | Output |
            |---|---|---|
            | Term 1 | — | — |
            | Term 2 | — | — |

            ---

            ## Feedback welcome
            """
        },

        Template(
            id: "launch",
            title: L10n.t("产品发布", "Product Launch"),
            subtitle: L10n.t("痛点 · 新品 · 亮点 · 对比 · 行动", "Pain · What's new · Highlights · Compare · CTA")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 新品名称

            一句话价值主张

            <!-- 备注：开场只讲痛点，不急着讲产品 -->

            ---

            ## 你今天的麻烦

            - 场景一
            - 场景二
            - 代价是什么

            ---

            ## 我们做了什么

            用一句话说清楚：**它帮你…**

            ---

            ## 三个亮点

            1. 更快
            2. 更简单
            3. 更可靠

            <!-- 备注：每个亮点配一个具体例子 -->

            ---

            ## 和以前比

            | | 以前 | 现在 |
            |---|---|---|
            | 步骤 | — | — |
            | 时间 | — | — |

            ---

            ## 现在就能用

            扫码 / 链接 / 行动号召
            """ : """
            \(frontmatter(theme, tr))

            # Product Name

            One-line value proposition

            <!-- Notes: open with the pain, not the product -->

            ---

            ## Today's friction

            - Scenario one
            - Scenario two
            - What it costs you

            ---

            ## What we built

            In one sentence: **it helps you…**

            ---

            ## Three highlights

            1. Faster
            2. Simpler
            3. More reliable

            <!-- Notes: one concrete example per highlight -->

            ---

            ## Before and after

            | | Before | Now |
            |---|---|---|
            | Steps | — | — |
            | Time | — | — |

            ---

            ## Available today

            Link / QR / call to action
            """
        },

        Template(
            id: "status",
            title: L10n.t("项目汇报", "Status Update"),
            subtitle: L10n.t("进展 · 指标 · 风险 · 计划 · 支持", "Progress · Metrics · Risks · Plan · Asks")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 项目名称 · 周报

            汇报人 / 日期

            ---

            ## 本期进展

            - 完成了…
            - 正在进行…
            - 尚未开始…

            ---

            ## 关键指标

            | 指标 | 目标 | 实际 | 状态 |
            |---|---|---|---|
            | — | — | — | 🟢 |
            | — | — | — | 🟡 |

            ---

            ## 风险与阻塞

            - 风险一：影响 / 应对
            - 阻塞项：需要谁支持

            <!-- 备注：风险要给出方案，不只是报忧 -->

            ---

            ## 下期计划

            1. …
            2. …

            ---

            ## 需要的支持

            - 资源
            - 决策
            """ : """
            \(frontmatter(theme, tr))

            # Project · Weekly

            Presenter / Date

            ---

            ## This period

            - Done…
            - In progress…
            - Not started…

            ---

            ## Key metrics

            | Metric | Target | Actual | Status |
            |---|---|---|---|
            | — | — | — | 🟢 |
            | — | — | — | 🟡 |

            ---

            ## Risks and blockers

            - Risk: impact / mitigation
            - Blocker: who can unblock

            <!-- Notes: always bring a mitigation -->

            ---

            ## Next period

            1. …
            2. …

            ---

            ## Asks

            - Resources
            - Decisions
            """
        },

        Template(
            id: "data",
            title: L10n.t("数据故事", "Data Story"),
            subtitle: L10n.t("结论 · 数据 · 洞察 · 行动", "Conclusion · Data · Insights · Actions")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 一句话结论

            数据来源 / 时间范围

            <!-- 备注：先给结论，别让听众猜 -->

            ---

            ## 数据长什么样

            | 维度 | 本期 | 上期 | 变化 |
            |---|---|---|---|
            | — | — | — | — |

            ---

            ## 三个洞察

            1. 最意外的发现
            2. 最稳定的规律
            3. 最该警惕的信号

            ---

            ## 所以呢

            - 建议一（负责人 / 时间）
            - 建议二

            ---

            ## 附录

            口径说明、样本量、已知偏差
            """ : """
            \(frontmatter(theme, tr))

            # The one-line conclusion

            Source / period

            <!-- Notes: lead with the conclusion -->

            ---

            ## What the data looks like

            | Dimension | This period | Last period | Change |
            |---|---|---|---|
            | — | — | — | — |

            ---

            ## Three insights

            1. The surprise
            2. The stable pattern
            3. The warning sign

            ---

            ## So what

            - Action one (owner / date)
            - Action two

            ---

            ## Appendix

            Definitions, sample size, known bias
            """
        },

        Template(
            id: "workshop",
            title: L10n.t("培训工作坊", "Workshop"),
            subtitle: L10n.t("目标 · 演示 · 练习 · 答疑 · 复盘", "Goals · Demo · Practice · Q&A · Retro")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 工作坊主题

            时长 / 适合谁

            ---

            ## 今天的目标

            结束时你会能：

            - 做成…
            - 说清…

            ---

            ## 先看我做一遍

            步骤一 → 步骤二 → 步骤三

            <!-- 备注：演示要慢，停在关键处 -->

            ---

            ## 轮到你

            练习任务：

            1. …
            2. …

            时间：15 分钟

            ---

            ## 常见问题

            - 问题一：…
            - 问题二：…

            ---

            ## 复盘

            - 今天学到的三件事
            - 回去先做的一件事
            """ : """
            \(frontmatter(theme, tr))

            # Workshop Title

            Length / Audience

            ---

            ## Goals

            By the end you can:

            - Build…
            - Explain…

            ---

            ## Watch me first

            Step one → step two → step three

            <!-- Notes: slow down and pause at the key moment -->

            ---

            ## Your turn

            Exercise:

            1. …
            2. …

            15 minutes

            ---

            ## FAQ

            - Q1: …
            - Q2: …

            ---

            ## Retro

            - Three things you learned
            - One thing to try tomorrow
            """
        },

        Template(
            id: "story",
            title: L10n.t("叙事演讲", "Story"),
            subtitle: L10n.t("开场故事 · 冲突 · 转折 · 收束", "Opening · Conflict · Turn · Resolution")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 标题

            副标题 / 演讲人

            <!-- 备注：用一个具体场景开场，不要先讲道理 -->

            ---

            ## 那天发生了一件事

            时间、地点、人物、一句话对白

            ---

            ## 问题比想象的大

            - 表面现象
            - 真正的冲突

            ---

            ## 转折

            我们试了什么，哪一步改变了结果

            <!-- 备注：这里是情绪最高点，放慢 -->

            ---

            ## 所以

            一句可以被记住的话

            ---

            ## 请你

            一个具体的行动
            """ : """
            \(frontmatter(theme, tr))

            # Title

            Subtitle / Speaker

            <!-- Notes: open with a concrete scene, not a thesis -->

            ---

            ## Then this happened

            Time, place, person, one line of dialogue

            ---

            ## The problem was bigger

            - What it looked like
            - What it really was

            ---

            ## The turn

            What we tried, and the step that changed it

            <!-- Notes: emotional peak — slow down -->

            ---

            ## Therefore

            One sentence worth remembering

            ---

            ## Your move

            One concrete action
            """
        },

        Template(
            id: "review",
            title: L10n.t("复盘总结", "Retrospective"),
            subtitle: L10n.t("目标 · 过程 · 得失 · 改进", "Goals · Timeline · Wins · Lessons")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 项目复盘

            周期 / 参与人

            ---

            ## 当初的目标

            - 目标一（指标）
            - 目标二（指标）

            ---

            ## 时间线

            | 时间 | 发生了什么 |
            |---|---|
            | — | — |

            ---

            ## 做对了什么

            1. 可以复用的做法
            2. 值得推广的习惯

            ---

            ## 哪里可以更好

            - 问题 → 根因 → 改进

            <!-- 备注：对事不对人 -->

            ---

            ## 下一步

            - 立刻做
            - 下个周期做
            """ : """
            \(frontmatter(theme, tr))

            # Project Retro

            Period / Participants

            ---

            ## Goals we set

            - Goal one (metric)
            - Goal two (metric)

            ---

            ## Timeline

            | When | What happened |
            |---|---|
            | — | — |

            ---

            ## What worked

            1. Reusable practice
            2. Habit worth spreading

            ---

            ## What to improve

            - Problem → root cause → fix

            <!-- Notes: focus on process, not people -->

            ---

            ## Next

            - Do now
            - Do next cycle
            """
        },

        Template(
            id: "lightning",
            title: L10n.t("闪电演讲", "Lightning Talk"),
            subtitle: L10n.t("问题 · 洞见 · 例子 · 请求（5 分钟）", "Question · Insight · Example · Ask (5 min)")
        ) { theme, tr in
            L10n.isZh ? """
            \(frontmatter(theme, tr))

            # 一个问题

            <!-- 备注：5 分钟只讲一件事 -->

            ---

            ## 我的洞见

            一句反常识的话

            ---

            ## 一个例子

            具体到人名、数字、结果

            ---

            ## 一个请求

            希望听众做什么

            ---

            ## 谢谢

            联系方式
            """ : """
            \(frontmatter(theme, tr))

            # One question

            <!-- Notes: five minutes, one idea -->

            ---

            ## My insight

            One counter-intuitive sentence

            ---

            ## One example

            Names, numbers, outcome

            ---

            ## One ask

            What the audience should do

            ---

            ## Thanks

            Contact
            """
        },
    ]

    /// Content for the live preview: first slide of the template.
    static func previewText(theme: String, transition: String) -> String {
        if L10n.isZh {
            return """
            ---
            theme: \(theme)
            transition: \(transition)
            ---

            # 幕演

            实时预览 · \(theme) 主题
            """
        }
        return """
        ---
        theme: \(theme)
        transition: \(transition)
        ---

        # Muyan

        Live preview · \(theme) theme
        """
    }
}
