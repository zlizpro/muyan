import Foundation

/// Single source of truth for user-facing directive metadata.
/// Parsers, completions, slash menu, cheat sheet, settings and preflight must
/// read from here instead of keeping their own key/enum lists.
enum DirectiveScope: String, Codable, Sendable {
    case deck
    case slide
    case background
    case autoAnimate
    case layers
}

enum DirectiveValueKind: String, Codable, Sendable {
    case string
    case bool
    case color
    case length
    case url
    case enumeration
    case mapping
    case mixed
}

enum DirectiveOrigin: String, Codable, Sendable {
    case reveal
    case muyan
}

struct DirectiveDef: Equatable, Sendable {
    let id: String
    let scope: DirectiveScope
    let aliases: [String]
    let valueKind: DirectiveValueKind
    let allowedValues: [String]
    let localizedTitle: String
    let localizedDetail: String
    let origin: DirectiveOrigin

    init(_ id: String, scope: DirectiveScope, aliases: [String] = [],
         valueKind: DirectiveValueKind = .mixed, allowedValues: [String] = [],
         localizedTitle: String = "", localizedDetail: String = "",
         origin: DirectiveOrigin = .reveal) {
        self.id = id
        self.scope = scope
        self.aliases = aliases
        self.valueKind = valueKind
        self.allowedValues = allowedValues
        self.localizedTitle = localizedTitle
        self.localizedDetail = localizedDetail
        self.origin = origin
    }
}

enum DirectiveRegistry {
    static let transitionValues: [String] = ["none", "fade", "slide", "zoom", "convex", "concave"]
    static let layoutValues: [String] = [
        "default", "cover", "center", "two-cols", "two-cols-header", "image-right", "image-left",
        "quote", "section", "fact", "statement", "full", "intro", "end", "big-points",
        "iframe", "iframe-left", "iframe-right"
    ]

