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

    // MARK: Deck frontmatter `muyan:`

    static func parseDeck(_ raw: Any, diagnostics: inout [DirectiveDiagnostic]) -> MuyanDeckSpec? {
        guard let dict = raw as? [String: Any] else {
            diagnostics.append(.init(severity: .error, source: .muyan, key: "muyan",
                                     message: L10n.t("muyan 必须是 YAML 映射", "muyan must be a YAML mapping")))
            return nil
        }
        var spec = MuyanDeckSpec()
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
                if let (w, h) = parseSizeValue(v, diagnostics: &diagnostics) {
                    spec.deck.width = w
                    spec.deck.height = h
                }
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
        return spec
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
