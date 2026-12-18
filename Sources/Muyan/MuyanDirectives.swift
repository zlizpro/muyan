import Foundation
import Yams

// MARK: - Directive diagnostics & source

public enum DirectiveSource: String, Codable, Sendable {
    case muyan, reveal, marp, slidev, app
}

public struct DirectiveDiagnostic: Codable, Equatable, Sendable {
    public enum Severity: String, Codable, Sendable {
        case error, warning, info
    }
    public let severity: Severity
    public let source: DirectiveSource
    public let key: String
    public let slideIndex: Int?
    public let line: Int?
    public let message: String

    public init(severity: Severity, source: DirectiveSource, key: String, slideIndex: Int? = nil,
                line: Int? = nil, message: String) {
        self.severity = severity
        self.source = source
        self.key = key
        self.slideIndex = slideIndex
        self.line = line
        self.message = message
    }
}

// MARK: - Muyan Syntax v1 parser (deck + slide block)

/// Parsed slide-level ` ```muyan ` block. `flat` uses canonical SlideDirectives
/// block keys so the compiler can merge it through the same path as legacy
/// dialects. `layers`/`notes`/`listMode` need special handling outside meta.
struct MuyanSlideSpec: Equatable {
    var hasBlock = true
    var flat: [String: String] = [:]
    var layersTop: String?
    var layersBottom: String?
    var notes: String?
    var listMode: String?   // "normal" | "steps"
}

struct MuyanSlideParseResult {
    let blockFound: Bool
    let spec: MuyanSlideSpec?
}

/// Typed deck-level directive model. Parsers populate this; the renderer reads
/// its canonical config dictionary (Reveal config keys) instead of an
/// untyped bag assembled in several places.
struct DeckDirectives: Equatable {
    var theme: String?
    var width: Int?
    var height: Int?
    var transition: String?
    var transitionSpeed: String?
    var backgroundTransition: String?
    var slideNumber: String?
    var showSlideNumber: String?
    var autoSlide: Int?
    var loop: Bool?
    var rtl: Bool?
    var shuffle: Bool?
    var progress: Bool?
    var center: Bool?
    var navigationMode: String?
    var arrowMode: String?
    var mouseWheel: Bool?
    var autoScaling: Bool?
    var codeTheme: String?
    var autoAnimate: Bool?
    var autoAnimateEasing: String?
    var autoAnimateDuration: Double?
    var autoAnimateUnmatched: Bool?
    var autoAnimateStyles: [String]?
    var margin: Double?
    var minScale: Double?
    var maxScale: Double?
    var viewDistance: Int?
    var mobileViewDistance: Int?
    var autoPlayMedia: Bool?
    var preloadIframes: Bool?
    var parallaxBackgroundImage: String?
    var parallaxBackgroundSize: String?
    var parallaxBackgroundRepeat: String?
    var parallaxBackgroundPosition: String?
    var parallaxBackgroundHorizontal: Double?
    var parallaxBackgroundVertical: Double?
    var pdfMaxPagesPerSlide: Int?
    var pdfSeparateFragments: Bool?
    var pdfPageHeightOffset: Int?

    var configFields: [String: Any] {
        var out: [String: Any] = [:]
        if let v = theme { out["theme"] = v }
        if let v = width { out["width"] = v }
        if let v = height { out["height"] = v }
        if let v = transition { out["transition"] = v }
        if let v = transitionSpeed { out["transitionSpeed"] = v }
        if let v = backgroundTransition { out["backgroundTransition"] = v }
        if let v = slideNumber {
            if v == "true" { out["slideNumber"] = true }
            else if v == "false" { out["slideNumber"] = false }
            else { out["slideNumber"] = v }
        }
        if let v = showSlideNumber { out["showSlideNumber"] = v }
        if let v = autoSlide { out["autoSlide"] = v }
        if let v = loop { out["loop"] = v }
        if let v = rtl { out["rtl"] = v }
        if let v = shuffle { out["shuffle"] = v }
        if let v = progress { out["progress"] = v }
        if let v = center { out["center"] = v }
        if let v = navigationMode { out["navigationMode"] = v }
        if let v = arrowMode { out["arrowMode"] = v }
        if let v = mouseWheel { out["mouseWheel"] = v }
        if let v = autoScaling { out["autoScaling"] = v }
        if let v = codeTheme { out["codeTheme"] = v }
        if let v = autoAnimate { out["autoAnimate"] = v }
        if let v = autoAnimateEasing { out["autoAnimateEasing"] = v }
        if let v = autoAnimateDuration { out["autoAnimateDuration"] = v }
        if let v = autoAnimateUnmatched { out["autoAnimateUnmatched"] = v }
        if let v = autoAnimateStyles { out["autoAnimateStyles"] = v.map { $0 as Any } }
        if let v = margin { out["margin"] = v }
        if let v = minScale { out["minScale"] = v }
        if let v = maxScale { out["maxScale"] = v }
        if let v = viewDistance { out["viewDistance"] = v }
        if let v = mobileViewDistance { out["mobileViewDistance"] = v }
        if let v = autoPlayMedia { out["autoPlayMedia"] = v }
        if let v = preloadIframes { out["preloadIframes"] = v }
        if let v = parallaxBackgroundImage { out["parallaxBackgroundImage"] = v }
        if let v = parallaxBackgroundSize { out["parallaxBackgroundSize"] = v }
        if let v = parallaxBackgroundRepeat { out["parallaxBackgroundRepeat"] = v }
        if let v = parallaxBackgroundPosition { out["parallaxBackgroundPosition"] = v }
        if let v = parallaxBackgroundHorizontal { out["parallaxBackgroundHorizontal"] = v }
        if let v = parallaxBackgroundVertical { out["parallaxBackgroundVertical"] = v }
        if let v = pdfMaxPagesPerSlide { out["pdfMaxPagesPerSlide"] = v }
        if let v = pdfSeparateFragments { out["pdfSeparateFragments"] = v }
        if let v = pdfPageHeightOffset { out["pdfPageHeightOffset"] = v }
        return out
    }
}