    static let deckDefs: [DirectiveDef] = [
        .init("version", scope: .deck, valueKind: .length, localizedTitle: "语法版本", localizedDetail: "Muyan 语法版本，当前为 1", origin: .muyan),
        .init("theme", scope: .deck, valueKind: .string, localizedTitle: "主题", localizedDetail: "演示主题"),
        .init("size", scope: .deck, valueKind: .mixed, localizedTitle: "画幅", localizedDetail: "16:9 / 4:3 / 9:16 / 1280x720 / {width,height}", origin: .muyan),
        .init("width", scope: .deck, valueKind: .length, localizedTitle: "画布宽度", localizedDetail: "逻辑画布宽度（像素），等价于 size"),
        .init("height", scope: .deck, valueKind: .length, localizedTitle: "画布高度", localizedDetail: "逻辑画布高度（像素），等价于 size"),
        .init("transition", scope: .deck, valueKind: .enumeration, allowedValues: transitionValues, localizedTitle: "全局换页动画", localizedDetail: "none / fade / slide / zoom / convex / concave"),
        .init("transitionSpeed", scope: .deck, valueKind: .enumeration, allowedValues: ["default", "fast", "slow"], localizedTitle: "换页速度", localizedDetail: "default / fast / slow"),
        .init("backgroundTransition", scope: .deck, valueKind: .enumeration, allowedValues: transitionValues, localizedTitle: "全局背景切换", localizedDetail: "背景切换动画"),
        .init("slideNumber", scope: .deck, valueKind: .mixed, localizedTitle: "页码", localizedDetail: "true / false / c/t / c / t"),
        .init("showSlideNumber", scope: .deck, valueKind: .enumeration, allowedValues: ["all", "speaker", "print"], localizedTitle: "页码显示位置", localizedDetail: "all / speaker / print"),
        .init("autoSlide", scope: .deck, valueKind: .length, localizedTitle: "自动播放间隔", localizedDetail: "毫秒，0 为关闭"),
        .init("loop", scope: .deck, valueKind: .bool, localizedTitle: "循环播放", localizedDetail: "播放到末尾后回到开头"),
        .init("rtl", scope: .deck, valueKind: .bool, localizedTitle: "从右到左", localizedDetail: "RTL 布局"),
        .init("shuffle", scope: .deck, valueKind: .bool, localizedTitle: "随机顺序", localizedDetail: "打乱幻灯片顺序"),
        .init("progress", scope: .deck, valueKind: .bool, localizedTitle: "进度条", localizedDetail: "显示演示进度条"),
        .init("center", scope: .deck, valueKind: .bool, localizedTitle: "内容居中", localizedDetail: "页面内容垂直居中"),
        .init("navigationMode", scope: .deck, valueKind: .enumeration, allowedValues: ["default", "linear", "grid"], localizedTitle: "导航模式", localizedDetail: "default / linear"),
        .init("arrowMode", scope: .deck, valueKind: .enumeration, allowedValues: ["standard", "split"], localizedTitle: "方向键模式", localizedDetail: "standard / split", origin: .muyan),
        .init("mouseWheel", scope: .deck, valueKind: .bool, localizedTitle: "鼠标滚轮翻页", localizedDetail: "允许滚轮切页"),
        .init("autoScaling", scope: .deck, valueKind: .bool, localizedTitle: "自动缩放", localizedDetail: "内容溢出时自动缩放", origin: .muyan),
        .init("autoAnimate", scope: .deck, valueKind: .bool, localizedTitle: "默认自动动画", localizedDetail: "Reveal autoAnimate 全局开关"),
        .init("autoAnimateEasing", scope: .deck, valueKind: .string, localizedTitle: "自动动画缓动", localizedDetail: "autoAnimate 全局缓动，如 ease / ease-out"),
        .init("autoAnimateDuration", scope: .deck, valueKind: .length, localizedTitle: "自动动画时长", localizedDetail: "autoAnimate 全局时长（秒）"),
        .init("autoAnimateUnmatched", scope: .deck, valueKind: .bool, localizedTitle: "自动动画未匹配元素", localizedDetail: "未匹配元素是否淡入淡出"),
        .init("autoAnimateStyles", scope: .deck, valueKind: .mixed, localizedTitle: "自动动画样式列表", localizedDetail: "autoAnimate 参与补间的 CSS 属性列表"),
        .init("codeTheme", scope: .deck, valueKind: .enumeration, allowedValues: ["monokai", "zenburn"], localizedTitle: "代码高亮主题", localizedDetail: "monokai / zenburn", origin: .muyan),
        .init("margin", scope: .deck, valueKind: .length, localizedTitle: "画布留白", localizedDetail: "Reveal margin，如 0.06"),
        .init("minScale", scope: .deck, valueKind: .length, localizedTitle: "最小缩放", localizedDetail: "Reveal minScale，如 0.2"),
        .init("maxScale", scope: .deck, valueKind: .length, localizedTitle: "最大缩放", localizedDetail: "Reveal maxScale，如 2"),
        .init("viewDistance", scope: .deck, valueKind: .length, localizedTitle: "预渲染距离", localizedDetail: "Reveal viewDistance"),
        .init("mobileViewDistance", scope: .deck, valueKind: .length, localizedTitle: "移动端预渲染距离", localizedDetail: "Reveal mobileViewDistance"),
        .init("autoPlayMedia", scope: .deck, valueKind: .bool, localizedTitle: "自动播放媒体", localizedDetail: "Reveal autoPlayMedia"),
        .init("preloadIframes", scope: .deck, valueKind: .bool, localizedTitle: "预加载 iframe", localizedDetail: "Reveal preloadIframes"),
        .init("parallaxBackgroundImage", scope: .deck, valueKind: .url, localizedTitle: "视差背景图", localizedDetail: "Reveal parallaxBackgroundImage"),
        .init("parallaxBackgroundSize", scope: .deck, valueKind: .string, localizedTitle: "视差背景尺寸", localizedDetail: "Reveal parallaxBackgroundSize"),
        .init("parallaxBackgroundRepeat", scope: .deck, valueKind: .string, localizedTitle: "视差背景平铺", localizedDetail: "Reveal parallaxBackgroundRepeat"),
        .init("parallaxBackgroundPosition", scope: .deck, valueKind: .string, localizedTitle: "视差背景位置", localizedDetail: "Reveal parallaxBackgroundPosition"),
        .init("parallaxBackgroundHorizontal", scope: .deck, valueKind: .length, localizedTitle: "视差水平速度", localizedDetail: "Reveal parallaxBackgroundHorizontal"),
        .init("parallaxBackgroundVertical", scope: .deck, valueKind: .length, localizedTitle: "视差垂直速度", localizedDetail: "Reveal parallaxBackgroundVertical"),
        .init("pdfMaxPagesPerSlide", scope: .deck, valueKind: .length, localizedTitle: "PDF 每页最多页数", localizedDetail: "Reveal pdfMaxPagesPerSlide"),
        .init("pdfSeparateFragments", scope: .deck, valueKind: .bool, localizedTitle: "PDF 拆分片段页", localizedDetail: "Reveal pdfSeparateFragments"),
        .init("pdfPageHeightOffset", scope: .deck, valueKind: .length, localizedTitle: "PDF 页高偏移", localizedDetail: "Reveal pdfPageHeightOffset"),
        .init("marpListFragments", scope: .deck, valueKind: .enumeration, allowedValues: ["auto", "always", "off"], localizedTitle: "列表分步策略", localizedDetail: "auto / always / off", origin: .muyan),
        .init("globalLayers", scope: .deck, valueKind: .mapping, localizedTitle: "全局层", localizedDetail: "top / bottom 全局文字层", origin: .muyan),
        .init("defaults", scope: .deck, valueKind: .mapping, localizedTitle: "页面默认值", localizedDetail: "所有页面默认指令", origin: .muyan),
        .init("advanced", scope: .deck, valueKind: .mapping, localizedTitle: "高级透传", localizedDetail: "原始 Reveal 配置", origin: .muyan),
    ]

