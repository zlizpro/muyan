import Foundation

/// Export a deck as one self-contained HTML file (Reveal.js + theme +
/// KaTeX + Mermaid + plugins inlined). Opens in any modern browser with no
/// network or Muyan install required.
enum StandaloneHTMLExporter {
    enum ExportError: LocalizedError {
        case emptyDeck
        case missingAssets
        var errorDescription: String? {
            switch self {
            case .emptyDeck: return "empty deck"
            case .missingAssets: return "Reveal.js assets missing"
            }
        }
    }

    static func export(deck: MarkdownDeck, title: String, to url: URL, revealDir: URL? = nil) throws -> Int {
        guard !deck.slides.isEmpty else { throw ExportError.emptyDeck }
        guard let root = revealDir ?? SlideViewAssets.sourceRevealDir() else { throw ExportError.missingAssets }
        let fm = FileManager.default
        func text(_ rel: String) -> String {
            (try? String(contentsOf: root.appendingPathComponent(rel), encoding: .utf8)) ?? ""
        }
        let revealJS = text("reveal.js")
        guard !revealJS.isEmpty else { throw ExportError.missingAssets }

        let themeName = (deck.config["theme"]?.value as? String) ?? "black"
        let safeTheme = themeName.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        let themeFile = (safeTheme.isEmpty ? "black" : safeTheme) + ".css"
        var themeCSS = DeckTemplates.resolvedThemeCSS(id: themeName) ?? ""
        if themeCSS.isEmpty, let themeDir = SlideViewAssets.themeDir() {
            themeCSS = (try? String(contentsOf: themeDir.appendingPathComponent(themeFile), encoding: .utf8)) ?? ""
        }
        if themeCSS.isEmpty {
            themeCSS = (try? String(contentsOf: root.appendingPathComponent("theme").appendingPathComponent(themeFile), encoding: .utf8)) ?? ""
        }

        let katexDist = root.appendingPathComponent("katex/dist")
        var katexCSS = text("katex/dist/katex.min.css")
        katexCSS = inlineFonts(katexCSS, distDir: katexDist)

        let templateCSS = extractTemplateStyle()
        let cssParts = [text("reveal.css"), themeCSS, text("plugin/highlight/monokai.css"), katexCSS, templateCSS]
            .map { escapeStyle($0) }
            .joined(separator: "\n")

        let scriptFiles = [
            "reveal.js",
            "plugin/highlight/highlight.js",
            "plugin/notes/notes.js",
            "plugin/zoom/zoom.js",
            "plugin/search/search.js",
            "katex/dist/katex.min.js",
            "katex/dist/contrib/auto-render.min.js",
            "mermaid/mermaid.min.js",
        ]
        let scripts = scriptFiles.map { "<script>\n\(escapeScript(text($0)))\n</script>" }.joined(separator: "\n")

        let slidesData = String(decoding: try JSONEncoder().encode(deck.slides), as: UTF8.self)
        let configData = String(decoding: try JSONEncoder().encode(deck.config), as: UTF8.self)
        let escapedSlides = slidesData.replacingOccurrences(of: "</", with: "<\\/")
        let escapedConfig = configData.replacingOccurrences(of: "</", with: "<\\/")

        let html = """
        <!DOCTYPE html>
        <html lang="zh-CN">
        <head>
        <meta charset="utf-8"/>
        <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
        <title>\(escapeHTML(title))</title>
        <style>
        \(cssParts)
        </style>
        </head>
        <body>
        <div class="reveal"><div class="slides" id="slides"></div></div>
        \(scripts)
        <script>
        (function(){
          const slides = \(escapedSlides);
          const config = \(escapedConfig);
          const deck = document.getElementById('slides');
          let topSec = null, stackSec = null, currentH = -1;
          for (const s of slides) {
            const sec = document.createElement('section');
            sec.innerHTML = s.html || '';
            const m = s.meta || {};
            for (const k in m) sec.setAttribute(k, m[k]);
            if (s.notes && s.notes.length) {
              const aside = document.createElement('aside');
              aside.className = 'notes';
              aside.innerHTML = s.notes.join('<br/>');
              sec.appendChild(aside);
            }
            if (s.vertical && topSec) {
              if (!stackSec) {
                const wrapper = document.createElement('section');
                deck.replaceChild(wrapper, topSec);
                wrapper.appendChild(topSec);
                stackSec = wrapper;
                topSec = wrapper;
              }
              stackSec.appendChild(sec);
            } else {
              deck.appendChild(sec);
              topSec = sec;
              stackSec = null;
              currentH += 1;
            }
          }
          const cfg = Object.assign({
            width: 1280, height: 720, margin: 0.06, center: true,
            hash: true, history: false, controls: true, progress: true,
            transition: 'slide', transitionSpeed: 'default',
            backgroundTransition: 'fade', slideNumber: false
          }, config || {});
          cfg.keyboard = Object.assign({}, cfg.keyboard || {}, { 83: null });
          const plugins = [];
          if (window.RevealHighlight) plugins.push(RevealHighlight);
          if (window.RevealNotes) plugins.push(RevealNotes);
          if (window.RevealZoom) plugins.push(RevealZoom);
          if (window.RevealSearch) plugins.push(RevealSearch);
          cfg.plugins = plugins;
          if (window.mermaid && deck.querySelector('.mermaid')) {
            try { mermaid.initialize({ startOnLoad: false, securityLevel: 'loose', theme: 'default' }); } catch (e) {}
          }
          Reveal.initialize(cfg).then(function(){
            if (window.renderMathInElement) {
              try {
                renderMathInElement(deck, {
                  delimiters: [
                    { left: '$$', right: '$$', display: true },
                    { left: '$', right: '$', display: false },
                    { left: '\\(', right: '\\)', display: false },
                    { left: '\\[', right: '\\]', display: true }
                  ],
                  throwOnError: false
                });
              } catch (e) {}
            }
            if (window.mermaid) {
              try { mermaid.run({ nodes: deck.querySelectorAll('.mermaid') }); } catch (e) {}
            }
          });
        })();
        </script>
        </body>
        </html>
        """
        try html.write(to: url, atomically: true, encoding: .utf8)
        return deck.slides.count
    }

