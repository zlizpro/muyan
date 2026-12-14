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
            let title = id.prefix(1).uppercased() + id.dropFirst()
            return Theme(id: id, title: title, bg: "3A3A3A", fg: "EEEEEE")
        }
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

    private static let builtins: [Template] = [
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
