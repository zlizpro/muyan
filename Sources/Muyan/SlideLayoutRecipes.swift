import Foundation

/// Beginner-friendly layout metadata: a visual recipe pairs a Reveal layout id
/// with a plain-language description and an editable Markdown skeleton.
struct SlideLayoutRecipe: Equatable, Sendable {
    let id: String
    let titleZh: String
    let titleEn: String
    let descZh: String
    let descEn: String
    let common: Bool
    let placeholderZh: String
    let placeholderEn: String
    let skeletonZh: String
    let skeletonEn: String

    var title: String { L10n.t(titleZh, titleEn) }
    var desc: String { L10n.t(descZh, descEn) }

    func skeleton(zh: Bool, existingTitle: String?) -> String {
        let raw = zh ? skeletonZh : skeletonEn
        let fallback = zh ? placeholderZh : placeholderEn
        let title = existingTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
        let chosen = (title?.isEmpty == false) ? title! : fallback
        return raw.replacingOccurrences(of: "{{title}}", with: chosen)
    }
}

struct SlideLayoutSourceInfo: Equatable, Sendable {
    /// Leading comments / ```muyan / ```yaml blocks, preserved verbatim.
    let prefix: String
    /// Remaining markdown body.
    let body: String
    /// Heading text when the body is just a single heading (e.g. a fresh page).
    let title: String?
    /// True when it is safe to insert an editable starter skeleton.
    let canReplaceBody: Bool
}

