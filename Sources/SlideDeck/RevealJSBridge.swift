import Foundation

/// WKWebView ↔ Swift bridge: template HTML, JS payloads, Reveal defaults.
enum RevealJSBridge {
    /// Reveal defaults for the preview/audience/presenter instances.
    /// User YAML frontmatter overrides these key-by-key.
    static let defaultConfigJSON = """
    {
      "width": 1280, "height": 720, "margin": 0.06,
      "center": true, "progress": true,
      "hash": false, "history": false, "controls": false,
      "transition": "slide", "transitionSpeed": "default",
      "backgroundTransition": "none", "autoSlide": 0,
      "keyboard": true, "overview": true, "displayNotes": false,
      "katex": { "local": "katex" }
    }
    """

    /// Inject into the webview after load completes. Slides/config arrive
    /// through `load` calls; the page itself is this template.
    static func templateHTML() -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
        <meta charset="utf-8"/>
        <meta name="viewport" content="width=device-width, initial-scale=1.0"/>
        <link rel="stylesheet" href="reveal.css"/>
        <link rel="stylesheet" href="plugin/highlight/monokai.css"/>
        <link rel="stylesheet" href="katex/dist/katex.min.css"/>
        <style>
          html { background:#000; }
          .reveal-4x .slides { font-size: 28px; }
          .reveal .slide-number { left:20px; right:auto; bottom:20px; font-size:14px; }
          .reveal-4x { }
        </style>
        </head>
        <body>
        <div class="reveal" id="deck">
          <div class="slides" id="slides"></div>
        </div>
        <script src="reveal.js"></script>
        <script src="plugin/highlight/highlight.js"></script>
        <script src="plugin/notes/notes.js"></script>
        <script src="plugin/zoom/zoom.js"></script>
        <script src="plugin/math/math.js"></script>
        <script>
        window.SlideDeck = {
          reveal: null,
          current: [0, 0],
          total: 0,

          // Offline defaults: KaTeX from the vendored copy (the math
          // plugin otherwise pulls MathJax from jsDelivr — violates the
          // zero-network gate).
          defaults() {
            return { katex: { local: 'katex' } };
          },

          load(slides, config) {
            const deck = document.getElementById('slides');
            deck.innerHTML = '';
            const theme = document.getElementById('sd-theme');
            if (theme) theme.remove();
            const t = (config && config.theme) ? String(config.theme) : 'black';
            const link = document.createElement('link');
            link.id = 'sd-theme';
            link.rel = 'stylesheet';
            link.href = 'theme/' + t + '.css';
            document.head.appendChild(link);

            for (const s of slides) {
              const sec = document.createElement('section');
              sec.innerHTML = s.html || '';
              const m = s.meta || {};
              for (const k in m) {
                sec.setAttribute(k, m[k]);
              }
              if (s.notes && s.notes.length) {
                const aside = document.createElement('aside');
                aside.className = 'notes';
                aside.innerHTML = s.notes.join('<br/>');
                sec.appendChild(aside);
              }
              deck.appendChild(sec);
            }
            this.total = slides.length;

            const cfg = Object.assign({
              embedded: false,
              plugins: [ RevealHighlight, RevealNotes, RevealZoom, RevealMath.KaTeX ]
            }, { controls: false, hash: false, progress: true }, SlideDeck.defaults(), config || {});
            // Gate 1: the notes plugin's S key pops a BROWSER window; the
            // presenter UI is native, so S is stripped here.
            if (cfg.keyboard !== false) {
              cfg.keyboard = Object.assign({}, cfg.keyboard, { 83: null });
            }

            if (this.reveal) {
              try { Reveal.destroy(); } catch (e) {}
              this.reveal = null;
            }
            Reveal.initialize(cfg).then(() => {
              this.reveal = Reveal;
              if (this.current[0] < slides.length) {
                Reveal.slide(this.current[0], this.current[1]);
              }
              Reveal.on('slidechanged', (event) => {
                this.current = [event.indexh, event.indexv || 0];
                if (window.webkit && window.webkit.messageHandlers &&
                    window.webkit.messageHandlers.slidechanged) {
                  window.webkit.messageHandlers.slidechanged.postMessage({
                    h: event.indexh, v: event.indexv || 0, total: slides.length
                  });
                }
              });
            });
          }
        };
        </script>
        </body>
        </html>
        """
    }

    /// `window.SlideDeck.load(slides, config)` — JSON payloads are escaped
    /// for embedding in a single-quoted JS string literal.
    static func loadCall(deck: MarkdownDeck) -> String {
        guard let slidesJSON = try? JSONEncoder().encode(deck.slides),
              let configJSON = try? JSONEncoder().encode(deck.config) else {
            return ""
        }
        let s = String(decoding: slidesJSON, as: UTF8.self)
        let c = String(decoding: configJSON, as: UTF8.self)
        return """
        (function(){
          const s = '\(escapeJS(s))';
          const c = '\(escapeJS(c))';
          window.SlideDeck.load(JSON.parse(s), JSON.parse(c));
        })();
        """
    }

    /// Restore the current slide index after a hot reload.
    static func restoreSlide(index: Int) -> String {
        "window.SlideDeck.current = [\(index), 0];"
    }

    static func currentSlideIndexJS() -> String {
        "JSON.stringify({h: window.SlideDeck.current[0], total: window.SlideDeck.total})"
    }

    private static func escapeJS(_ json: String) -> String {
        // The JSON is embedded inside a single-quoted JS string literal:
        // escape backslashes and single quotes.
        json.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
    }
}
