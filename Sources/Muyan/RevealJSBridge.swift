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
          /* Editing preview shows every fragment; presenting keeps Reveal's step-by-step reveal. */
          html.muyan-edit-preview .reveal .fragment { opacity: 1 !important; visibility: visible !important; transform: none !important; }
          /* Presenter blackout (B key / HUD button) covers the whole webview. */
          html.muyan-blackout body::after { content: ""; position: fixed; inset: 0; background: #000; z-index: 99999; }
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
        <script src="mermaid/mermaid.min.js"></script>
        <script>
        document.addEventListener('click', function (ev) {
          // While presenting: a click anywhere advances fragments / slides.
          if (window.Muyan && window.Muyan.clickAdvance) {
            if (ev.target && ev.target.closest && ev.target.closest('a')) return;
            if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.clickAdvance) {
              window.webkit.messageHandlers.clickAdvance.postMessage({});
            }
            return;
          }
          // Click-to-source: post the markdown line under the clicked element.
          if (!(window.webkit && window.webkit.messageHandlers &&
                window.webkit.messageHandlers.sourceclick)) return;
          var el = ev.target && ev.target.closest ? ev.target.closest('[data-sourcepos]') : null;
          if (!el) return;
          var raw = el.getAttribute('data-sourcepos') || '';
          var start = raw.split('-')[0].split(':');
          var line = parseInt(start[0], 10);
          var col = parseInt(start[1], 10);
          if (!isNaN(line)) {
            var h = (window.Muyan && window.Muyan.current) ? window.Muyan.current[0] : 0;
            window.webkit.messageHandlers.sourceclick.postMessage({ line: line, col: col || 1, h: h });
          }
        });

        window.Muyan = {
          reveal: null,
          setEditingPreview: function(on) {
            document.documentElement.classList.toggle('muyan-edit-preview', !!on);
          },
          clickAdvance: false,
          setClickAdvance: function(on) {
            window.Muyan.clickAdvance = !!on;
          },
          blackout: false,
          setBlackout: function(on) {
            window.Muyan.blackout = !!on;
            document.documentElement.classList.toggle('muyan-blackout', !!on);
          },
          current: [0, 0],
          total: 0,
          jumpTo: null,
          demoNext: false,
          demoRan: false,

          // Offline defaults: KaTeX from the vendored copy (the math
          // plugin otherwise pulls MathJax from jsDelivr — violates the
          // zero-network gate).
          defaults() {
            return { katex: { local: 'katex' } };
          },

          // Jump to a slide; safe before Reveal is ready (queued as jumpTo).
          goto(i, f) {
            this.jumpTo = i;
            if (this.reveal) {
              try {
                Reveal.slide(i, 0, f || 0);
                const ind = Reveal.getIndices();
                this.current = [ind.h || 0, ind.v || 0];
              } catch (e) {}
            }
          },

          load(slides, config, jumpTo, demo) {
            if (jumpTo != null) this.jumpTo = jumpTo;
            this.demoNext = (demo === true);
            const deck = document.getElementById('slides');
            // Reveal always initializes on slide 1; hide the slide layer
            // until we have jumped to the target page, otherwise reopening
            // the deck flashes slide 1 before landing on the real page.
            deck.style.visibility = 'hidden';
            if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.probe) {
              window.webkit.messageHandlers.probe.postMessage({ ev: 'hide', jumpTo: jumpTo });
            }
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

            // Mermaid: fenced ```mermaid blocks become .mermaid divs, then
            // rendered locally (no CDN). Pick a mermaid theme close to the
            // deck's Reveal theme.
            const darkThemes = ['black', 'league', 'night', 'blood', 'moon',
                                'dracula', 'simple', 'beige'];
            const fence = Array.from(deck.querySelectorAll('pre > code.language-mermaid'));
            for (const code of fence) {
              const div = document.createElement('div');
              div.className = 'mermaid';
              div.textContent = code.textContent;
              code.parentElement.replaceWith(div);
            }
            if (window.mermaid && deck.querySelector('.mermaid')) {
              try {
                mermaid.initialize({
                  startOnLoad: false,
                  securityLevel: 'loose',
                  theme: darkThemes.indexOf(t) >= 0 ? 'dark' : 'default'
                });
                mermaid.run({ nodes: deck.querySelectorAll('.mermaid') }).catch(function (e) {});
              } catch (e) {}
            }

            const cfg = Object.assign({
              embedded: false,
              plugins: [ RevealHighlight, RevealNotes, RevealZoom, RevealMath.KaTeX ]
            }, { controls: false, hash: false, progress: true }, Muyan.defaults(), config || {});
            // Gate 1: the notes plugin's S key pops a BROWSER window; the
            // presenter UI is native, so S is stripped here.
            if (cfg.keyboard !== false) {
              cfg.keyboard = Object.assign({}, cfg.keyboard, { 83: null });
            }

            // Rebuild without transitions: otherwise Reveal animates from
            // slide 1 to the target and the jump is visible as a flash.
            this._restoreTransition = cfg.transition || 'slide';
            cfg.transition = 'none';

            if (this.reveal) {
              try { Reveal.destroy(); } catch (e) {}
              this.reveal = null;
            }
            // Plugins (KaTeX etc.) append <script>/<link> to the document on
            // every initialize; drop the previous round so hot reloads don't
            // pile up hundreds of tags.
            if (this._pluginNodes) {
              this._pluginNodes.forEach((n) => n.remove());
              this._pluginNodes = null;
            }
            const beforeScripts = new Set(Array.from(document.scripts));
            const beforeLinks = new Set(Array.from(document.head.querySelectorAll('link')));
            Reveal.initialize(cfg).then(() => {
              this.reveal = Reveal;
              // Listener first: the initial Reveal.slide below must be seen.
              const postFragmentState = () => {
                const ind = Reveal.getIndices();
                if (window.webkit && window.webkit.messageHandlers &&
                    window.webkit.messageHandlers.fragmentchanged) {
                  window.webkit.messageHandlers.fragmentchanged.postMessage({ h: ind.h || 0, f: (ind.f == null ? -1 : ind.f) });
                }
              };
              // Reveal 4.3 has no single "fragmentschanged" event; mirror both.
              Reveal.on('fragmentshown', postFragmentState);
              Reveal.on('fragmenthidden', postFragmentState);
              Reveal.on('slidechanged', (event) => {
                this.current = [event.indexh, event.indexv || 0];
                if (window.webkit && window.webkit.messageHandlers &&
                    window.webkit.messageHandlers.slidechanged) {
                  window.webkit.messageHandlers.slidechanged.postMessage({
                    h: event.indexh, v: event.indexv || 0, total: slides.length
                  });
                  if (window.webkit.messageHandlers.probe) {
                    window.webkit.messageHandlers.probe.postMessage({ ev: 'slide', h: event.indexh });
                  }
                }
              });
              const target = (this.jumpTo != null) ? this.jumpTo : this.current[0];
              this.jumpTo = null;
              if (target != null && target < slides.length) {
                Reveal.slide(target, 0);
              }
              const ind = Reveal.getIndices();
              this.current = [ind.h || 0, ind.v || 0];
              try { Reveal.configure({ transition: this._restoreTransition || 'slide' }); } catch (e) {}
              requestAnimationFrame(() => {
                deck.style.visibility = 'visible';
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.probe) {
                  window.webkit.messageHandlers.probe.postMessage({ ev: 'show', h: (Reveal.getIndices().h || 0) });
                }
              });
              // Transition picker feedback: flip to a neighbour and back so
              // the new animation is actually seen (transitions only play
              // on slide changes).
              if (this.demoNext) {
                this.demoNext = false;
                this.demoRan = true;
                const base = (target != null && target < slides.length) ? target : 0;
                const other = (base + 1 < slides.length) ? base + 1 : Math.max(0, base - 1);
                if (other !== base) {
                  setTimeout(() => { try { Reveal.slide(other, 0); } catch (e) {} }, 420);
                  setTimeout(() => { try { Reveal.slide(base, 0); } catch (e) {} }, 1250);
                }
              }
              this._pluginNodes = Array.from(document.scripts)
                .filter((n) => !beforeScripts.has(n))
                .concat(Array.from(document.head.querySelectorAll('link'))
                  .filter((n) => !beforeLinks.has(n)));
            });
          }
        };
        </script>
        </body>
        </html>
        """
    }

    /// `window.Muyan.load(slides, config)` — JSON payloads are escaped
    /// for embedding in a single-quoted JS string literal.
    static func loadCall(deck: MarkdownDeck, jumpTo: Int? = nil, demo: Bool = false, clean: Bool = false) -> String {
        guard let slidesJSON = try? JSONEncoder().encode(deck.slides),
              let configJSON = try? JSONEncoder().encode(deck.config) else {
            return ""
        }
        let s = String(decoding: slidesJSON, as: UTF8.self)
        let c = String(decoding: configJSON, as: UTF8.self)
        let target = jumpTo.map(String.init) ?? "null"
        let demoArg = demo ? "true" : "false"
        return """
        (function(){
          const s = '\(escapeJS(s))';
          const c = '\(escapeJS(c))';
          const cfg = \(clean ? "{controls:false,progress:false,slideNumber:false,keyboard:false}" : "null");
          const base = JSON.parse(c);
          window.Muyan.load(JSON.parse(s), cfg ? Object.assign({}, base, cfg) : base, \(target), \(demoArg));
        })();
        """
    }

    /// Jump the deck to a slide without re-rendering (cursor-follow sync).
    static func gotoCall(_ index: Int, fragment: Int = 0) -> String {
        "window.Muyan && window.Muyan.goto(\(index), \(fragment));"
    }

    /// Restore the current slide index after a hot reload.
    static func restoreSlide(index: Int) -> String {
        "window.Muyan.current = [\(index), 0];"
    }

    static func currentSlideIndexJS() -> String {
        "JSON.stringify({h: window.Muyan.current[0], total: window.Muyan.total})"
    }

    private static func escapeJS(_ json: String) -> String {
        // The JSON is embedded inside a single-quoted JS string literal:
        // escape backslashes and single quotes.
        json.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "'", with: "\\'")
    }
}