    static let slideDefs: [DirectiveDef] = [
        .init("version", scope: .slide, valueKind: .length, localizedTitle: "语法版本", localizedDetail: "当前为 1", origin: .muyan),
        .init("layout", scope: .slide, valueKind: .enumeration, allowedValues: layoutValues, localizedTitle: "布局", localizedDetail: "页面布局", origin: .muyan),
        .init("class", scope: .slide, aliases: ["className"], valueKind: .string, localizedTitle: "样式类", localizedDetail: "追加 class"),
        .init("background", scope: .slide, aliases: ["backgroundColor", "backgroundImage", "backgroundGradient"], valueKind: .mixed, localizedTitle: "背景", localizedDetail: "颜色 / 图片 / 渐变 / 视频 / iframe"),
        .init("color", scope: .slide, valueKind: .color, localizedTitle: "文字颜色", localizedDetail: "本页文字颜色"),
        .init("transition", scope: .slide, valueKind: .enumeration, allowedValues: transitionValues, localizedTitle: "换页动画", localizedDetail: "本页换页动画"),
        .init("visibility", scope: .slide, valueKind: .enumeration, allowedValues: ["normal", "hidden", "uncounted"], localizedTitle: "可见性", localizedDetail: "normal / hidden / uncounted", origin: .muyan),
        .init("paginate", scope: .slide, valueKind: .enumeration, allowedValues: ["true", "false", "skip"], localizedTitle: "页码", localizedDetail: "true / false / skip", origin: .muyan),
        .init("autoScaling", scope: .slide, valueKind: .bool, localizedTitle: "自动缩放", localizedDetail: "本页内容自动缩放", origin: .muyan),
        .init("list", scope: .slide, valueKind: .enumeration, allowedValues: ["normal", "steps"], localizedTitle: "列表", localizedDetail: "normal / steps", origin: .muyan),
        .init("autoAnimate", scope: .slide, valueKind: .mixed, localizedTitle: "自动动画", localizedDetail: "布尔或配置对象"),
        .init("layers", scope: .slide, valueKind: .mapping, localizedTitle: "本页层", localizedDetail: "top / bottom", origin: .muyan),
        .init("notes", scope: .slide, valueKind: .string, localizedTitle: "演讲者备注", localizedDetail: "本页备注", origin: .muyan),
    ]

    static let backgroundDefs: [DirectiveDef] = [
        .init("color", scope: .background, valueKind: .color, localizedTitle: "背景色", localizedDetail: "CSS 颜色"),
        .init("image", scope: .background, valueKind: .url, localizedTitle: "背景图", localizedDetail: "相对路径或 URL"),
        .init("gradient", scope: .background, valueKind: .string, localizedTitle: "渐变背景", localizedDetail: "CSS 渐变"),
        .init("size", scope: .background, valueKind: .string, localizedTitle: "背景尺寸", localizedDetail: "cover / contain / auto …"),
        .init("position", scope: .background, valueKind: .string, localizedTitle: "背景位置", localizedDetail: "center / top left …"),
        .init("repeat", scope: .background, valueKind: .string, localizedTitle: "背景平铺", localizedDetail: "no-repeat / repeat …"),
        .init("opacity", scope: .background, valueKind: .length, localizedTitle: "背景透明度", localizedDetail: "0–1"),
        .init("video", scope: .background, valueKind: .url, localizedTitle: "背景视频", localizedDetail: "本地路径或 URL"),
        .init("iframe", scope: .background, valueKind: .url, localizedTitle: "背景网页", localizedDetail: "仅展示，不支持交互"),
        .init("transition", scope: .background, valueKind: .enumeration, allowedValues: transitionValues, localizedTitle: "背景切换", localizedDetail: "背景切换动画"),
    ]

    static let autoAnimateDefs: [DirectiveDef] = [
        .init("enabled", scope: .autoAnimate, valueKind: .bool, localizedTitle: "启用", localizedDetail: "是否开启自动动画"),
        .init("duration", scope: .autoAnimate, valueKind: .length, localizedTitle: "时长", localizedDetail: "秒"),
        .init("easing", scope: .autoAnimate, valueKind: .string, localizedTitle: "缓动", localizedDetail: "CSS easing 或 cubic-bezier()"),
        .init("unmatched", scope: .autoAnimate, valueKind: .bool, localizedTitle: "未匹配元素淡入淡出", localizedDetail: "false 关闭"),
        .init("id", scope: .autoAnimate, valueKind: .string, localizedTitle: "分组 ID", localizedDetail: "隔离动画分组"),
        .init("restart", scope: .autoAnimate, valueKind: .bool, localizedTitle: "重新开始匹配", localizedDetail: "中断连续动画链"),
    ]

