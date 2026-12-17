import Foundation

/// Canonical slide-level directive model. Every supported input syntax
/// (block YAML, Marp comment directives, Reveal `.slide` meta) is normalized
/// into this struct and rendered to Reveal attributes in one place.
struct SlideDirectives: Equatable {
    static let transitionValues: Set<String> = Set(DirectiveRegistry.transitionValues)
    static func validTransition(_ value: String) -> String {
        let v = value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return transitionValues.contains(v) ? v : ""
    }
    var layout: String = ""
    var classNames: String = ""
    var color: String = ""
    var backgroundColor: String = ""
    var backgroundGradient: String = ""
    var backgroundImage: String = ""
    var backgroundSize: String = ""
    var backgroundPosition: String = ""
    var backgroundRepeat: String = ""
    var backgroundOpacity: String = ""
    var backgroundVideo: String = ""
    var backgroundIframe: String = ""
    var backgroundTransition: String = ""
    var transition: String = ""
    var visibility: String = ""
    var autoScaling: String = ""
    var autoAnimate: Bool = false
    var autoAnimateDuration: String = ""
    var autoAnimateEasing: String = ""
    var autoAnimateUnmatched: String = ""
    var autoAnimateId: String = ""
    var autoAnimateRestart: Bool = false
    var paginate: String = ""

    private mutating func appendClass(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let existing = classNames.split(separator: " ").map(String.init)
        var merged = existing
        for token in trimmed.split(separator: " ").map(String.init) where !merged.contains(token) {
            merged.append(token)
        }
        classNames = merged.joined(separator: " ")
    }

    private mutating func setLayout(_ value: String) {
        let slug = value.lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .replacingOccurrences(of: " ", with: "-")
        guard !slug.isEmpty else { return }
        if slug == "default" { layout = ""; return }
        layout = "layout-\(slug)"
    }

    private static func truthy(_ v: String) -> Bool {
        ["true", "1", "yes", "on"].contains(v.lowercased())
    }

    /// Valueless HTML attributes (e.g. `data-auto-animate`) mean true;
    /// explicit "false"/"0"/"no"/"off" must turn the flag off.
    private static func flagTruthy(_ v: String) -> Bool {
        let t = v.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return t.isEmpty || truthy(t)
    }

    private static func cleanURL(_ value: String) -> String {
        var v = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.hasPrefix("url("), v.hasSuffix(")") {
            v = String(v.dropFirst(4).dropLast()).trimmingCharacters(in: .whitespaces)
            if v.count >= 2, (v.hasPrefix("\"") || v.hasPrefix("'")), v.hasSuffix(String(v.first!)) {
                v = String(v.dropFirst().dropLast())
            }
        }
        return v
    }

    /// Marp local directives / frontmatter globals (`_class`, `_backgroundColor`, …)
    mutating func mergeMarp(_ dirs: [String: String]) {
        for (key, value) in dirs where !value.isEmpty {
            switch key {
            case "class": classNames = value
            case "layout": setLayout(value)
            case "color": color = value
            case "backgroundColor": backgroundColor = value
            case "backgroundGradient": backgroundGradient = value
            case "backgroundImage": backgroundImage = Self.cleanURL(value)
            case "paginate": paginate = value
            case "backgroundSize": backgroundSize = value
            case "backgroundPosition": backgroundPosition = value
            case "backgroundRepeat": backgroundRepeat = value
            case "transition": transition = Self.validTransition(value)
            case "autoScaling": autoScaling = Self.truthy(value) ? "true" : "false"
            default: break
            }
        }
    }

    /// Slidev-style block frontmatter keys (camelCase semantic keys + aliases).
    mutating func mergeBlock(_ fm: [String: String]) {
        for (key, value) in fm where !value.isEmpty {
            switch key {
            case "layout": setLayout(value)
            case "class": appendClass(value)
            case "color": color = value
            case "backgroundColor": backgroundColor = value
            case "background":
                let lower = value.lowercased()
                if lower.hasPrefix("url(") || lower.hasPrefix("http://") || lower.hasPrefix("https://")
                    || lower.hasPrefix("data:") || lower.hasPrefix("./") || lower.hasPrefix("../")
                    || lower.hasPrefix("assets/") || lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg")
                    || lower.hasSuffix(".png") || lower.hasSuffix(".webp") || lower.hasSuffix(".gif") {
                    backgroundImage = Self.cleanURL(value)
                } else {
                    backgroundColor = value
                }
            case "backgroundGradient": backgroundGradient = value
            case "backgroundImage": backgroundImage = Self.cleanURL(value)
            case "paginate": paginate = value
            case "backgroundSize": backgroundSize = value
            case "backgroundPosition": backgroundPosition = value
            case "backgroundRepeat": backgroundRepeat = value
            case "backgroundOpacity": backgroundOpacity = value
            case "backgroundVideo": backgroundVideo = value
            case "backgroundIframe": backgroundIframe = value
            case "backgroundTransition": backgroundTransition = Self.validTransition(value)
            case "transition": transition = Self.validTransition(value)
            case "visibility": visibility = value.lowercased()
            case "hide": if Self.truthy(value) { visibility = "hidden" }
            case "autoScaling": autoScaling = Self.truthy(value) ? "true" : "false"
            case "autoAnimate": autoAnimate = Self.truthy(value)
            case "autoAnimateDuration": autoAnimateDuration = value
            case "autoAnimateEasing": autoAnimateEasing = value
            case "autoAnimateUnmatched": autoAnimateUnmatched = value
            case "autoAnimateId": autoAnimateId = value
            case "autoAnimateRestart": autoAnimateRestart = Self.truthy(value)
            default: break
            }
        }
    }

