import AppKit
import Foundation
import WebKit

/// WKWebView hosting the Reveal.js deck. Loads the template once, then
/// pushes re-renders through `Muyan.load` (current index preserved).
final class PreviewWebView: WKWebView, WKNavigationDelegate, WKScriptMessageHandler {
    private var pageReady = false
    var isPageReady: Bool { pageReady }
    private var editPreview = false
    private var clickAdvance = false
    private var blackout = false
    private var whiteout = false
    private var whiteCanvas = false
    private var laser = false
    private var laserStyle = "laser"
    private var laserCustomJSON = "{}"
    private var pdfZoomScale: CGFloat = 1
    private var pdfZoomPanX: CGFloat = 0
    private var pdfZoomPanY: CGFloat = 0
    private var ink = false
    private var remoteNav = false
    private var navLocked = false
    private var pendingInkMapJSON: String?
    private var pendingDeck: (deck: MarkdownDeck, jumpTo: Int?, demo: Bool, clean: Bool)?
    private var configured = false
    private var allowedTemplatePath: String?
    private var allowedReadRootPath: String?
    /// Debug label so probe output can be attributed to a window.
    var probeTag = "preview"
    /// Fired on Reveal `slidechanged` (h, v) — three-window sync source.
    var onSlideChanged: ((Int, Int) -> Void)?
    /// Fired when a preview element with `data-sourcepos` is clicked
    /// (1-based line/column in the markdown source).
    var onSourceClick: ((_ line: Int, _ col: Int, _ slide: Int) -> Void)?
    /// Fired on any click while click-advance is enabled (presenting).
    var onClickAdvance: (() -> Void)?
    /// Fired when fragments inside a slide change (click / arrow reveal).
    var onFragmentChanged: ((_ slide: Int, _ fragment: Int) -> Void)?
    var onLaserMoved: ((_ x: Double, _ y: Double, _ on: Bool) -> Void)?
    var onInkSegment: ((_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ color: String, _ width: Double, _ brush: String) -> Void)?
    var onInkClear: (() -> Void)?
    var onInkRedraw: ((_ slide: Int, _ strokesJSON: String, _ white: Bool) -> Void)?
    var onNav: ((_ action: String) -> Void)?
    var onInkChanged: (() -> Void)?
    var onPDFLink: ((_ kind: String, _ target: String) -> Void)?
    var onPDFZoom: ((_ scale: CGFloat, _ panX: CGFloat, _ panY: CGFloat) -> Void)?

    convenience init() {
        let config = WKWebViewConfiguration()
        let controller = WKUserContentController()
        config.userContentController = controller
        // Lazy PDF page bitmaps: data-src URLs resolved by our scheme handler.
        config.setURLSchemeHandler(PDFSchemeHandler(), forURLScheme: "muyan-pdf")
        self.init(frame: .zero, configuration: config)
        // Weak proxy: the content controller retains its handlers; a direct
        // `add(self)` would form a retain cycle through the configuration.
        controller.add(WeakScriptMessageHandler(self), name: "slidechanged")
        controller.add(WeakScriptMessageHandler(self), name: "sourceclick")
        controller.add(WeakScriptMessageHandler(self), name: "probe")
        controller.add(WeakScriptMessageHandler(self), name: "clickAdvance")
        controller.add(WeakScriptMessageHandler(self), name: "fragmentchanged")
        controller.add(WeakScriptMessageHandler(self), name: "laser")
        controller.add(WeakScriptMessageHandler(self), name: "ink")
        controller.add(WeakScriptMessageHandler(self), name: "inkClear")
        controller.add(WeakScriptMessageHandler(self), name: "inkRedraw")
        controller.add(WeakScriptMessageHandler(self), name: "nav")
        controller.add(WeakScriptMessageHandler(self), name: "inkChanged")
        controller.add(WeakScriptMessageHandler(self), name: "pdfLink")
        controller.add(WeakScriptMessageHandler(self), name: "pdfZoom")
    }