    private static func extractTemplateStyle() -> String {
        let tpl = RevealJSBridge.templateHTML()
        let pattern = try! NSRegularExpression(pattern: #"<style>([\s\S]*?)</style>"#)
        let ns = tpl as NSString
        guard let m = pattern.firstMatch(in: tpl, range: NSRange(location: 0, length: ns.length)),
              m.numberOfRanges > 1 else { return "" }
        return ns.substring(with: m.range(at: 1))
    }

    private static func escapeScript(_ js: String) -> String {
        js.replacingOccurrences(of: "</script", with: "<\\/script", options: .caseInsensitive)
    }

    private static func escapeStyle(_ css: String) -> String {
        css.replacingOccurrences(of: "</style", with: "<\\/style", options: .caseInsensitive)
    }

    private static func escapeHTML(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func inlineFonts(_ css: String, distDir: URL) -> String {
        guard let regex = try? NSRegularExpression(pattern: #"url\(([^)]+)\)"#) else { return css }
        let ns = css as NSString
        let matches = regex.matches(in: css, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else { return css }
        var out = css
        for m in matches.reversed() {
            let fullRange = m.range(at: 0)
            guard m.numberOfRanges > 1 else { continue }
            var rel = ns.substring(with: m.range(at: 1))
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            guard rel.hasPrefix("fonts/") else { continue }
            if rel.hasPrefix("/") { rel.removeFirst() }
            let fileURL = distDir.appendingPathComponent(rel)
            guard let data = try? Data(contentsOf: fileURL) else { continue }
            let ext = fileURL.pathExtension.lowercased()
            let mime: String
            switch ext {
            case "woff2": mime = "font/woff2"
            case "woff": mime = "font/woff"
            case "ttf": mime = "font/ttf"
            default: mime = "application/octet-stream"
            }
            let b64 = data.base64EncodedString()
            let replacement = "url(data:\(mime);base64,\(b64))"
            if let r = Range(fullRange, in: out) {
                out.replaceSubrange(r, with: replacement)
            }
        }
        return out
    }
}