enum SlideLayoutRecipes {
    static let all: [SlideLayoutRecipe] = [
        SlideLayoutRecipe(
            id: "default",
            titleZh: "标准内容页", titleEn: "Content",
            descZh: "标题 + 3 条要点", descEn: "Title + 3 bullet points",
            common: true,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            - 要点一
            - 要点二
            - 要点三
            """,
            skeletonEn: """
            ## {{title}}

            - Point one
            - Point two
            - Point three
            """
        ),
        SlideLayoutRecipe(
            id: "cover",
            titleZh: "封面", titleEn: "Cover",
            descZh: "大标题 + 副标题 / 演讲人", descEn: "Big title + subtitle / speaker",
            common: true,
            placeholderZh: "标题", placeholderEn: "Title",
            skeletonZh: """
            # {{title}}

            副标题 / 演讲人
            """,
            skeletonEn: """
            # {{title}}

            Subtitle / Speaker
            """
        ),
        SlideLayoutRecipe(
            id: "two-cols",
            titleZh: "双栏对比", titleEn: "Two columns",
            descZh: "左右两栏对照", descEn: "Compare left and right columns",
            common: true,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            <div class="muyan-cols">
            <div class="muyan-col">

            **左栏**

            - 要点一
            - 要点二

            </div>
            <div class="muyan-col">

            **右栏**

            - 要点一
            - 要点二

            </div>
            </div>
            """,
            skeletonEn: """
            ## {{title}}

            <div class="muyan-cols">
            <div class="muyan-col">

            **Left**

            - Point one
            - Point two

            </div>
            <div class="muyan-col">

            **Right**

            - Point one
            - Point two

            </div>
            </div>
            """
        ),
        SlideLayoutRecipe(
            id: "two-cols-header",
            titleZh: "标题 + 双栏", titleEn: "Header + columns",
            descZh: "标题横跨，正文左右两栏", descEn: "Full-width title with two body columns",
            common: true,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            <div class="muyan-cols">
            <div class="muyan-col">

            **左栏**

            - 要点一
            - 要点二

            </div>
            <div class="muyan-col">

            **右栏**

            - 要点一
            - 要点二

            </div>
            </div>
            """,
            skeletonEn: """
            ## {{title}}

            <div class="muyan-cols">
            <div class="muyan-col">

            **Left**

            - Point one
            - Point two

            </div>
            <div class="muyan-col">

            **Right**

            - Point one
            - Point two

            </div>
            </div>
            """
        ),
        SlideLayoutRecipe(
            id: "image-right",
            titleZh: "左文右图", titleEn: "Text + image",
            descZh: "要点在左，图片在右", descEn: "Points on the left, image on the right",
            common: true,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            - 要点一
            - 要点二
            - 要点三

            ![图片说明](assets/image.png)
            """,
            skeletonEn: """
            ## {{title}}

            - Point one
            - Point two
            - Point three

            ![Image caption](assets/image.png)
            """
        ),
        SlideLayoutRecipe(
            id: "quote",
            titleZh: "金句页", titleEn: "Quote",
            descZh: "一句引用，不要太多内容", descEn: "One memorable line, nothing extra",
            common: true,
            placeholderZh: "一句值得记住的话", placeholderEn: "A line worth remembering",
            skeletonZh: """
            > {{title}}
            >
            > —— 出处
            """,
            skeletonEn: """
            > {{title}}
            >
            > — Source
            """
        ),
        SlideLayoutRecipe(
            id: "section",
            titleZh: "章节页", titleEn: "Section",
            descZh: "章节标题 + 简短说明", descEn: "Section title + short lead-in",
            common: true,
            placeholderZh: "章节标题", placeholderEn: "Section title",
            skeletonZh: """
            # {{title}}

            简短说明
            """,
            skeletonEn: """
            # {{title}}

            Short lead-in
            """
        ),
        SlideLayoutRecipe(
            id: "fact",
            titleZh: "数据页", titleEn: "Key number",
            descZh: "大数字 + 一句解释", descEn: "Big number + one-line explanation",
            common: true,
            placeholderZh: "42%", placeholderEn: "42%",
            skeletonZh: """
            ## {{title}}

            一句解释这个数字的话。
            """,
            skeletonEn: """
            ## {{title}}

            One line explaining the number.
            """
        ),
        SlideLayoutRecipe(
            id: "big-points",
            titleZh: "大要点", titleEn: "Big points",
            descZh: "放大的 3 条关键要点", descEn: "Three key points, larger type",
            common: true,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            - 要点一
            - 要点二
            - 要点三
            """,
            skeletonEn: """
            ## {{title}}

            - Point one
            - Point two
            - Point three
            """
        ),
        SlideLayoutRecipe(
            id: "end",
            titleZh: "结束页", titleEn: "Closing",
            descZh: "谢谢 + 联系方式", descEn: "Thank you + contact",
            common: true,
            placeholderZh: "谢谢", placeholderEn: "Thank you",
            skeletonZh: """
            # {{title}}

            联系方式 / 提问时间
            """,
            skeletonEn: """
            # {{title}}

            Contact / Q&A
            """
        ),
        SlideLayoutRecipe(
            id: "center",
            titleZh: "居中页", titleEn: "Centered",
            descZh: "居中标题 + 一句说明", descEn: "Centered title + one line",
            common: false,
            placeholderZh: "居中标题", placeholderEn: "Centered Title",
            skeletonZh: """
            # {{title}}

            一句话说明
            """,
            skeletonEn: """
            # {{title}}

            One line description
            """
        ),
        SlideLayoutRecipe(
            id: "image-left",
            titleZh: "左图右文", titleEn: "Image + text",
            descZh: "图片在左，要点在右", descEn: "Image on the left, points on the right",
            common: false,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            ![图片说明](assets/image.png)

            - 要点一
            - 要点二
            - 要点三
            """,
            skeletonEn: """
            ## {{title}}

            ![Image caption](assets/image.png)

            - Point one
            - Point two
            - Point three
            """
        ),
        SlideLayoutRecipe(
            id: "statement",
            titleZh: "观点页", titleEn: "Statement",
            descZh: "居中强调一句话", descEn: "One centered statement",
            common: false,
            placeholderZh: "一句话观点", placeholderEn: "One clear statement",
            skeletonZh: """
            ## {{title}}

            用一句有力量的话总结。
            """,
            skeletonEn: """
            ## {{title}}

            Make the point in one strong sentence.
            """
        ),
        SlideLayoutRecipe(
            id: "intro",
            titleZh: "介绍页", titleEn: "Intro",
            descZh: "姓名、角色、今天讲什么", descEn: "Name, role, what you will cover",
            common: false,
            placeholderZh: "自我介绍", placeholderEn: "Introduction",
            skeletonZh: """
            # {{title}}

            姓名 / 角色 / 今天分享什么
            """,
            skeletonEn: """
            # {{title}}

            Name / Role / What you will cover
            """
        ),
        SlideLayoutRecipe(
            id: "full",
            titleZh: "全屏图片", titleEn: "Full-bleed image",
            descZh: "无内边距，铺满画面", descEn: "No padding, edge-to-edge media",
            common: false,
            placeholderZh: "全屏图片", placeholderEn: "Full-bleed image",
            skeletonZh: "![全屏图片](assets/full-bleed.jpg)",
            skeletonEn: "![Full-bleed image](assets/full-bleed.jpg)"
        ),
        SlideLayoutRecipe(
            id: "iframe",
            titleZh: "全屏网页", titleEn: "Embedded page",
            descZh: "iframe 占满页面", descEn: "Edge-to-edge iframe",
            common: false,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: "<iframe src=\"https://example.com\" title=\"Embedded page\"></iframe>",
            skeletonEn: "<iframe src=\"https://example.com\" title=\"Embedded page\"></iframe>"
        ),
        SlideLayoutRecipe(
            id: "iframe-left",
            titleZh: "左网页右文字", titleEn: "Iframe + text",
            descZh: "iframe 在左，文字在右", descEn: "Iframe left, text right",
            common: false,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            <iframe src="https://example.com" title="Embedded page"></iframe>

            ## {{title}}

            - 要点一
            - 要点二
            """,
            skeletonEn: """
            <iframe src="https://example.com" title="Embedded page"></iframe>

            ## {{title}}

            - Point one
            - Point two
            """
        ),
        SlideLayoutRecipe(
            id: "iframe-right",
            titleZh: "左文字右网页", titleEn: "Text + iframe",
            descZh: "文字在左，iframe 在右", descEn: "Text left, iframe right",
            common: false,
            placeholderZh: "页面标题", placeholderEn: "Slide Title",
            skeletonZh: """
            ## {{title}}

            - 要点一
            - 要点二

            <iframe src="https://example.com" title="Embedded page"></iframe>
            """,
            skeletonEn: """
            ## {{title}}

            - Point one
            - Point two

            <iframe src="https://example.com" title="Embedded page"></iframe>
            """
        ),
    ]

    static let common: [SlideLayoutRecipe] = all.filter(\.common)
    static let more: [SlideLayoutRecipe] = all.filter { !$0.common }

    static func recipe(for id: String) -> SlideLayoutRecipe? {
        all.first { $0.id == id }
    }

    /// Split a slide source into directive/comment prefix + markdown body and
    /// decide whether a starter skeleton can safely replace the body (empty or
    /// just a single heading placeholder).
    static func analyzeSlideSource(_ source: String) -> SlideLayoutSourceInfo {
        let lines = source.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var i = 0
        while i < lines.count {
            let t = lines[i].trimmingCharacters(in: .whitespaces)
            if t.isEmpty { i += 1; continue }
            if t.hasPrefix("<!--") {
                while i < lines.count {
                    let done = lines[i].contains("-->")
                    i += 1
                    if done { break }
                }
                continue
            }
            if t == "```muyan" || t == "```yaml" || t == "```yml" {
                i += 1
                while i < lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces) == "```" {
                        i += 1
                        break
                    }
                    i += 1
                }
                continue
            }
            break
        }
        let prefix = Array(lines[0..<i]).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let body = Array(lines[i...]).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let nonEmpty = body.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if nonEmpty.isEmpty {
            return SlideLayoutSourceInfo(prefix: prefix, body: body, title: nil, canReplaceBody: true)
        }
        if nonEmpty.count == 1, nonEmpty[0].hasPrefix("#") {
            let title = String(nonEmpty[0].drop(while: { $0 == "#" }))
                .trimmingCharacters(in: .whitespaces)
            return SlideLayoutSourceInfo(prefix: prefix, body: body,
                                         title: title.isEmpty ? nil : title, canReplaceBody: true)
        }
        return SlideLayoutSourceInfo(prefix: prefix, body: body, title: nil, canReplaceBody: false)
    }
}