    static let layerDefs: [DirectiveDef] = [
        .init("top", scope: .layers, valueKind: .string, localizedTitle: "顶部层", localizedDetail: "页面顶部文字"),
        .init("bottom", scope: .layers, valueKind: .string, localizedTitle: "底部层", localizedDetail: "页面底部文字"),
    ]

    static let deckKeys: Set<String> = Set(deckDefs.map(\.id))
    static let slideKeys: Set<String> = Set(slideDefs.map(\.id))
    static let backgroundKeys: Set<String> = Set(backgroundDefs.map(\.id))
    static let autoAnimateKeys: Set<String> = Set(autoAnimateDefs.map(\.id))
    static let layerKeys: Set<String> = Set(layerDefs.map(\.id))

    static func defs(for scope: DirectiveScope) -> [DirectiveDef] {
        switch scope {
        case .deck: return deckDefs
        case .slide: return slideDefs
        case .background: return backgroundDefs
        case .autoAnimate: return autoAnimateDefs
        case .layers: return layerDefs
        }
    }

    static func def(_ id: String, scope: DirectiveScope) -> DirectiveDef? {
        defs(for: scope).first { $0.id == id || $0.aliases.contains(id) }
    }

    static func allowedValues(_ id: String, scope: DirectiveScope) -> [String]? {
        guard let d = def(id, scope: scope), !d.allowedValues.isEmpty else { return nil }
        return d.allowedValues
    }
    /// Human-friendly localized label for an enum value; the inserted syntax
    /// still uses the raw `value`.
    static func localizedValueTitle(_ value: String, key: String) -> String {
        switch key {
        case "layout":
            let map: [String: (String, String)] = [
                "default": ("默认", "Default"),
                "cover": ("封面", "Cover"), "center": ("居中", "Center"),
                "two-cols": ("双栏", "Two columns"), "two-cols-header": ("双栏+页标题", "Two cols header"),
                "image-right": ("左文右图", "Image right"), "image-left": ("左图右文", "Image left"),
                "quote": ("引用", "Quote"), "section": ("章节", "Section"), "fact": ("数据", "Fact"),
                "statement": ("声明", "Statement"), "full": ("全屏", "Full"), "intro": ("介绍", "Intro"),
                "end": ("结束", "End"), "big-points": ("大要点", "Big points"),
                "iframe": ("全屏 iframe", "Full iframe"), "iframe-left": ("左 iframe 右文字", "Iframe left, text right"),
                "iframe-right": ("左文字右 iframe", "Text left, iframe right")
            ]
            if let p = map[value] { return L10n.t(p.0, p.1) }
        case "transition", "backgroundTransition":
            let map: [String: (String, String)] = [
                "none": ("无动画", "None"), "fade": ("淡入", "Fade"), "slide": ("平移", "Slide"),
                "zoom": ("缩放", "Zoom"), "convex": ("凸面", "Convex"), "concave": ("凹面", "Concave")
            ]
            if let p = map[value] { return L10n.t(p.0, p.1) }
        case "visibility":
            let map: [String: (String, String)] = [
                "normal": ("正常显示", "Normal"), "hidden": ("隐藏本页", "Hidden"), "uncounted": ("不计入总页数", "Uncounted")
            ]
            if let p = map[value] { return L10n.t(p.0, p.1) }
        case "paginate":
            let map: [String: (String, String)] = [
                "true": ("显示页码", "Show number"), "false": ("隐藏页码", "Hide number"), "skip": ("本页隐藏页码", "Skip this slide")
            ]
            if let p = map[value] { return L10n.t(p.0, p.1) }
        case "list":
            let map: [String: (String, String)] = [
                "normal": ("普通列表", "Normal list"), "steps": ("逐条出现", "Step by step")
            ]
            if let p = map[value] { return L10n.t(p.0, p.1) }
        case "arrowMode":
            return value == "split" ? L10n.t("分离模式（split）", "Split") : L10n.t("标准模式（standard）", "Standard")
        case "marpListFragments":
            let map: [String: (String, String)] = [
                "auto": ("自动兼容（auto）", "Auto"), "always": ("总是分步（always）", "Always"), "off": ("关闭（off）", "Off")
            ]
            if let p = map[value] { return L10n.t(p.0, p.1) }
        default:
            break
        }
        return value
    }

}
