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

    static let transitions: [(id: String, title: String)] = [
        ("slide", "平移 Slide"),
        ("fade", "淡入 Fade"),
        ("zoom", "缩放 Zoom"),
        ("convex", "凸面 Convex"),
        ("concave", "凹面 Concave"),
        ("none", "无动画 None"),
    ]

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

    static let all: [Template] = [
        Template(id: "blank", title: "空白", subtitle: "一个标题页，自由发挥") { theme, tr in
            """
            \(frontmatter(theme, tr))

            # 标题

            副标题或作者名

            <!-- 备注：开场白 -->
            """
        },

        Template(id: "classic", title: "经典结构", subtitle: "标题 · 目录 · 内容 · 结尾") { theme, tr in
            """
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
            """
        },

        Template(id: "lesson", title: "教学课件", subtitle: "知识点 · 例题 · 小结（带备注位）") { theme, tr in
            """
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
            """
        },

        Template(id: "pitch", title: "产品提案", subtitle: "问题 · 方案 · 数据 · 下一步") { theme, tr in
            """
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
            """
        },
    ]

    /// Content for the live preview: first slide of the template.
    static func previewText(theme: String, transition: String) -> String {
        """
        ---
        theme: \(theme)
        transition: \(transition)
        ---

        # 幕演

        实时预览 · \(theme) 主题
        """
    }
}