struct MuyanDeckSpec {
    var version = 1
    var deck = DeckDirectives()
    /// Deck-level values mapped to canonical config keys (deck + global layers).
    var configFields: [String: Any] {
        var out = deck.configFields
        if let gt = globalTop, !gt.isEmpty { out["globalTop"] = gt }
        if let gb = globalBottom, !gb.isEmpty { out["globalBottom"] = gb }
        return out
    }
    /// Defaults for every slide, expressed as a slide flat map.
    var defaultsFlat: [String: String] = [:]
    var defaultsLayersTop: String?
    var defaultsLayersBottom: String?
    var defaultsListMode: String?
    var globalTop: String?
    var globalBottom: String?
    var marpListFragments = "auto"
    var advanced: [String: Any] = [:]
}

enum MuyanDirectiveParser {

    static let deckKeys: Set<String> = DirectiveRegistry.deckKeys
    static let slideKeys: Set<String> = DirectiveRegistry.slideKeys
    static let backgroundKeys: Set<String> = DirectiveRegistry.backgroundKeys
    static let autoAnimateKeys: Set<String> = DirectiveRegistry.autoAnimateKeys
    static let layerKeys: Set<String> = DirectiveRegistry.layerKeys

    static func stringValue(_ value: Any) -> String {
        switch value {
        case let s as String: return s
        case let b as Bool: return b ? "true" : "false"
        case let n as NSNumber: return n.stringValue
        case let arr as [Any]: return arr.map(stringValue).joined(separator: " ")
        default: return "\(value)"
        }
    }