    override init(frame frameRect: NSRect, configuration wkWebViewConfiguration: WKWebViewConfiguration) {
        super.init(frame: frameRect, configuration: wkWebViewConfiguration)
        navigationDelegate = self
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    /// Load the staged Reveal template into this view. Idempotent.
    ///
    /// The template is a real file next to the reveal assets, loaded with
    /// `loadFileURL(_:allowingReadAccessTo:)` — WKWebView refuses file://
    /// subresources (scripts/styles) when the page comes from
    /// `loadHTMLString`, which silently leaves window.Reveal undefined.
    func configure() {
        guard !configured else { return }
        configured = true

        guard let staged = SlideViewAssets.prepareWorkingTemplate(templateHTML: RevealJSBridge.templateHTML()) else {
            loadHTMLString(
                L10n.t("<body style='background:#111'><h1 style='color:#888;font-family:monospace;padding:20px'>SlideView 资产缺失：找不到 SlideView/reveal/reveal.js</h1></body>", "<body style='background:#111'><h1 style='color:#888;font-family:monospace;padding:20px'>SlideView assets missing: SlideView/reveal/reveal.js not found</h1></body>"),
                baseURL: nil)
            return
        }
        allowedTemplatePath = staged.template.resolvingSymlinksInPath().path
        allowedReadRootPath = staged.dir.resolvingSymlinksInPath().path
        loadFileURL(staged.template, allowingReadAccessTo: staged.dir)
    }

    /// Pure navigation allowlist (testable): the staged deck template, its
    /// asset folder, about:blank, internal `muyan-pdf://` images, and HTTP(S)
    /// subframes for background iframes. Main-frame links never replace the deck.
    static func isAllowedNavigation(url: URL, isMainFrame: Bool, isLinkActivated: Bool,
                                    allowedTemplatePath: String?, allowedReadRootPath: String?) -> Bool {
        let scheme = url.scheme?.lowercased() ?? ""
        if isLinkActivated { return false }
        if scheme == "muyan-pdf" || url.absoluteString == "about:blank" { return true }
        if url.isFileURL {
            let path = url.resolvingSymlinksInPath().path
            if let t = allowedTemplatePath, path == t { return true }
            if let root = allowedReadRootPath, path.hasPrefix(root + "/") { return true }
            return false
        }
        if !isMainFrame && (scheme == "http" || scheme == "https") { return true }
        return false
    }

    /// Navigation allowlist: only the staged deck template / its assets,
    /// about:blank, internal `muyan-pdf://` page images and HTTP(S) iframes
    /// (for background iframes) may load. Main-frame external links open in
    /// the default browser instead of replacing the deck UI.
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.cancel); return
        }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
        let isLink = navigationAction.navigationType == .linkActivated
        if isLink {
            let scheme = url.scheme?.lowercased() ?? ""
            if ["http", "https", "mailto"].contains(scheme) {
                NSWorkspace.shared.open(url)
            }
            decisionHandler(.cancel)
            return
        }
        let ok = Self.isAllowedNavigation(url: url, isMainFrame: isMainFrame, isLinkActivated: isLink,
                                          allowedTemplatePath: allowedTemplatePath,
                                          allowedReadRootPath: allowedReadRootPath)
        decisionHandler(ok ? .allow : .cancel)
    }

    /// Editing preview shows all fragments (so text isn't invisible while
    /// writing); presenting mode switches this off for real step-by-step reveal.
    func setEditingPreview(_ on: Bool) {
        editPreview = on
        applyEditPreview()
    }

    /// Presenting mode: clicking the slide advances fragments / slides.
    func setClickAdvance(_ on: Bool) {
        clickAdvance = on
        applyClickAdvance()
    }

    private func applyClickAdvance() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setClickAdvance(\(clickAdvance ? "true" : "false"))", completionHandler: nil)
    }

    /// Black screen overlay (speaker presses B): covers preview + audience.
    func setBlackout(_ on: Bool) {
        blackout = on
        applyBlackout()
    }

    private func applyBlackout() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setBlackout(\(blackout ? "true" : "false"))", completionHandler: nil)
    }

    /// White screen overlay (speaker presses W).
    func setWhiteout(_ on: Bool) {
        whiteout = on
        applyWhiteout()
    }

    /// Per-slide white canvas (⌃⇧K): blank white page with its own ink layer.
    func setWhiteCanvas(_ on: Bool, broadcast: Bool = false) {
        whiteCanvas = on
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setWhiteCanvas(\(on ? "true" : "false"), \(broadcast ? "true" : "false"))", completionHandler: nil)
    }

    private func applyWhiteCanvas() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setWhiteCanvas(\(whiteCanvas ? "true" : "false"), false)", completionHandler: nil)
    }

    private func applyWhiteout() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setWhiteout(\(whiteout ? "true" : "false"))", completionHandler: nil)
    }

    func setLaser(_ on: Bool) {
        laser = on
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setLaser(\(on ? "true" : "false"))", completionHandler: nil)
    }

    func setLaserStyle(_ style: String, customJSON: String = "{}") {
        laserStyle = style
        laserCustomJSON = customJSON
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setLaserStyle('\(style)', \(customJSON.isEmpty ? "{}" : customJSON))", completionHandler: nil)
    }

    private func applyLaserStyle() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setLaserStyle('\(laserStyle)', \(laserCustomJSON.isEmpty ? "{}" : laserCustomJSON))", completionHandler: nil)
    }

    func setInk(_ on: Bool) {
        ink = on
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setInk(\(on ? "true" : "false"))", completionHandler: nil)
    }

    /// Freeze Reveal's local keyboard navigation (audience blackout).
    func setNavLock(_ on: Bool) {
        navLocked = on
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setNavLock(\(on ? "true" : "false"))", completionHandler: nil)
    }

    /// When true, the webview forwards navigation keys to native instead of
    /// letting Reveal navigate its own local copy (audience window mode).
    func setRemoteNav(_ on: Bool) {
        remoteNav = on
        applyRemoteNav()
        if navLocked { evaluateJavaScript("window.Muyan && Muyan.setNavLock(true)", completionHandler: nil) }
        applyInkMap()
    }

    private func applyRemoteNav() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setRemoteNav(\(remoteNav ? "true" : "false"))", completionHandler: nil)
    }

    func clearInk(broadcast: Bool) {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.clearInk(\(broadcast ? "true" : "false"))", completionHandler: nil)
    }

    func laserAt(_ x: Double, _ y: Double, _ on: Bool) {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.laserAt(\(x), \(y), \(on ? "true" : "false"))", completionHandler: nil)
    }

    func drawInk(x0: Double, y0: Double, x1: Double, y1: Double, color: String = "#ff3b30", width: Double = 4, brush: String = "pen") {
        guard pageReady else { return }
        let safeColor = color.replacingOccurrences(of: "'", with: "")
        let safeBrush = brush.replacingOccurrences(of: "'", with: "")
        evaluateJavaScript("window.Muyan && Muyan.drawInk(\(x0), \(y0), \(x1), \(y1), '\(safeColor)', \(width), '\(safeBrush)')", completionHandler: nil)
    }

    func setInkStyle(color: String, width: Double, brush: String) {
        guard pageReady else { return }
        let safeColor = color.replacingOccurrences(of: "'", with: "")
        let safeBrush = brush.replacingOccurrences(of: "'", with: "")
        evaluateJavaScript("window.Muyan && Muyan.setInkStyle('\(safeColor)', \(width), '\(safeBrush)')", completionHandler: nil)
    }

    func setInkMap(_ json: String) {
        pendingInkMapJSON = json
        applyInkMap()
    }

    private func applyInkMap() {
        guard pageReady, let json = pendingInkMapJSON, !json.isEmpty else { return }
        evaluateJavaScript("window.Muyan && Muyan.loadInkMap(\(json))", completionHandler: nil)
    }

    func inkMapJSON(_ completion: @escaping (String) -> Void) {
        evaluateJavaScript("JSON.stringify(window.Muyan ? Muyan.inkBySlide : {})") { result, _ in
            completion((result as? String) ?? "{}")
        }
    }

    func resetInkSilently() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.resetInkSilently()", completionHandler: nil)
    }

    func clearPageInk(broadcast: Bool = true) {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.clearPageInk(\(broadcast ? "true" : "false"))", completionHandler: nil)
    }

    func setInkStrokes(_ json: String, slide: Int, white: Bool = false) {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setInkStrokesForSlide(\(slide), \(json), \(white ? "true" : "false"))", completionHandler: nil)
    }

    func setPDFZoom(_ scale: CGFloat, panX: CGFloat, panY: CGFloat) {
        pdfZoomScale = scale
        pdfZoomPanX = panX
        pdfZoomPanY = panY
        guard pageReady else { return }
        applyPDFZoom()
    }

    private func applyPDFZoom() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setPDFZoom(\(pdfZoomScale), \(pdfZoomPanX), \(pdfZoomPanY))", completionHandler: nil)
    }

    func setBreakOverlay(seconds: Int?) {
        guard pageReady else { return }
        if let seconds {
            evaluateJavaScript("window.Muyan && Muyan.showBreak(\(seconds))", completionHandler: nil)
        } else {
            evaluateJavaScript("window.Muyan && Muyan.hideBreak()", completionHandler: nil)
        }
    }

    func setSearchHighlights(_ rects: [CGRect]) {
        guard pageReady else { return }
        let arr: [[String: Any]] = rects.map {
            ["x": Double($0.minX), "y": Double($0.minY), "w": Double($0.width), "h": Double($0.height), "current": true]
        }
        if let data = try? JSONSerialization.data(withJSONObject: arr),
           let json = String(data: data, encoding: .utf8) {
            evaluateJavaScript("window.Muyan && Muyan.setSearchHighlights(\(json))", completionHandler: nil)
        }
    }

    func clearSearchHighlights() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.clearSearchHighlights()", completionHandler: nil)
    }

    func undoInk(broadcast: Bool = true) {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.undoInk(\(broadcast ? "true" : "false"))", completionHandler: nil)
    }

    func redoInk(broadcast: Bool = true) {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.redoInk(\(broadcast ? "true" : "false"))", completionHandler: nil)
    }

    private func applyEditPreview() {
        guard pageReady else { return }
        evaluateJavaScript("window.Muyan && Muyan.setEditingPreview(\(editPreview ? "true" : "false"))", completionHandler: nil)
    }

    /// Push a freshly parsed deck; keeps the current slide index.
    func push(deck: MarkdownDeck, jumpTo: Int? = nil, demo: Bool = false, clean: Bool = false) {
        if pageReady {
            evaluateJavaScript(RevealJSBridge.loadCall(deck: deck, jumpTo: jumpTo, demo: demo, clean: clean)) { [weak self] _, err in
                if let err { NSLog("Muyan: push JS error: \(err)") }
                _ = self
            }
        } else {
            pendingDeck = (deck, jumpTo, demo, clean)
        }
    }

    /// Move the deck to a slide without re-rendering (cursor-follow sync).
    func goToSlide(_ index: Int, fragment: Int = 0) {
        evaluateJavaScript(RevealJSBridge.gotoCall(index, fragment: fragment), completionHandler: nil)
    }

    /// Current `[indexh, total]` as a JSON string (poll-based sync for M1;
    /// the message-handler bridge lands with M2's three-window sync).
    func currentSlideIndex() -> Task<String, Never> {
        Task { [weak self] in
            guard let self else { return "" }
            let result = try? await self.evaluateJavaScript(RevealJSBridge.currentSlideIndexJS())
            return (result as? String) ?? "{}"
        }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any] else { return }
        switch message.name {
        case "slidechanged":
            let h = (body["h"] as? NSNumber)?.intValue ?? 0
            let v = (body["v"] as? NSNumber)?.intValue ?? 0
            onSlideChanged?(h, v)
        case "probe":
            if ProcessInfo.processInfo.environment["SD_DEBUG_PROBE"] == "1" {
                print("PROBE[\(probeTag)]: \(body)")
            }
        case "clickAdvance":
            onClickAdvance?()
        case "fragmentchanged":
            let h = (body["h"] as? NSNumber)?.intValue ?? 0
            let f = (body["f"] as? NSNumber)?.intValue ?? 0
            onFragmentChanged?(h, f)
        case "laser":
            let x = (body["x"] as? NSNumber)?.doubleValue ?? 0
            let y = (body["y"] as? NSNumber)?.doubleValue ?? 0
            let on = (body["on"] as? NSNumber)?.boolValue ?? false
            onLaserMoved?(x, y, on)
        case "ink":
            let x0 = (body["x0"] as? NSNumber)?.doubleValue ?? 0
            let y0 = (body["y0"] as? NSNumber)?.doubleValue ?? 0
            let x1 = (body["x1"] as? NSNumber)?.doubleValue ?? 0
            let y1 = (body["y1"] as? NSNumber)?.doubleValue ?? 0
            let color = (body["color"] as? String) ?? "#ff3b30"
            let width = (body["width"] as? NSNumber)?.doubleValue ?? 4
            let brush = (body["brush"] as? String) ?? "pen"
            onInkSegment?(x0, y0, x1, y1, color, width, brush)
        case "nav":
            if let action = body["action"] as? String {
                onNav?(action)
            }
        case "inkChanged":
            onInkChanged?()
        case "inkClear":
            onInkClear?()
        case "inkRedraw":
            if let strokes = body["strokes"],
               let data = try? JSONSerialization.data(withJSONObject: strokes),
               let json = String(data: data, encoding: .utf8) {
                let slide = (body["slide"] as? NSNumber)?.intValue ?? 0
                let white = (body["white"] as? Bool) ?? false
                onInkRedraw?(slide, json, white)
            }
        case "pdfLink":
            let kind = body["kind"] as? String ?? ""
            let target = body["target"] as? String ?? ""
            if !kind.isEmpty { onPDFLink?(kind, target) }
        case "pdfZoom":
            let s = (body["scale"] as? NSNumber)?.doubleValue ?? 1
            let px = (body["panX"] as? NSNumber)?.doubleValue ?? 0
            let py = (body["panY"] as? NSNumber)?.doubleValue ?? 0
            onPDFZoom?(CGFloat(s), CGFloat(px), CGFloat(py))
        case "sourceclick":
            let line = (body["line"] as? NSNumber)?.intValue ?? 0
            let col = (body["col"] as? NSNumber)?.intValue ?? 1
            let h = (body["h"] as? NSNumber)?.intValue ?? 0
            onSourceClick?(line, col, h)
        default:
            break
        }
    }

    /// Typography preflight: detect tiny text (<14px) and low text/background
    /// contrast (<3:1) per slide in the rendered deck.
    func typographyIssues(_ completion: @escaping ([PreflightIssue]) -> Void) {
        guard pageReady else { completion([]); return }
        let js = #"""
        (function(){
          if (!window.Reveal || !Reveal.getSlides) return '[]';
          function parseRGB(s){
            var m = s && s.match(/rgba?\(\s*(\d+)[,\s]+(\d+)[,\s]+(\d+)(?:[,\s\/]+([\d.]+))?\s*\)/);
            if (!m) return null;
            return [ +m[1], +m[2], +m[3], m[4] === undefined ? 1 : +m[4] ];
          }
          function lum(c){
            var a = c.slice(0,3).map(function(v){ v = v / 255; return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); });
            return 0.2126 * a[0] + 0.7152 * a[1] + 0.0722 * a[2];
          }
          function contrast(f, b){
            var l1 = lum(f), l2 = lum(b), hi = Math.max(l1,l2), lo = Math.min(l1,l2);
            return (hi + 0.05) / (lo + 0.05);
          }
          function bgOf(el){
            var cur = el;
            while (cur && cur.nodeType === 1) {
              var cs = getComputedStyle(cur);
              var c = parseRGB(cs.backgroundColor);
              if (c && c[3] > 0.5) return c;
              if (cs.backgroundImage && cs.backgroundImage !== 'none') return null;
              cur = cur.parentElement;
            }
            var vp = document.querySelector('.reveal-viewport') || document.body;
            var vc = parseRGB(getComputedStyle(vp).backgroundColor);
            if (vc && vc[3] > 0.3) return vc;
            var hc = parseRGB(getComputedStyle(document.documentElement).backgroundColor);
            if (hc && hc[3] > 0.3) return hc;
            return [0, 0, 0, 1];
          }
          var out = [];
          var slides = Reveal.getSlides();
          for (var si = 0; si < slides.length; si++) {
            var sec = slides[si];
            var tiny = false, low = false;
            var els = sec.querySelectorAll('h1,h2,h3,h4,h5,h6,p,li,span,a,td,th,blockquote');
            for (var i = 0; i < els.length; i++) {
              var el = els[i];
              if (el.closest('aside.notes') || el.classList.contains('marp-header') || el.classList.contains('marp-footer') || el.closest('.marp-bg-pane')) continue;
              var txt = (el.textContent || '').trim();
              if (!txt) continue;
              var cs = getComputedStyle(el);
              var fs = parseFloat(cs.fontSize) || 0;
              if (!tiny && fs > 0 && fs < 14) {
                out.push({ slide: si, message: '第 ' + (si + 1) + ' 页有字号过小的文字（' + Math.round(fs) + 'px）：' + txt.slice(0, 24) });
                tiny = true;
              }
              var fg = parseRGB(cs.color);
              var bg = bgOf(el);
              if (!low && fg && bg) {
                var cr = contrast(fg, bg);
                if (cr < 3.0) {
                  out.push({ slide: si, message: '第 ' + (si + 1) + ' 页文字与背景对比度过低（' + cr.toFixed(1) + ':1）：' + txt.slice(0, 24) });
                  low = true;
                }
              }
            }
          }
          return JSON.stringify(out);
        })()
        """#
        evaluateJavaScript(js) { result, _ in
            guard let str = result as? String,
                  let data = str.data(using: .utf8),
                  let arr = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]] else {
                completion([]); return
            }
            let issues: [PreflightIssue] = arr.compactMap { item in
                guard let msg = item["message"] as? String else { return nil }
                let slide = (item["slide"] as? NSNumber)?.intValue
                return PreflightIssue(severity: .warning, slide: slide, message: msg)
            }
            completion(issues)
        }
    }

    /// Indices of slides whose visible top-level content extends outside the
    /// slide safe area (marp-vscode-style overflow diagnostic).
    func overflowSlides(_ completion: @escaping ([Int]) -> Void) {
        guard pageReady else { completion([]); return }
        let js = """
        (function(){
          if (!window.Reveal) return '[]';
          var slides = Reveal.getSlides ? Reveal.getSlides() : Array.prototype.slice.call(document.querySelectorAll('.reveal .slides section'));
          var cfg = Reveal.getConfig ? Reveal.getConfig() : { width: 1280, height: 720 };
          var out = [];
          for (var i = 0; i < slides.length; i++) {
            var sec = slides[i];
            var r = sec.getBoundingClientRect();
            if (r.width < 2 || r.height < 2) continue;
            // Reveal scales the configured 16:9 canvas; a section taller than
            // width * (height/width) means content grew past the safe area.
            var expectedH = r.width * ((cfg.height || 720) / (cfg.width || 1280));
            var over = r.height > expectedH + 2;
            var kids = sec.querySelectorAll(':scope > *');
            for (var j = 0; !over && j < kids.length; j++) {
              var el = kids[j];
              if (el.tagName === 'ASIDE' || el.tagName === 'STYLE' ||
                  el.classList.contains('marp-header') || el.classList.contains('marp-footer')) continue;
              var er = el.getBoundingClientRect();
              if (er.width === 0 && er.height === 0) continue;
              if (er.bottom > r.bottom + 1 || er.top < r.top - 1 ||
                  er.right > r.right + 1 || er.left < r.left - 1) { over = true; break; }
            }
            if (over) out.push(i);
          }
          return JSON.stringify(out);
        })()
        """
        evaluateJavaScript(js) { result, _ in
            guard let str = result as? String,
                  let data = str.data(using: .utf8),
                  let arr = (try? JSONSerialization.jsonObject(with: data)) as? [Int] else {
                completion([]); return
            }
            completion(arr)
        }
    }

    func webView(_ webview: WKWebView, didFinish navigation: WKNavigation!) {
        pageReady = true
        applyEditPreview()
        applyClickAdvance()
        applyBlackout()
        applyWhiteout()
        applyWhiteCanvas()
        applyLaserStyle()
        applyPDFZoom()
        applyRemoteNav()
        if laser { evaluateJavaScript("window.Muyan && Muyan.setLaser(true)", completionHandler: nil) }
        if ink { evaluateJavaScript("window.Muyan && Muyan.setInk(true)", completionHandler: nil) }
        if let pending = pendingDeck {
            pendingDeck = nil
            push(deck: pending.deck, jumpTo: pending.jumpTo, demo: pending.demo, clean: pending.clean)
        }
    }
}


/// Breaks the WKUserContentController → handler retain cycle.
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }
    func userContentController(_ controller: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}