    /// Reveal `<!-- .slide: data-* -->` attributes (low-level compatibility).
    mutating func mergeReveal(_ meta: [String: String]) {
        for (key, value) in meta {
            switch key {
            case "class": appendClass(value)
            case "layout": setLayout(value)
            case "data-background": if value.hasPrefix("#") || value.lowercased().hasPrefix("rgb") { backgroundColor = value } else { backgroundImage = Self.cleanURL(value) }
            case "data-color": color = value
            case "data-background-color": backgroundColor = value
            case "data-background-gradient": backgroundGradient = value
            case "data-background-image": backgroundImage = Self.cleanURL(value)
            case "data-background-size": backgroundSize = value
            case "data-background-position": backgroundPosition = value
            case "data-background-repeat": backgroundRepeat = value
            case "data-background-opacity": backgroundOpacity = value
            case "data-background-video": backgroundVideo = Self.cleanURL(value)
            case "data-background-iframe": backgroundIframe = Self.cleanURL(value)
            case "data-background-transition": backgroundTransition = Self.validTransition(value)
            case "data-transition": transition = Self.validTransition(value)
            case "data-visibility": visibility = value.lowercased()
            case "data-auto-scaling": autoScaling = Self.truthy(value) ? "true" : "false"
            case "data-auto-animate": autoAnimate = Self.flagTruthy(value)
            case "data-auto-animate-duration": autoAnimateDuration = value
            case "data-auto-animate-easing": autoAnimateEasing = value
            case "data-auto-animate-unmatched": autoAnimateUnmatched = value
            case "data-auto-animate-id": autoAnimateId = value
            case "data-auto-animate-restart": autoAnimateRestart = Self.flagTruthy(value)
            default: break
            }
        }
        if meta["data-auto-animate-unmatched"] == "false" { autoAnimateUnmatched = "false" }
    }

    /// Produce the single canonical meta dictionary consumed by Reveal.
    func apply(to meta: inout [String: String]) {
        var classes: [String] = []
        if !layout.isEmpty { classes.append(layout) }
        for token in classNames.split(separator: " ").map(String.init) where !classes.contains(token) {
            classes.append(token)
        }
        if !classes.isEmpty { meta["class"] = classes.joined(separator: " ") }
        if !color.isEmpty {
            let existing = meta["style"] ?? ""
            let part = "color:\(color)"
            meta["style"] = existing.isEmpty ? part : existing + ";" + part
        }
        let hasMediaBackground = !backgroundImage.isEmpty || !backgroundGradient.isEmpty || !backgroundVideo.isEmpty || !backgroundIframe.isEmpty
        if hasMediaBackground {
            // `data-background` is only the legacy color/image alias; once media
            // or gradient attributes are emitted it would be redundant.
            meta.removeValue(forKey: "data-background")
            if !backgroundColor.isEmpty { meta["data-background-color"] = backgroundColor }
        } else if !backgroundColor.isEmpty {
            if meta["data-background"] != nil { meta["data-background"] = backgroundColor }
            else { meta["data-background-color"] = backgroundColor }
        }
        if !backgroundGradient.isEmpty { meta["data-background-gradient"] = backgroundGradient }
        if !backgroundImage.isEmpty { meta["data-background-image"] = backgroundImage }
        if !backgroundSize.isEmpty { meta["data-background-size"] = backgroundSize }
        if !backgroundPosition.isEmpty { meta["data-background-position"] = backgroundPosition }
        if !backgroundRepeat.isEmpty { meta["data-background-repeat"] = backgroundRepeat }
        if !backgroundOpacity.isEmpty { meta["data-background-opacity"] = backgroundOpacity }
        if !backgroundVideo.isEmpty { meta["data-background-video"] = backgroundVideo }
        if !backgroundIframe.isEmpty { meta["data-background-iframe"] = backgroundIframe }
        if !backgroundTransition.isEmpty { meta["data-background-transition"] = backgroundTransition }
        if !transition.isEmpty { meta["data-transition"] = transition }
        if !visibility.isEmpty { meta["data-visibility"] = visibility }
        if !autoScaling.isEmpty { meta["data-auto-scaling"] = autoScaling }
        if autoAnimate { meta["data-auto-animate"] = "" }
        else if let raw = meta["data-auto-animate"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                ["false", "0", "no", "off"].contains(raw) {
            meta.removeValue(forKey: "data-auto-animate")
        }
        if !autoAnimateDuration.isEmpty { meta["data-auto-animate-duration"] = autoAnimateDuration }
        if !autoAnimateEasing.isEmpty { meta["data-auto-animate-easing"] = autoAnimateEasing }
        if !autoAnimateUnmatched.isEmpty { meta["data-auto-animate-unmatched"] = autoAnimateUnmatched }
        if !autoAnimateId.isEmpty { meta["data-auto-animate-id"] = autoAnimateId }
        if autoAnimateRestart { meta["data-auto-animate-restart"] = "" }
        else if let raw = meta["data-auto-animate-restart"]?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
                ["false", "0", "no", "off"].contains(raw) {
            meta.removeValue(forKey: "data-auto-animate-restart")
        }
        if !paginate.isEmpty {
            let p = paginate.lowercased()
            if ["false", "skip", "0", "no", "off"].contains(p) {
                meta["data-paginate"] = "false"
            } else if ["true", "1", "yes", "on"].contains(p) {
                meta["data-paginate"] = "true"
            }
        }
    }
}