    static func boolValue(_ value: Any) -> Bool? {
        if let b = value as? Bool { return b }
        if let n = value as? NSNumber { return n.boolValue }
        if let s = value as? String {
            switch s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "true", "1", "yes", "on": return true
            case "false", "0", "no", "off": return false
            default: return nil
            }
        }
        return nil
    }

    static func doubleValue(_ value: Any) -> Double? {
        if value is Bool { return nil }
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        if let n = value as? NSNumber {
            if CFGetTypeID(n) == CFBooleanGetTypeID() { return nil }
            return n.doubleValue
        }
        if let s = value as? String {
            return Double(s.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return nil
    }

    static func strictIntValue(_ value: Any) -> Int? {
        guard let d = doubleValue(value), d.isFinite, d == d.rounded() else { return nil }
        return Int(d)
    }

    // MARK: Deck frontmatter `muyan:`

    static func parseDeck(_ raw: Any, diagnostics: inout [DirectiveDiagnostic]) -> MuyanDeckSpec? {
        guard let dict = raw as? [String: Any] else {
            diagnostics.append(.init(severity: .error, source: .muyan, key: "muyan",
                                     message: L10n.t("muyan 必须是 YAML 映射", "muyan must be a YAML mapping")))
            return nil
        }
        var spec = MuyanDeckSpec()
        var explicitWidth: Int?
        var explicitHeight: Int?
        var sawSize = false
        func error(_ key: String, _ message: String) {
            diagnostics.append(.init(severity: .error, source: .muyan, key: key, message: message))
        }
        func warning(_ key: String, _ message: String) {
            diagnostics.append(.init(severity: .warning, source: .muyan, key: key, message: message))
        }
        func number(_ v: Any, _ key: String, positive: Bool = false) -> Double? {
            guard let d = Self.doubleValue(v) else {
                error(key, L10n.t("\(key) 必须是数字", "\(key) must be a number")); return nil
            }
            if positive && d <= 0 {
                error(key, L10n.t("\(key) 必须大于 0", "\(key) must be greater than 0")); return nil
            }
            return d
        }
        func integer(_ v: Any, _ key: String, minimum: Int? = nil) -> Int? {
            guard let n = Self.strictIntValue(v) else {
                error(key, L10n.t("\(key) 必须是整数", "\(key) must be an integer")); return nil
            }
            if let m = minimum, n < m {
                error(key, L10n.t("\(key) 不能小于 \(m)", "\(key) must be at least \(m)")); return nil
            }
            return n
        }
        func flag(_ v: Any, _ key: String) -> Bool? {
            guard let b = Self.boolValue(v) else {
                error(key, L10n.t("\(key) 必须是 true 或 false", "\(key) must be true or false")); return nil
            }
            return b
        }
        func text(_ v: Any, _ key: String) -> String? {
            guard let t = v as? String else {
                error(key, L10n.t("\(key) 必须是字符串", "\(key) must be a string")); return nil
            }
            return t
        }
        if let v = dict["version"] {
            if let n = v as? Int { spec.version = n }
            else if let s = v as? String, let n = Int(s) { spec.version = n }
            else {
                diagnostics.append(.init(severity: .error, source: .muyan, key: "version",
                                         message: L10n.t("muyan.version 必须是整数", "muyan.version must be an integer")))
            }
        }
        if spec.version != 1 {
            diagnostics.append(.init(severity: .error, source: .muyan, key: "version",
                                     message: L10n.t("不支持的 muyan 语法版本 \(spec.version)（仅支持 1）", "unsupported muyan syntax version \(spec.version); only version 1 is supported")))
            return spec
        }
        for (k, v) in dict {
            if !deckKeys.contains(k) {
                diagnostics.append(.init(severity: .error, source: .muyan, key: k,
                                         message: L10n.t("未知 deck 指令“\(k)”", "unknown deck directive '\(k)'")))
                continue
            }
            switch k {
            case "version": break
            case "theme":
                spec.deck.theme = stringValue(v)
            case "size":
                sawSize = true
                if let (w, h) = parseSizeValue(v, diagnostics: &diagnostics) {
                    spec.deck.width = w
                    spec.deck.height = h
                }
            case "width":
                if let n = integer(v, "width", minimum: 1) { explicitWidth = n }
            case "height":
                if let n = integer(v, "height", minimum: 1) { explicitHeight = n }
            case "transition":
                let raw = stringValue(v)
                let valid = SlideDirectives.validTransition(raw)
                if valid.isEmpty {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: "transition",
                                             message: L10n.t("无效的换页动画“\(raw)”", "invalid transition '\(raw)'")))
                } else { spec.deck.transition = valid }
            case "backgroundTransition":
                let raw = stringValue(v)
                let valid = SlideDirectives.validTransition(raw)
                if valid.isEmpty {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: "backgroundTransition",
                                             message: L10n.t("无效的背景切换动画“\(raw)”", "invalid backgroundTransition '\(raw)'")))
                } else { spec.deck.backgroundTransition = valid }
            case "slideNumber":
                if let b = v as? Bool { spec.deck.slideNumber = b ? "true" : "false" }
                else {
                    let s = stringValue(v)
                    let allowed = ["c", "c/t", "t", "h/v", "h/v c/t", "true", "false"]
                    if allowed.contains(s.lowercased()) { spec.deck.slideNumber = s.lowercased() }
                    else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: "invalid slideNumber '\(s)'")) }
                }
            case "transitionSpeed":
                let s = stringValue(v)
                if (DirectiveRegistry.allowedValues("transitionSpeed", scope: .deck) ?? []).contains(s) { spec.deck.transitionSpeed = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("transitionSpeed 只能是 default、fast 或 slow", "transitionSpeed must be default, fast, or slow"))) }
            case "showSlideNumber":
                let s = stringValue(v).lowercased()
                if (DirectiveRegistry.allowedValues("showSlideNumber", scope: .deck) ?? []).contains(s) { spec.deck.showSlideNumber = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: "showSlideNumber must be all, speaker, or print")) }
            case "autoSlide":
                if let n = v as? NSNumber { spec.deck.autoSlide = n.intValue }
                else if let n = Int(stringValue(v)) { spec.deck.autoSlide = n }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("autoSlide 必须是毫秒数字", "autoSlide must be a number (ms)"))) }
            case "loop", "rtl", "shuffle", "progress", "center", "mouseWheel":
                guard let b = boolValue(v) else {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: "\(k) must be boolean"))
                    continue
                }
                switch k {
                case "loop": spec.deck.loop = b
                case "rtl": spec.deck.rtl = b
                case "shuffle": spec.deck.shuffle = b
                case "progress": spec.deck.progress = b
                case "center": spec.deck.center = b
                case "mouseWheel": spec.deck.mouseWheel = b
                default: break
                }
            case "navigationMode":
                let s = stringValue(v)
                if (DirectiveRegistry.allowedValues("navigationMode", scope: .deck) ?? []).contains(s) { spec.deck.navigationMode = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("navigationMode 只能是 default、linear 或 grid", "navigationMode must be default, linear, or grid"))) }
            case "autoScaling":
                if let b = boolValue(v) { spec.deck.autoScaling = b }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("必须是 true / false", "must be boolean"))) }
            case "arrowMode":
                let s = stringValue(v).lowercased()
                if (DirectiveRegistry.allowedValues("arrowMode", scope: .deck) ?? []).contains(s) { spec.deck.arrowMode = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("arrowMode 只能是 standard 或 split", "arrowMode must be standard or split"))) }
            case "codeTheme":
                let s = stringValue(v).lowercased()
                if (DirectiveRegistry.allowedValues("codeTheme", scope: .deck) ?? []).contains(s) { spec.deck.codeTheme = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("codeTheme 只能是 monokai 或 zenburn", "codeTheme must be monokai or zenburn"))) }
            case "marpListFragments":
                let s = stringValue(v).lowercased()
                if (DirectiveRegistry.allowedValues("marpListFragments", scope: .deck) ?? []).contains(s) { spec.marpListFragments = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("marpListFragments 只能是 auto、always 或 off", "marpListFragments must be auto, always, or off"))) }
            case "globalLayers":
                guard let gl = v as? [String: Any] else {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("globalLayers 必须是映射（top / bottom）", "globalLayers must be a mapping")))
                    continue
                }
                for (lk, lv) in gl {
                    if !layerKeys.contains(lk) {
                        diagnostics.append(.init(severity: .error, source: .muyan, key: "globalLayers.\(lk)", message: L10n.t("未知图层“\(lk)”", "unknown layer '\(lk)'")))
                    } else if lk == "top" { spec.globalTop = stringValue(lv) }
                    else { spec.globalBottom = stringValue(lv) }
                }
            case "defaults":
                guard let dm = v as? [String: Any] else {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("defaults 必须是映射", "defaults must be a mapping")))
                    continue
                }
                if let sd = parseSlideMap(dm, slideIndex: nil, keyPrefix: "defaults", diagnostics: &diagnostics) {
                    spec.defaultsFlat = sd.flat
                    spec.defaultsLayersTop = sd.layersTop
                    spec.defaultsLayersBottom = sd.layersBottom
                    spec.defaultsListMode = sd.listMode
                }
            case "autoAnimate":
                if let b = flag(v, "autoAnimate") { spec.deck.autoAnimate = b }
            case "autoAnimateEasing":
                if let t = text(v, "autoAnimateEasing") { spec.deck.autoAnimateEasing = t }
            case "autoAnimateDuration":
                if let d = number(v, "autoAnimateDuration", positive: true) { spec.deck.autoAnimateDuration = d }
            case "autoAnimateUnmatched":
                if let b = flag(v, "autoAnimateUnmatched") { spec.deck.autoAnimateUnmatched = b }
            case "autoAnimateStyles":
                if let arr = v as? [Any] {
                    let items = arr.map { stringValue($0).trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                    spec.deck.autoAnimateStyles = items
                } else if let str = v as? String {
                    spec.deck.autoAnimateStyles = str.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                } else {
                    error("autoAnimateStyles", L10n.t("autoAnimateStyles 应该是字符串列表", "autoAnimateStyles must be a list of strings"))
                }
            case "margin":
                if let d = number(v, "margin") {
                    if d < 0 || d > 1 { warning("margin", L10n.t("margin 通常位于 0–1 之间（0.06 表示 6% 留白）", "margin is normally between 0 and 1 (0.06 = 6%)")) }
                    spec.deck.margin = d
                }
            case "minScale":
                if let d = number(v, "minScale", positive: true) { spec.deck.minScale = d }
            case "maxScale":
                if let d = number(v, "maxScale", positive: true) { spec.deck.maxScale = d }
            case "viewDistance":
                if let n = integer(v, "viewDistance", minimum: 0) { spec.deck.viewDistance = n }
            case "mobileViewDistance":
                if let n = integer(v, "mobileViewDistance", minimum: 0) { spec.deck.mobileViewDistance = n }
            case "autoPlayMedia":
                if let b = flag(v, "autoPlayMedia") { spec.deck.autoPlayMedia = b }
            case "preloadIframes":
                if let b = flag(v, "preloadIframes") { spec.deck.preloadIframes = b }
            case "parallaxBackgroundImage":
                if let t = text(v, "parallaxBackgroundImage") { spec.deck.parallaxBackgroundImage = t }
            case "parallaxBackgroundSize":
                if let t = text(v, "parallaxBackgroundSize") { spec.deck.parallaxBackgroundSize = t }
            case "parallaxBackgroundRepeat":
                if let t = text(v, "parallaxBackgroundRepeat") { spec.deck.parallaxBackgroundRepeat = t }
            case "parallaxBackgroundPosition":
                if let t = text(v, "parallaxBackgroundPosition") { spec.deck.parallaxBackgroundPosition = t }
            case "parallaxBackgroundHorizontal":
                if let d = number(v, "parallaxBackgroundHorizontal") { spec.deck.parallaxBackgroundHorizontal = d }
            case "parallaxBackgroundVertical":
                if let d = number(v, "parallaxBackgroundVertical") { spec.deck.parallaxBackgroundVertical = d }
            case "pdfMaxPagesPerSlide":
                if let n = integer(v, "pdfMaxPagesPerSlide", minimum: 1) { spec.deck.pdfMaxPagesPerSlide = n }
            case "pdfSeparateFragments":
                if let b = flag(v, "pdfSeparateFragments") { spec.deck.pdfSeparateFragments = b }
            case "pdfPageHeightOffset":
                if let n = integer(v, "pdfPageHeightOffset") { spec.deck.pdfPageHeightOffset = n }
            case "advanced":
                guard let am = v as? [String: Any] else {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: L10n.t("advanced 必须是映射", "advanced must be a mapping")))
                    continue
                }
                spec.advanced = am
            default:
                diagnostics.append(.init(severity: .error, source: .muyan, key: k, message: "unhandled deck directive '\(k)'"))
            }
        }
        if let w = explicitWidth { spec.deck.width = w }
        if let h = explicitHeight { spec.deck.height = h }
        if sawSize && (explicitWidth != nil || explicitHeight != nil) {
            warning("size", L10n.t("同时写了 size 和 width/height，宽高以 width/height 为准", "both size and width/height are set; width/height take precedence"))
        }
        if let mn = spec.deck.minScale, let mx = spec.deck.maxScale, mn > mx {
            warning("minScale", L10n.t("minScale 大于 maxScale，缩放范围可能无效", "minScale is greater than maxScale"))
        }
        if !spec.advanced.isEmpty {
            validateAdvancedConfig(spec.advanced, diagnostics: &diagnostics)
            let explicit = Set(spec.deck.configFields.keys)
            for k in spec.advanced.keys.sorted() where explicit.contains(k) {
                warning("advanced.\(k)", L10n.t("advanced.\(k) 覆盖了显式配置的 \(k)", "advanced.\(k) overrides the explicit \(k) setting"))
            }
        }
        return spec
    }

    // MARK: - Advanced (raw Reveal) config validation

    private static let revealBoolKeys: Set<String> = [
        "controls", "controlsTutorial", "progress", "hash", "history", "hashOneBasedIndex",
        "respondToHashChanges", "touch", "loop", "rtl", "shuffle", "fragments", "fragmentInURL",
        "embedded", "help", "pause", "showNotes", "showHiddenSlides", "autoSlideStoppable",
        "previewLinks", "postMessage", "postMessageEvents", "focusBodyOnPageVisibilityChange",
        "hideInactiveCursor", "disableLayout", "autoAnimate", "autoAnimateUnmatched",
        "center", "mouseWheel", "overview", "pdfSeparateFragments"
    ]
    private static let revealNumberKeys: Set<String> = [
        "width", "height", "margin", "minScale", "maxScale", "autoSlide", "autoAnimateDuration",
        "defaultTiming", "parallaxBackgroundHorizontal", "parallaxBackgroundVertical",
        "pdfMaxPagesPerSlide", "pdfPageHeightOffset", "viewDistance", "mobileViewDistance",
        "hideCursorTime"
    ]
    private static let revealStringKeys: Set<String> = [
        "transition", "transitionSpeed", "backgroundTransition", "showSlideNumber", "navigationMode",
        "controlsLayout", "controlsBackArrows", "autoAnimateEasing", "parallaxBackgroundImage",
        "parallaxBackgroundSize", "parallaxBackgroundRepeat", "parallaxBackgroundPosition", "display"
    ]
    private static let revealKnownKeys: Set<String> = revealBoolKeys.union(revealNumberKeys)
        .union(revealStringKeys)
        .union(["slideNumber", "keyboard", "keyboardCondition", "autoAnimateMatcher", "autoAnimateStyles",
                "autoSlideMethod", "autoPlayMedia", "preloadIframes", "plugins", "dependencies", "katex"])

    static func validateAdvancedConfig(_ dict: [String: Any], diagnostics: inout [DirectiveDiagnostic]) {
        func warn(_ key: String, _ message: String) {
            diagnostics.append(.init(severity: .warning, source: .muyan, key: "advanced.\(key)", message: message))
        }
        for (k, v) in dict {
            guard revealKnownKeys.contains(k) else {
                warn(k, L10n.t("未知的 Reveal 配置项“\(k)”，将被 Reveal 忽略", "unknown Reveal config key '\(k)' (Reveal will ignore it)"))
                continue
            }
            if revealBoolKeys.contains(k) {
                if doubleValue(v) == nil && boolValue(v) == nil { warn(k, L10n.t("\(k) 应该是 true 或 false", "\(k) should be true or false")) }
            } else if revealNumberKeys.contains(k) {
                if doubleValue(v) == nil { warn(k, L10n.t("\(k) 应该是数字", "\(k) should be a number")) }
            } else if revealStringKeys.contains(k) {
                if !(v is String) { warn(k, L10n.t("\(k) 应该是字符串", "\(k) should be a string")) }
            } else {
                switch k {
                case "slideNumber":
                    if !(v is Bool) && boolValue(v) == nil && !(v is String) { warn(k, L10n.t("slideNumber 应该是布尔值或 c/t 等字符串", "slideNumber should be a bool or a pattern string")) }
                case "keyboard", "keyboardCondition", "katex":
                    if !(v is Bool) && !(v is [String: Any]) { warn(k, L10n.t("\(k) 应该是布尔值或映射", "\(k) should be a bool or mapping")) }
                case "autoAnimateStyles", "plugins", "dependencies":
                    if !(v is [Any]) { warn(k, L10n.t("\(k) 应该是列表", "\(k) should be a list")) }
                    if k == "plugins" || k == "dependencies" { warn(k, L10n.t("\(k) 由幕演本地管理，进阶配置可能被应用覆盖", "\(k) is managed locally by Muyan and may be overridden")) }
                case "autoAnimateMatcher", "autoSlideMethod":
                    warn(k, L10n.t("\(k) 需要 JS 函数，YAML 中无法表达", "\(k) requires a JS function and cannot be set from YAML"))
                case "autoPlayMedia", "preloadIframes":
                    if doubleValue(v) == nil && boolValue(v) == nil { warn(k, L10n.t("\(k) 应该是 true 或 false", "\(k) should be true or false")) }
                default:
                    break
                }
            }
            // A few high-value value checks.
            if k == "transition" || k == "backgroundTransition", let s = v as? String, SlideDirectives.validTransition(s).isEmpty {
                warn(k, L10n.t("无效的转场“\(s)”", "invalid transition '\(s)'"))
            }
            if k == "transitionSpeed", let s = v as? String, !["default", "fast", "slow"].contains(s) {
                warn(k, L10n.t("transitionSpeed 只能是 default / fast / slow", "transitionSpeed must be default, fast, or slow"))
            }
            if k == "navigationMode", let s = v as? String, !["default", "linear", "grid"].contains(s) {
                warn(k, L10n.t("navigationMode 只能是 default / linear / grid", "navigationMode must be default, linear, or grid"))
            }
            if k == "showSlideNumber", let s = v as? String, !["all", "speaker", "print"].contains(s) {
                warn(k, L10n.t("showSlideNumber 只能是 all / speaker / print", "showSlideNumber must be all, speaker, or print"))
            }
        }
    }

    private static func parseSizeValue(_ value: Any, diagnostics: inout [DirectiveDiagnostic]) -> (Int, Int)? {
        if let s = value as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let presets: [String: (Int, Int)] = [
                "16:9": (1280, 720), "4:3": (1024, 768), "9:16": (720, 1280),
                "3:4": (768, 1024), "1:1": (1080, 1080)
            ]
            if let p = presets[t] { return p }
            let parts = t.split(separator: "x")
            if parts.count == 2, let w = Int(parts[0]), let h = Int(parts[1]), w > 0, h > 0 {
                return (w, h)
            }
            diagnostics.append(.init(severity: .error, source: .muyan, key: "size", message: L10n.t("无效的画幅“\(s)”", "invalid size '\(s)'")))
            return nil
        }
        if let arr = value as? [Any], arr.count == 2,
           let w = (arr[0] as? NSNumber)?.intValue, let h = (arr[1] as? NSNumber)?.intValue, w > 0, h > 0 {
            return (w, h)
        }
        if let m = value as? [String: Any],
           let w = (m["width"] as? NSNumber)?.intValue ?? Int(stringValue(m["width"] ?? "")),
           let h = (m["height"] as? NSNumber)?.intValue ?? Int(stringValue(m["height"] ?? "")), w > 0, h > 0 {
            return (w, h)
        }
        // YAML 1.1 parses unquoted presets like 4:3 as sexagesimal integers.
        // Accept the common presets with a helpful warning instead of failing.
        if let n = value as? NSNumber, !(value is Bool) {
            let artifacts: [Int: (Int, Int, String)] = [
                243: (1024, 768, "4:3"), 969: (1280, 720, "16:9"), 556: (720, 1280, "9:16"),
                184: (768, 1024, "3:4"), 61: (1080, 1080, "1:1")
            ]
            if let a = artifacts[n.intValue] {
                diagnostics.append(.init(severity: .warning, source: .muyan, key: "size",
                                         message: "unquoted size \(a.2) parsed as number; quote it like \"\(a.2)\" (treated as \(a.2))"))
                return (a.0, a.1)
            }
        }
        diagnostics.append(.init(severity: .error, source: .muyan, key: "size", message: L10n.t("size 要加引号，如 \"16:9\" / \"4:3\" / \"1280x720\"，或用 [w,h] / {width,height}", "size must be quoted like \"16:9\" / \"4:3\" / \"1280x720\" or [w,h] / {width,height}")))
        return nil
    }

    // MARK: Slide block ` ```muyan `

    // Last valid slide spec per document, used while a block is mid-edit and
    // its YAML is temporarily invalid (Markdown 边写边演示).
    nonisolated(unsafe) private static let cacheLock = NSLock()
    nonisolated(unsafe) private static var lastValidSlides: [String: [Int: MuyanSlideSpec]] = [:]

    static func rememberValidSlide(baseURL: URL?, slideIndex: Int, spec: MuyanSlideSpec) {
        guard let key = baseURL?.standardizedFileURL.path else { return }
        cacheLock.lock(); defer { cacheLock.unlock() }
        lastValidSlides[key, default: [:]][slideIndex] = spec
    }

    static func lastValidSlide(baseURL: URL?, slideIndex: Int) -> MuyanSlideSpec? {
        guard let key = baseURL?.standardizedFileURL.path else { return nil }
        cacheLock.lock(); defer { cacheLock.unlock() }
        return lastValidSlides[key]?[slideIndex]
    }

    static func clearSlideCache() {
        cacheLock.lock(); defer { cacheLock.unlock() }
        lastValidSlides = [:]
    }

    /// Extract a leading ```muyan block from slide lines, blanking its lines in
    /// place to keep source line numbers stable.
    static func extractSlideBlockResult(from slideLines: inout [String], slideIndex: Int,
                                        diagnostics: inout [DirectiveDiagnostic]) -> MuyanSlideParseResult {
        var start: Int?
        for (i, line) in slideLines.enumerated() {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.isEmpty { continue }
            if t == "```muyan" { start = i }
            break
        }
        guard let start else { return MuyanSlideParseResult(blockFound: false, spec: nil) }
        var end: Int?
        for j in (start + 1)..<slideLines.count {
            if slideLines[j].trimmingCharacters(in: .whitespaces) == "```" { end = j; break }
        }
        guard let end else {
            diagnostics.append(.init(severity: .error, source: .muyan, key: "muyan", slideIndex: slideIndex,
                                     line: start + 1, message: L10n.t("```muyan 块没有闭合", "unclosed ```muyan block")))
            // Keep the unclosed block in markdown so the author can still see
            // and finish typing it; do not treat it as directives.
            return MuyanSlideParseResult(blockFound: true, spec: nil)
        }
        let yaml = Array(slideLines[(start + 1)..<end]).joined(separator: "\n")
        for i in start...end { slideLines[i] = "" }
        guard let parsed = try? Yams.load(yaml: yaml), let dict = parsed as? [String: Any] else {
            diagnostics.append(.init(severity: .error, source: .muyan, key: "muyan", slideIndex: slideIndex,
                                     line: start + 1, message: L10n.t("muyan 块里的 YAML 格式有误", "invalid YAML in muyan block")))
            return MuyanSlideParseResult(blockFound: true, spec: nil)
        }
        let spec = parseSlideMap(dict, slideIndex: slideIndex, keyPrefix: "", diagnostics: &diagnostics)
        return MuyanSlideParseResult(blockFound: true, spec: spec)
    }

    static func extractSlideBlock(from slideLines: inout [String], slideIndex: Int,
                                  diagnostics: inout [DirectiveDiagnostic]) -> MuyanSlideSpec? {
        extractSlideBlockResult(from: &slideLines, slideIndex: slideIndex, diagnostics: &diagnostics).spec
    }

    static func parseSlideMap(_ dict: [String: Any], slideIndex: Int?, keyPrefix: String,
                              diagnostics: inout [DirectiveDiagnostic]) -> MuyanSlideSpec? {
        var spec = MuyanSlideSpec()
        func keyName(_ k: String) -> String { keyPrefix.isEmpty ? k : "\(keyPrefix).\(k)" }
        for (k, v) in dict {
            if !slideKeys.contains(k) && k != "slideTop" && k != "slideBottom" {
                diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                         message: L10n.t("未知页面指令“\(k)”", "unknown slide directive '\(k)'")))
                continue
            }
            switch k {
            case "version":
                if let n = Int(stringValue(v)), n != 1 {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                             message: L10n.t("不支持的 muyan 语法版本 \(n)", "unsupported muyan syntax version \(n)")))
                }
            case "layout":
                let raw = stringValue(v).trimmingCharacters(in: .whitespacesAndNewlines)
                let normalized = raw.lowercased().replacingOccurrences(of: "_", with: "-").replacingOccurrences(of: " ", with: "-")
                if DirectiveRegistry.layoutValues.contains(normalized) {
                    spec.flat["layout"] = normalized
                } else {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                             message: L10n.t("未知布局“\(raw)”", "unknown layout '\(raw)'")))
                }
            case "class":
                spec.flat["class"] = stringValue(v)
            case "color":
                spec.flat["color"] = stringValue(v)
            case "transition":
                let raw = stringValue(v)
                let valid = SlideDirectives.validTransition(raw)
                if valid.isEmpty {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                             message: L10n.t("无效的换页动画“\(raw)”", "invalid transition '\(raw)'")))
                } else { spec.flat["transition"] = valid }
            case "visibility":
                let s = stringValue(v).lowercased()
                if (DirectiveRegistry.allowedValues("visibility", scope: .slide) ?? []).contains(s) { spec.flat["visibility"] = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                                message: L10n.t("visibility 只能是 normal、hidden 或 uncounted", "visibility must be normal, hidden, or uncounted"))) }
            case "paginate":
                if let b = v as? Bool { spec.flat["paginate"] = b ? "true" : "false" }
                else {
                    let s = stringValue(v).lowercased()
                    if ["true", "false", "skip"].contains(s) { spec.flat["paginate"] = s }
                    else { diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                                    message: L10n.t("paginate 只能是 true、false 或 skip", "paginate must be true, false, or skip"))) }
                }
            case "autoScaling":
                if let b = boolValue(v) { spec.flat["autoScaling"] = b ? "true" : "false" }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                                message: L10n.t("autoScaling 必须是 true / false", "autoScaling must be boolean"))) }
            case "list":
                let s = stringValue(v).lowercased()
                if (DirectiveRegistry.allowedValues("list", scope: .slide) ?? []).contains(s) { spec.listMode = s }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                                message: L10n.t("list 只能是 normal 或 steps", "list must be normal or steps"))) }
            case "notes":
                spec.notes = stringValue(v)
            case "slideTop":
                spec.layersTop = stringValue(v)
            case "slideBottom":
                spec.layersBottom = stringValue(v)
            case "layers":
                guard let lm = v as? [String: Any] else {
                    diagnostics.append(.init(severity: .error, source: .muyan, key: keyName(k), slideIndex: slideIndex,
                                             message: L10n.t("layers 必须是含 top/bottom 的映射", "layers must be a mapping with top/bottom")))
                    continue
                }
                for (lk, lv) in lm {
                    if !layerKeys.contains(lk) {
                        diagnostics.append(.init(severity: .error, source: .muyan, key: keyName("layers.\(lk)"), slideIndex: slideIndex,
                                                 message: L10n.t("未知图层“\(lk)”", "unknown layer '\(lk)'")))
                    } else if lk == "top" { spec.layersTop = stringValue(lv) }
                    else { spec.layersBottom = stringValue(lv) }
                }
            case "background":
                parseBackground(v, into: &spec.flat, keyPrefix: keyPrefix, slideIndex: slideIndex, diagnostics: &diagnostics)
            case "autoAnimate":
                parseAutoAnimate(v, into: &spec.flat, keyPrefix: keyPrefix, slideIndex: slideIndex, diagnostics: &diagnostics)
            default:
                break
            }
        }
        return spec
    }

    private static func parseBackground(_ value: Any, into flat: inout [String: String], keyPrefix: String,
                                        slideIndex: Int?, diagnostics: inout [DirectiveDiagnostic]) {
        if let s = value as? String {
            let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if t.hasPrefix("#") || t.lowercased().hasPrefix("rgb") || t.lowercased().hasPrefix("hsl") {
                flat["backgroundColor"] = t
            } else {
                flat["backgroundImage"] = t
            }
            return
        }
        guard let m = value as? [String: Any] else {
            diagnostics.append(.init(severity: .error, source: .muyan, key: keyPrefix.isEmpty ? "background" : "\(keyPrefix).background",
                                     slideIndex: slideIndex, message: L10n.t("background 必须是颜色/图片字符串或映射", "background must be a color/image string or mapping")))
            return
        }
        var color: String?
        var image: String?
        var gradient: String?
        for (k, v) in m {
            if !backgroundKeys.contains(k) {
                diagnostics.append(.init(severity: .error, source: .muyan,
                                         key: keyPrefix.isEmpty ? "background.\(k)" : "\(keyPrefix).background.\(k)",
                                         slideIndex: slideIndex, message: L10n.t("未知背景字段“\(k)”", "unknown background field '\(k)'")))
                continue
            }
            let val = stringValue(v)
            switch k {
            case "color": color = val; flat["backgroundColor"] = val
            case "image": image = val; flat["backgroundImage"] = val
            case "gradient": gradient = val; flat["backgroundGradient"] = val
            case "size": flat["backgroundSize"] = val
            case "position": flat["backgroundPosition"] = val
            case "repeat": flat["backgroundRepeat"] = val
            case "opacity": flat["backgroundOpacity"] = val
            case "video": flat["backgroundVideo"] = val
            case "iframe": flat["backgroundIframe"] = val
            case "transition":
                let valid = SlideDirectives.validTransition(val)
                if valid.isEmpty {
                    diagnostics.append(.init(severity: .error, source: .muyan,
                                             key: keyPrefix.isEmpty ? "background.transition" : "\(keyPrefix).background.transition",
                                             slideIndex: slideIndex, message: L10n.t("无效的背景切换动画“\(val)”", "invalid background transition '\(val)'")))
                } else { flat["backgroundTransition"] = valid }
            default: break
            }
        }
        if [color, image, gradient].compactMap({ $0 }).count > 1 {
            diagnostics.append(.init(severity: .warning, source: .muyan,
                                     key: keyPrefix.isEmpty ? "background" : "\(keyPrefix).background",
                                     slideIndex: slideIndex,
                                     message: L10n.t("background 同时写了 color/image/gradient，按 gradient > image > color 生效", "background specifies multiple of color/image/gradient; effective order is gradient > image > color")))
        }
    }

    private static func parseAutoAnimate(_ value: Any, into flat: inout [String: String], keyPrefix: String,
                                         slideIndex: Int?, diagnostics: inout [DirectiveDiagnostic]) {
        if let b = boolValue(value) {
            flat["autoAnimate"] = b ? "true" : "false"
            return
        }
        guard let m = value as? [String: Any] else {
            diagnostics.append(.init(severity: .error, source: .muyan,
                                     key: keyPrefix.isEmpty ? "autoAnimate" : "\(keyPrefix).autoAnimate",
                                     slideIndex: slideIndex, message: L10n.t("autoAnimate 必须是布尔值或映射", "autoAnimate must be boolean or mapping")))
            return
        }
        for (k, v) in m {
            if !autoAnimateKeys.contains(k) {
                diagnostics.append(.init(severity: .error, source: .muyan,
                                         key: keyPrefix.isEmpty ? "autoAnimate.\(k)" : "\(keyPrefix).autoAnimate.\(k)",
                                         slideIndex: slideIndex, message: L10n.t("未知 autoAnimate 字段“\(k)”", "unknown autoAnimate field '\(k)'")))
                continue
            }
            switch k {
            case "enabled":
                if let b = boolValue(v) { flat["autoAnimate"] = b ? "true" : "false" }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: "autoAnimate.enabled",
                                                slideIndex: slideIndex, message: L10n.t("enabled 必须是 true / false", "enabled must be boolean"))) }
            case "duration": flat["autoAnimateDuration"] = stringValue(v)
            case "easing": flat["autoAnimateEasing"] = stringValue(v)
            case "unmatched": flat["autoAnimateUnmatched"] = stringValue(v)
            case "id": flat["autoAnimateId"] = stringValue(v)
            case "restart":
                if let b = boolValue(v) { flat["autoAnimateRestart"] = b ? "true" : "false" }
                else { diagnostics.append(.init(severity: .error, source: .muyan, key: "autoAnimate.restart",
                                                slideIndex: slideIndex, message: L10n.t("restart 必须是 true / false", "restart must be boolean"))) }
            default: break
            }
        }
    }
}
