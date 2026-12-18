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
        <link id="hljs-theme" rel="stylesheet" href="plugin/highlight/monokai.css"/>
        <link rel="stylesheet" href="katex/dist/katex.min.css"/>
        <style>
          html { background:#000; }
          .reveal-4x .slides { font-size: 28px; }
          .reveal .slide-number { left:20px; right:auto; bottom:20px; font-size:14px; }
          /* Editing preview shows every fragment; presenting keeps Reveal's step-by-step reveal. */
          /* CSS transforms do not apply to inline elements — Reveal's
             transform-based fragment effects need inline-block spans. */
          .reveal .slides section span.fragment.zoom-in,
          .reveal .slides section span.fragment.grow,
          .reveal .slides section span.fragment.shrink,
          .reveal .slides section span.fragment.fade-up,
          .reveal .slides section span.fragment.fade-down,
          .reveal .slides section span.fragment.fade-right,
          .reveal .slides section span.fragment.fade-left { display: inline-block; }
          html.muyan-edit-preview .reveal .fragment { opacity: 1 !important; visibility: visible !important; transform: none !important; }
          /* Presenter blackout (B key / HUD button) covers the whole webview. */
          html.muyan-blackout body::after { content: ""; position: fixed; inset: 0; background: #000; z-index: 99999; }
          html.muyan-whiteout body::after { content: ""; position: fixed; inset: 0; background: #fff; z-index: 99999; }
          .reveal-4x { }
          .reveal section.lead { text-align: center; }
          .reveal .marp-header { position: absolute; top: 16px; left: 32px; right: 32px; font-size: 16px; opacity: .72; pointer-events: none; }
          .reveal .marp-footer { position: absolute; bottom: 16px; left: 32px; right: 32px; font-size: 16px; opacity: .72; pointer-events: none; }
          .reveal section.marp-has-bg > *:not(.marp-bg-pane):not(.marp-header):not(.marp-footer):not(style) { position: relative; z-index: 1; }
          .reveal .marp-bg-pane { position: absolute; z-index: 0; display: flex; overflow: hidden; pointer-events: none; }
          .reveal .marp-bg-pane.marp-bg-full { inset: 0; }
          .reveal section.marp-bg-left .marp-bg-pane { left: 0; top: 0; bottom: 0; width: var(--marp-split, 50%); }
          .reveal section.marp-bg-right .marp-bg-pane { right: 0; top: 0; bottom: 0; width: var(--marp-split, 50%); }
          .reveal .marp-bg-image { flex: 1; min-width: 0; background-size: cover; background-position: center; background-repeat: no-repeat; }
          .reveal section.marp-bg-vertical .marp-bg-pane { flex-direction: column; }
          .reveal section.marp-bg-left { padding-left: calc(var(--marp-split, 50%) + 28px) !important; }
          .reveal section.marp-bg-right { padding-right: calc(var(--marp-split, 50%) + 28px) !important; }
          .reveal .marp-autoscale { width: 100%; transform-origin: center center; }
          html:not(.muyan-edit-preview) .reveal .slides section[data-visibility="hidden"] { display: none !important; }
          .reveal .marp-fragment-list { display: inline-block; text-align: left; }
          .reveal .marp-fit { white-space: nowrap; }
          .reveal .slides section:has(.pdf-slide) { padding: 0 !important; top: 0 !important; height: 100% !important; }
          .pdf-slide { position: relative; width: 100%; height: 100%; display: flex; align-items: center; justify-content: center; background: #000; overflow: hidden; }
          .pdf-zoom-layer { width: 100%; height: 100%; display: flex; align-items: center; justify-content: center; transform-origin: 50% 50%; will-change: transform; }
          .pdf-slide img { width: 100%; height: 100%; object-fit: contain; display: block; }
          #muyan-pdf-links, #muyan-pdf-highlights { position: fixed; inset: 0; pointer-events: none; }
          #muyan-pdf-links { z-index: 99995; }
          #muyan-pdf-highlights { z-index: 99994; }
          .muyan-pdf-link { position: fixed; pointer-events: auto; cursor: pointer; border-radius: 4px; }
          .muyan-pdf-link:hover { background: rgba(10,132,255,.18); }
          html.muyan-ink-on .muyan-pdf-link { pointer-events: none; }
          .muyan-pdf-hl { position: fixed; background: rgba(255,214,10,.38); border-radius: 2px; pointer-events: none; }
          .muyan-pdf-hl.current { background: rgba(255,149,0,.58); box-shadow: 0 0 0 1px rgba(255,149,0,.9); }
          #muyan-break-overlay { position: fixed; inset: 0; background: #000; color: #f5f5f7; z-index: 100000; display: none; flex-direction: column; align-items: center; justify-content: center; font-family: -apple-system, system-ui, sans-serif; }
          #muyan-break-time { font-size: 22vw; font-weight: 300; font-variant-numeric: tabular-nums; letter-spacing: 0.02em; line-height: 1; }
          .muyan-break-label { margin-top: 3vh; font-size: 2.2vw; color: #a1a1aa; }
          #muyan-whiteboard { position: fixed; inset: 0; background: #fff; z-index: 99996; display: none; pointer-events: none; }
          html.muyan-whitecanvas #muyan-whiteboard { display: block; }
          #muyan-ink { position: fixed; inset: 0; width: 100vw; height: 100vh; z-index: 99997; display: block; pointer-events: none; }
          html.muyan-ink-on #muyan-ink { pointer-events: auto; cursor: crosshair; }
          #muyan-laser { position: fixed; width: 14px; height: 14px; margin: -7px 0 0 -7px; border-radius: 50%;
            background: #ff3b30; box-shadow: 0 0 12px 4px rgba(255,59,48,.65); pointer-events: none;
            z-index: 100000; display: none; }
          #muyan-laser.pointer-dot { width: 18px; height: 18px; margin: -9px 0 0 -9px; background: #111;
            border: 3px solid #fff; box-shadow: 0 0 8px rgba(0,0,0,.45); }
          #muyan-laser.pointer-ring { width: 30px; height: 30px; margin: -15px 0 0 -15px; background: transparent;
            border: 4px solid #ff3b30; box-shadow: 0 0 10px rgba(255,59,48,.5); }
          #muyan-laser-trail { position: fixed; inset: 0; width: 100vw; height: 100vh; z-index: 99999; pointer-events: none; }
          /* Slidev-style semantic layouts (via layout: / <!-- _layout: ... -->) */
          .reveal .slides section.layout-cover { text-align: center; }
          .reveal .slides section.layout-cover > h1,
          .reveal .slides section.layout-cover > h2 { font-size: 2.4em; margin-bottom: .3em; }
          .reveal .slides section.layout-center { text-align: center; }
          .reveal .slides section.layout-center > * { margin-left: auto; margin-right: auto; }
          .reveal .slides section.layout-center > ul,
          .reveal .slides section.layout-center > ol { display: table; text-align: left; margin-left: auto; margin-right: auto; }
          .reveal .slides section.layout-two-cols { column-count: 2; column-gap: 48px; }
          .reveal .slides section.layout-two-cols > h1,
          .reveal .slides section.layout-two-cols > h2 { column-span: all; }
          .reveal .slides section.layout-image-right > img:first-of-type,
          .reveal .slides section.layout-image-right img { float: right; max-width: 45%; max-height: 75%; margin: 0 0 18px 32px; border-radius: 10px; }
          .reveal .slides section.layout-image-left > img:first-of-type,
          .reveal .slides section.layout-image-left img { float: left; max-width: 45%; max-height: 75%; margin: 0 32px 18px 0; border-radius: 10px; }
          .reveal .slides section.layout-quote { text-align: center; }
          .reveal .slides section.layout-quote blockquote { font-size: 1.4em; border-left: none; width: 100%; margin: .4em auto; font-style: italic; }
          .reveal .slides section.layout-section { text-align: left; }
          .reveal .slides section.layout-section > h1,
          .reveal .slides section.layout-section > h2 { font-size: 2.2em; }
          .reveal .slides section.layout-fact { text-align: center; }
          .reveal .slides section.layout-fact > h1,
          .reveal .slides section.layout-fact > h2 { font-size: 3.2em; }
          .reveal .slides section.layout-statement { text-align: center; }
          .reveal .slides section.layout-statement > p { font-size: 1.5em; font-weight: 600; }
          .reveal .slides section.layout-full { padding: 0 !important; overflow: hidden; }
          .reveal .slides section.layout-full > p:has(> img:only-child) { margin: 0 !important; padding: 0 !important; width: 100% !important; height: 100% !important; display: block !important; text-align: center; }
          .reveal .slides section.layout-full > p > img:only-child,
          .reveal .slides section.layout-full > img { display: block !important; width: 100% !important; height: 100% !important; max-width: none !important; max-height: none !important; margin: 0 !important; border: 0 !important; border-radius: 0 !important; background: transparent !important; box-shadow: none !important; object-fit: cover; object-position: center; }
          .reveal .slides section.layout-full > figure.muyan-figure { margin: 0 !important; padding: 0 !important; width: 100% !important; height: 100% !important; max-width: none !important; display: block !important; }
          .reveal .slides section.layout-full > figure.muyan-figure > img { width: 100% !important; height: 100% !important; max-width: none !important; max-height: none !important; margin: 0 !important; border-radius: 0 !important; box-shadow: none !important; object-fit: cover; object-position: center; }
          .reveal .slides section.layout-full > figure.muyan-figure > figcaption { display: none; }
          .reveal .slides section figure.muyan-figure { margin: 18px auto; padding: 0; max-width: 100%; text-align: center; }
          .reveal .slides section figure.muyan-figure > img { display: block; margin: 0 auto; width: auto; height: auto; max-width: 100%; max-height: 60vh; border: 0; border-radius: 10px; background: transparent; box-shadow: 0 8px 24px rgba(0,0,0,.18); }
          .reveal .slides section figure.muyan-figure > figcaption { margin-top: 8px; font-size: .55em; line-height: 1.35; opacity: .7; }
          .reveal .slides section.layout-image-right > figure.muyan-figure { float: right; width: 45%; margin: 0 0 18px 32px; }
          .reveal .slides section.layout-image-left > figure.muyan-figure { float: left; width: 45%; margin: 0 32px 18px 0; }
          .reveal .slides section.layout-image-right > figure.muyan-figure > img,
          .reveal .slides section.layout-image-left > figure.muyan-figure > img { float: none; width: 100%; max-width: 100%; max-height: 65vh; margin: 0; }
          .reveal .slides section.layout-intro > h1 { font-size: 2.6em; }
          .reveal .slides section.layout-end { text-align: center; }
          .reveal .slides section.layout-big-points > ul,
          .reveal .slides section.layout-big-points > ol { font-size: 1.35em; line-height: 1.55; }
          .reveal .slides section.layout-two-cols-header { column-count: 2; column-gap: 48px; }
          .reveal .slides section.layout-two-cols-header > h1,
          .reveal .slides section.layout-two-cols-header > h2 { column-span: all; }
          .reveal .slides section .muyan-cols { display: grid; grid-template-columns: 1fr 1fr; gap: 32px; text-align: left; align-items: start; }
          .reveal .slides section .muyan-col { min-width: 0; }
          .reveal .slides section.layout-two-cols > .muyan-cols,
          .reveal .slides section.layout-two-cols-header > .muyan-cols { column-span: all; }
          .reveal .slides section.layout-two-cols:has(> .muyan-cols),
          .reveal .slides section.layout-two-cols-header:has(> .muyan-cols) { column-count: auto; }
          .reveal .slides section.layout-iframe > iframe,
          .reveal .slides section.layout-iframe-left > iframe,
          .reveal .slides section.layout-iframe-right > iframe { width: 100%; height: 100%; min-height: 520px; border: 0; border-radius: 10px; }
          .reveal .slides section.layout-iframe-left > iframe { width: 50%; float: left; margin-right: 28px; }
          .reveal .slides section.layout-iframe-right > iframe { width: 50%; float: right; margin-left: 28px; }
          .reveal .muyan-bg-gradient { position: absolute; inset: 0; z-index: 0; pointer-events: none; }
          .reveal section.muyan-has-gradient > *:not(.muyan-bg-gradient):not(.muyan-layer):not(.marp-bg-pane):not(.marp-header):not(.marp-footer):not(style):not(aside) { position: relative; z-index: 1; }
          .muyan-code-tabs { width: 100%; margin: 8px 0; }
          .muyan-code-tab-bar { display: flex; gap: 6px; margin-bottom: 6px; flex-wrap: wrap; }
          .reveal .slides .muyan-code-tab-btn { font: inherit; font-size: .55em; padding: 4px 12px; border-radius: 6px; border: 1px solid rgba(128,128,128,.45); background: transparent; color: inherit; cursor: pointer; opacity: .65; }
          .reveal .slides .muyan-code-tab-btn.active { opacity: 1; border-color: currentColor; font-weight: 600; }
          .muyan-code-tab-panel { display: none; }
          .muyan-code-tab-panel.active { display: block; }
          .muyan-icon { display: inline-flex; align-items: center; vertical-align: -0.125em; }
          .muyan-icon svg { width: 1em; height: 1em; }
          .reveal .slides section .muyan-layer { position: absolute; left: 0; right: 0; padding: 12px 26px; pointer-events: none; z-index: 6; font-size: .5em; line-height: 1.35; opacity: .78; }
          .reveal .slides section .muyan-layer-top { top: 0; }
          .reveal .slides section .muyan-layer-bottom { bottom: 0; text-align: center; }
          .reveal .slides section:has(> .muyan-layer-top) { padding-top: 54px; }
          .reveal .slides section:has(> .muyan-layer-bottom) { padding-bottom: 54px; }
          .reveal .slides section:has(> .marp-header) .muyan-layer-top { top: 44px; }
          .reveal .slides section:has(> .marp-footer) .muyan-layer-bottom { bottom: 44px; }
        </style>
        </head>
        <body>
        <div class="reveal" id="deck">
          <div class="slides" id="slides"></div>
        </div>
        <div id="muyan-break-overlay"><div id="muyan-break-time">05:00</div><div class="muyan-break-label">休息中 · 按 Esc 结束</div></div>
        <div id="muyan-pdf-links"></div>
        <div id="muyan-pdf-highlights"></div>
        <div id="muyan-whiteboard"></div>
        <canvas id="muyan-ink"></canvas>
        <canvas id="muyan-laser-trail"></canvas>
        <div id="muyan-laser"></div>
        <script src="reveal.js"></script>
        <script src="plugin/highlight/highlight.js"></script>
        <script src="plugin/notes/notes.js"></script>
        <script src="plugin/zoom/zoom.js"></script>
        <script src="plugin/math/math.js"></script>
        <script src="plugin/search/search.js"></script>
        <script src="mermaid/mermaid.min.js"></script>
        <script>
        window.addEventListener('resize', function () {
          if (window.Muyan && window.Muyan.layoutPDFOverlays) window.Muyan.layoutPDFOverlays();
          if (window.Muyan && window.Muyan.fitHeadings) window.Muyan.fitHeadings();
          if (window.Muyan && window.Muyan.reapplyAutoScaling) window.Muyan.reapplyAutoScaling();
        });
        window.MuyanCodeTabs = {
          select: function(btn, idx) {
            var wrap = btn.closest('.muyan-code-tabs');
            if (!wrap) return;
            wrap.querySelectorAll('.muyan-code-tab-btn').forEach(function(b, i){ b.classList.toggle('active', i === idx); });
            wrap.querySelectorAll('.muyan-code-tab-panel').forEach(function(p, i){ p.classList.toggle('active', i === idx); });
            if (window.Reveal && Reveal.layout) { try { Reveal.layout(); } catch(e){} }
            if (window.Muyan && window.Muyan.reapplyAutoScaling) { try { window.Muyan.reapplyAutoScaling(); } catch(e){} }
          }
        };
        document.addEventListener('click', function (ev) {
          if (ev.target && ev.target.closest && ev.target.closest('.muyan-code-tab-btn')) {
            ev.preventDefault(); ev.stopPropagation(); return;
          }
        }, true);
        document.addEventListener('click', function (ev) {
          // Ink / annotation mode: clicks draw instead of navigating.
          if (window.Muyan && window.Muyan.inkMode) return;
          if (window.Muyan && window.Muyan.suppressClickUntil && Date.now() < window.Muyan.suppressClickUntil) return;
          // While presenting: a click anywhere advances fragments / slides.
          if (window.Muyan && window.Muyan.clickAdvance) {
            if (ev.altKey || ev.ctrlKey || ev.metaKey || ev.shiftKey) return;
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

        // Audience window operated directly (remote / touch / second display):
        // right-click goes back, left click advances (see clickAdvance).
        document.addEventListener('contextmenu', function (ev) {
          if (window.Muyan && window.Muyan.remoteNav) {
            ev.preventDefault();
            if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.nav) {
              window.webkit.messageHandlers.nav.postMessage({ action: 'prev' });
            }
          }
        });

        // While the audience is blacked out, freeze navigation keys on every
        // webview so hidden slides cannot be advanced by accident.
        window.addEventListener('keydown', function (ev) {
          if (!window.Muyan || !(window.Muyan.blackout || window.Muyan.whiteout || window.Muyan.navLocked)) return;
          var keys = ['ArrowRight', 'ArrowLeft', 'ArrowUp', 'ArrowDown', 'PageUp', 'PageDown', 'Home', 'End', ' '];
          if (keys.indexOf(ev.key) >= 0) {
            ev.preventDefault();
            ev.stopImmediatePropagation();
          }
        }, true);

        window.Muyan = {
          reveal: null,
          setEditingPreview: function(on) {
            document.documentElement.classList.toggle('muyan-edit-preview', !!on);
          },
          clickAdvance: false,
          setClickAdvance: function(on) {
            window.Muyan.clickAdvance = !!on;
          },
          _autoScalingDefault: false,
          _autoScaleTimer: null,
          reapplyAutoScaling: function() {
            if (this._autoScaleTimer) clearTimeout(this._autoScaleTimer);
            this._autoScaleTimer = setTimeout(function() {
              window.Muyan._autoScaleTimer = null;
              try { window.Muyan.applyAutoScaling(!!window.Muyan._autoScalingDefault); } catch(e) {}
            }, 60);
          },
          applyAutoScaling: function(defaultOn) {
            this._autoScalingDefault = !!defaultOn;
            var slides = document.querySelectorAll('.reveal .slides section');
            var cfg = (window.Reveal && Reveal.getConfig) ? Reveal.getConfig() : { width: 1280, height: 720 };
            var maxW = (cfg.width || 1280) * 0.94;
            var maxH = (cfg.height || 720) * 0.88;
            slides.forEach(function(sec) {
              var attr = sec.getAttribute('data-auto-scaling');
              var enabled = attr != null ? attr === 'true' : !!defaultOn;
              var wrap = sec.querySelector(':scope > .marp-autoscale');
              if (!enabled) return;
              if (!wrap) {
                wrap = document.createElement('div');
                wrap.className = 'marp-autoscale';
                var skip = function(n) {
                  if (n.nodeType !== 1) return true;
                  return n.classList.contains('marp-bg-pane') || n.classList.contains('marp-header') ||
                    n.classList.contains('marp-footer') || n.classList.contains('muyan-layer') ||
                    n.classList.contains('muyan-bg-gradient') || n.tagName === 'ASIDE' || n.tagName === 'STYLE';
                };
                var kids = Array.prototype.filter.call(sec.children, function(n) { return !skip(n); });
                if (!kids.length) return;
                sec.insertBefore(wrap, kids[0]);
                kids.forEach(function(k) { wrap.appendChild(k); });
              }
              wrap.style.zoom = '1';
              var h = wrap.scrollHeight || 1;
              var f = Math.min(1, maxH / h);
              var sw = wrap.scrollWidth || 0;
              var cw = wrap.clientWidth || 0;
              if (cw > 0 && sw > cw + 2) f = Math.min(f, maxW / sw);
              if (f < 0.999) wrap.style.zoom = String(Math.max(0.35, f));
            });
          },
          applyGradientBackgrounds: function() {
            var secs = document.querySelectorAll('.reveal .slides section.muyan-has-gradient');
            for (var i = 0; i < secs.length; i++) {
              var sec = secs[i];
              var g = sec.querySelector(':scope > .muyan-bg-gradient');
              if (!g) continue;
              var grad = g.style.backgroundImage || g.style.background || getComputedStyle(g).backgroundImage || '';
              if (!grad || grad === 'none') continue;
              try {
                var bgEl = (window.Reveal && Reveal.getSlideBackground) ? Reveal.getSlideBackground(sec) : null;
                if (bgEl) {
                  bgEl.style.backgroundImage = grad;
                  bgEl.style.backgroundSize = 'cover';
                  bgEl.style.backgroundPosition = 'center';
                  g.style.display = 'none';
                }
              } catch (e) {}
            }
          },
          blackout: false,
          setBlackout: function(on) {
            window.Muyan.blackout = !!on;
            document.documentElement.classList.toggle('muyan-blackout', !!on);
          },
          whiteout: false,
          setWhiteout: function(on) {
            window.Muyan.whiteout = !!on;
            document.documentElement.classList.toggle('muyan-whiteout', !!on);
          },
          current: [0, 0],
          total: 0,
          jumpTo: null,
          demoNext: false,
          demoRan: false,
          flatMap: [],
          inkMode: false,
          laserOn: false,
          inkBound: false,
          inkDown: false,
          inkLast: null,
          inkColor: '#ff3b30',
          inkWidth: 4,
          inkBrush: 'pen',
          laserTrail: [],
          laserStyle: 'laser',
          fitHeadings: function() {
            var cfg = (window.Reveal && Reveal.getConfig) ? Reveal.getConfig() : { width: 1280, height: 720 };
            var maxW = (cfg.width || 1280) * 0.9;
            var heads = document.querySelectorAll('.reveal .slides section .marp-fit');
            for (var i = 0; i < heads.length; i++) {
              var h = heads[i];
              h.style.fontSize = '';
              var cs = window.getComputedStyle(h);
              var base = parseFloat(cs.fontSize) || 40;
              var w = h.scrollWidth || 0;
              if (w > maxW && base > 18) {
                h.style.fontSize = Math.max(18, Math.floor(base * maxW / w)) + 'px';
              }
            }
          },
          setLaserStyle(style, custom) {
            const ok = ['laser', 'dot', 'ring', 'custom'];
            this.laserStyle = ok.indexOf(style) >= 0 ? style : 'laser';
            const el = document.getElementById('muyan-laser');
            if (!el) return;
            el.className = (this.laserStyle === 'dot' || this.laserStyle === 'ring') ? ('pointer-' + this.laserStyle) : '';
            el.style.width = ''; el.style.height = ''; el.style.margin = '';
            el.style.background = ''; el.style.backgroundImage = ''; el.style.border = '';
            el.style.boxShadow = ''; el.style.borderRadius = ''; el.style.boxSizing = '';
            if (this.laserStyle === 'custom' && custom) {
              const c = (typeof custom === 'string') ? JSON.parse(custom) : custom;
              const size = Math.max(4, Number(c.size) || 24);
              el.style.boxSizing = 'border-box';
              el.style.width = size + 'px';
              el.style.height = size + 'px';
              el.style.margin = (-size / 2) + 'px 0 0 ' + (-size / 2) + 'px';
              const col = c.color || '#ff3b30';
              const bw = Math.max(0, Number(c.borderWidth) || 0);
              el.style.border = bw > 0 ? (bw + 'px solid ' + (c.borderColor || '#ffffff')) : 'none';
              el.style.borderRadius = (c.shape === 'square') ? '3px' : '50%';
              if (c.shape === 'ring') { el.style.background = 'transparent'; }
              else if (c.shape === 'target') {
                el.style.background = 'transparent';
                el.style.backgroundImage = 'radial-gradient(circle, ' + col + ' 0 28%, transparent 30%)';
              } else { el.style.background = col; }
              el.style.boxShadow = c.shadow ? '0 0 10px 2px rgba(0,0,0,.45)' : '';
            }
          },
          remoteNav: false,
          remoteNavBound: false,
          navLocked: false,
          setNavLock(on) {
            this.navLocked = !!on;
          },
          setRemoteNav(on) {
            this.remoteNav = !!on;
            if (!this.remoteNav || this.remoteNavBound) return;
            this.remoteNavBound = true;
            window.addEventListener('keydown', function (ev) {
              if (!window.Muyan || !window.Muyan.remoteNav) return;
              if (ev.metaKey || ev.ctrlKey || ev.altKey) return;
              const t = ev.target;
              if (t && (t.tagName === 'INPUT' || t.tagName === 'TEXTAREA' || t.isContentEditable)) return;
              let action = null;
              switch (ev.key) {
                case 'ArrowRight': case 'ArrowDown': case 'PageDown':
                case ' ': case 'Enter': case 'n': case 'N':
                  action = 'next'; break;
                case 'ArrowLeft': case 'ArrowUp': case 'PageUp':
                case 'Backspace': case 'p': case 'P':
                  action = 'prev'; break;
                case 'Home': action = 'first'; break;
                case 'End': action = 'last'; break;
              }
              if (action && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.nav) {
                window.webkit.messageHandlers.nav.postMessage({ action: action });
                ev.preventDefault();
                ev.stopImmediatePropagation();
              }
            }, true);
          },
          inkBySlide: {},
          inkRedoBySlide: {},
          whiteCanvas: false,
          searchHighlights: [],
          zoomScale: 1,
          zoomPanX: 0,
          zoomPanY: 0,
          zoomBound: false,
          suppressClickUntil: 0,
          _gestureBase: null,
          _pan: null,
          pdfBaseFrame() {
            const img = document.querySelector('section.present .pdf-slide img');
            if (!img || !img.naturalWidth) return null;
            const slide = img.closest('.pdf-slide') || img.parentElement;
            const sr = slide.getBoundingClientRect();
            const ar = img.naturalWidth / img.naturalHeight;
            let w = sr.width, h = w / ar;
            if (h > sr.height) { h = sr.height; w = h * ar; }
            return { x: sr.left + (sr.width - w) / 2, y: sr.top + (sr.height - h) / 2,
                     w: Math.max(1, w), h: Math.max(1, h) };
          },
          updatePDFImageQuality() {
            const img = document.querySelector('section.present .pdf-slide img[data-muyan-src]');
            if (!img) return;
            const normal = img.getAttribute('data-muyan-src');
            const hd = img.getAttribute('data-muyan-hd') || normal;
            const cur = img.getAttribute('src') || '';
            const wantHD = this.zoomScale > 1.25;
            if (wantHD && hd !== normal && cur !== hd) {
              img.src = hd;
              return;
            }
            if (!wantHD && cur && cur !== normal && cur.indexOf('muyan-pdf://') === 0) {
              img.src = normal;
            }
          },
          applyPDFZoom() {
            const base = this.pdfBaseFrame();
            const layers = document.querySelectorAll('.pdf-zoom-layer');
            if (!base) { layers.forEach((l) => { l.style.transform = ''; }); return; }
            const tx = (this.zoomPanX || 0) * base.w;
            const ty = (this.zoomPanY || 0) * base.h;
            const tf = (this.zoomScale === 1) ? '' : ('translate(' + tx + 'px,' + ty + 'px) scale(' + this.zoomScale + ')');
            layers.forEach((l) => { l.style.transformOrigin = '50% 50%'; l.style.transform = tf; });
            this.redrawInk();
            this.layoutPDFOverlays();
            if (this._qualityTimer) clearTimeout(this._qualityTimer);
            this._qualityTimer = setTimeout(() => {
              this._qualityTimer = null;
              this.updatePDFImageQuality();
            }, 220);
          },
          showBreak(seconds) {
            const el = document.getElementById('muyan-break-overlay');
            const t = document.getElementById('muyan-break-time');
            if (!el || !t) return;
            const secs = Math.max(0, Math.floor(Number(seconds) || 0));
            const m = Math.floor(secs / 60), s = secs % 60;
            t.textContent = (m < 10 ? '0' : '') + m + ':' + (s < 10 ? '0' : '') + s;
            el.style.display = 'flex';
          },
          hideBreak() {
            const el = document.getElementById('muyan-break-overlay');
            if (el) el.style.display = 'none';
          },
          setPDFZoom(scale, panX, panY) {
            this.zoomScale = Math.min(4, Math.max(1, Number(scale) || 1));
            this.zoomPanX = Number(panX) || 0;
            this.zoomPanY = Number(panY) || 0;
            if (this.zoomScale === 1) { this.zoomPanX = 0; this.zoomPanY = 0; }
            this.applyPDFZoom();
          },
          postPDFZoom() {
            if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.pdfZoom) {
              window.webkit.messageHandlers.pdfZoom.postMessage({ scale: this.zoomScale, panX: this.zoomPanX, panY: this.zoomPanY });
            }
          },
          zoomAt(focalX, focalY, newScale, post) {
            const ns = Math.min(4, Math.max(1, newScale));
            if (ns === 1) {
              this.zoomScale = 1; this.zoomPanX = 0; this.zoomPanY = 0;
              this.applyPDFZoom();
              if (post !== false) this.postPDFZoom();
              return;
            }
            const base = this.pdfBaseFrame();
            if (!base) return;
            const cx = base.x + base.w / 2, cy = base.y + base.h / 2;
            const u = (focalX - cx) / base.w, v = (focalY - cy) / base.h;
            const limit = Math.max(0.05, (ns - 1) * 0.5 + 0.15);
            this.zoomScale = ns;
            this.zoomPanX = Math.max(-limit, Math.min(limit, u * (1 - ns)));
            this.zoomPanY = Math.max(-limit, Math.min(limit, v * (1 - ns)));
            this.applyPDFZoom();
            if (post !== false) this.postPDFZoom();
          },
          bindPDFZoom() {
            if (this.zoomBound) return;
            this.zoomBound = true;
            document.addEventListener('wheel', (ev) => {
              if (!ev.altKey && !ev.ctrlKey && !ev.metaKey) return;
              if (!document.querySelector('section.present .pdf-slide')) return;
              ev.preventDefault();
              const factor = ev.deltaY < 0 ? 1.15 : 1 / 1.15;
              this.zoomAt(ev.clientX, ev.clientY, this.zoomScale * factor, true);
            }, { passive: false });
            document.addEventListener('gesturestart', (ev) => {
              if (!document.querySelector('section.present .pdf-slide')) return;
              ev.preventDefault();
              this._gestureBase = this.zoomScale;
            });
            document.addEventListener('gesturechange', (ev) => {
              if (!document.querySelector('section.present .pdf-slide') || !this._gestureBase) return;
              ev.preventDefault();
              this.zoomAt(ev.clientX, ev.clientY, this._gestureBase * ev.scale, false);
            });
            document.addEventListener('gestureend', () => {
              if (this._gestureBase != null) { this._gestureBase = null; this.postPDFZoom(); }
            });
            document.addEventListener('mousedown', (ev) => {
              if (ev.button !== 0 || this.zoomScale <= 1 || this.inkMode || !ev.target.closest) return;
              if (ev.target.closest('.muyan-pdf-link') || ev.target.closest('a')) return;
              if (!ev.target.closest('.pdf-slide')) return;
              const base = this.pdfBaseFrame();
              if (!base) return;
              this._pan = { startX: ev.clientX, startY: ev.clientY, panX: this.zoomPanX, panY: this.zoomPanY, baseW: base.w, baseH: base.h, moved: false };
              ev.preventDefault();
            });
            document.addEventListener('mousemove', (ev) => {
              const p = this._pan;
              if (!p) return;
              const dx = ev.clientX - p.startX, dy = ev.clientY - p.startY;
              if (Math.abs(dx) + Math.abs(dy) > 3) p.moved = true;
              this.zoomPanX = p.panX + dx / p.baseW;
              this.zoomPanY = p.panY + dy / p.baseH;
              this.applyPDFZoom();
            });
            document.addEventListener('mouseup', () => {
              const p = this._pan;
              if (!p) return;
              this._pan = null;
              if (p.moved) {
                this.suppressClickUntil = Date.now() + 300;
                this.postPDFZoom();
              }
            });
          },
          loadPDFPageImages() {
            const all = Array.from(document.querySelectorAll('.reveal .slides > section'));
            let cur = all.findIndex((s) => s.classList.contains('present'));
            if (cur < 0) cur = 0;
            all.forEach((sec, i) => {
              const img = sec.querySelector('img[data-muyan-src]');
              if (!img) return;
              const should = Math.abs(i - cur) <= 1;
              const src = img.getAttribute('src');
              if (should) {
                if (!src || src.indexOf('muyan-pdf://') !== 0) {
                  const hd = img.getAttribute('data-muyan-hd');
                  img.src = (this.zoomScale > 1.25 && hd) ? hd : img.getAttribute('data-muyan-src');
                }
              } else if (src) {
                img.removeAttribute('src');
              }
            });
            const presentImg = document.querySelector('section.present .pdf-slide img[data-muyan-src]');
            if (presentImg && !presentImg.getAttribute('src')) {
              const hd = presentImg.getAttribute('data-muyan-hd');
              presentImg.src = (this.zoomScale > 1.25 && hd) ? hd : presentImg.getAttribute('data-muyan-src');
            }
          },
          layoutPDFOverlays() {
            this.bindPDFZoom();
            this.loadPDFPageImages();
            const rootLinks = document.getElementById('muyan-pdf-links');
            const rootHl = document.getElementById('muyan-pdf-highlights');
            if (!rootLinks || !rootHl) return;
            rootLinks.innerHTML = '';
            rootHl.innerHTML = '';
            const slide = document.querySelector('section.present .pdf-slide');
            if (!slide) return;
            const img = slide.querySelector('img');
            if (img && (!img.complete || !img.naturalWidth)) {
              if (!img._muyanOverlayBound) {
                img._muyanOverlayBound = true;
                img.addEventListener('load', () => { if (window.Muyan) window.Muyan.layoutPDFOverlays(); }, { once: true });
              }
              return;
            }
            const fr = this.inkFrame();
            let links = [];
            try { links = JSON.parse(slide.getAttribute('data-links') || '[]'); } catch (e) {}
            for (const l of links) {
              const a = document.createElement('a');
              a.href = '#';
              a.className = 'muyan-pdf-link';
              a.style.left = (fr.x + l.x * fr.w) + 'px';
              a.style.top = (fr.y + l.y * fr.h) + 'px';
              a.style.width = (l.w * fr.w) + 'px';
              a.style.height = (l.h * fr.h) + 'px';
              a.addEventListener('click', (ev) => {
                ev.preventDefault();
                ev.stopPropagation();
                if (window.Muyan.inkMode) return;
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.pdfLink) {
                  window.webkit.messageHandlers.pdfLink.postMessage({ kind: l.kind, target: String(l.target) });
                }
              });
              rootLinks.appendChild(a);
            }
            for (const r of (this.searchHighlights || [])) {
              const div = document.createElement('div');
              div.className = 'muyan-pdf-hl' + (r.current ? ' current' : '');
              div.style.left = (fr.x + r.x * fr.w) + 'px';
              div.style.top = (fr.y + r.y * fr.h) + 'px';
              div.style.width = (r.w * fr.w) + 'px';
              div.style.height = (r.h * fr.h) + 'px';
              rootHl.appendChild(div);
            }
          },
          setSearchHighlights(rects) {
            this.searchHighlights = Array.isArray(rects) ? rects : [];
            this.layoutPDFOverlays();
          },
          clearSearchHighlights() {
            this.searchHighlights = [];
            this.layoutPDFOverlays();
          },
          inkCurrent: null,

          flatToIndices(i) {
            const m = (this.flatMap || [])[i];
            return m || { h: i, v: 0 };
          },
          flatIndex(h, v) {
            const map = this.flatMap || [];
            for (let i = 0; i < map.length; i++) {
              if (map[i].h === h && map[i].v === (v || 0)) return i;
            }
            return h || 0;
          },
          currentFlat() {
            try {
              const ind = Reveal.getIndices();
              return this.flatIndex(ind.h || 0, ind.v || 0);
            } catch (e) { return 0; }
          },
          inkKey() { return 's' + this.currentFlat() + (this.whiteCanvas ? 'w' : ''); },
          inkList() {
            const k = this.inkKey();
            if (!this.inkBySlide[k]) this.inkBySlide[k] = [];
            return this.inkBySlide[k];
          },
          notifyInkChanged() {
            if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.inkChanged) {
              window.webkit.messageHandlers.inkChanged.postMessage({});
            }
          },
          loadInkMap(map) {
            this.inkBySlide = (map && typeof map === 'object' && !Array.isArray(map)) ? map : {};
            this.inkRedoBySlide = {};
            this.inkCurrent = null;
            this.redrawInk();
          },

          inkFrame() {
            const img = document.querySelector('section.present .pdf-slide img');
            if (img && img.naturalWidth) {
              const base = this.pdfBaseFrame();
              if (base) {
                const s = this.zoomScale || 1;
                if (s !== 1 || this.zoomPanX || this.zoomPanY) {
                  const cx = base.x + base.w / 2 + (this.zoomPanX || 0) * base.w;
                  const cy = base.y + base.h / 2 + (this.zoomPanY || 0) * base.h;
                  return { x: cx - base.w * s / 2, y: cy - base.h * s / 2, w: base.w * s, h: base.h * s };
                }
                return base;
              }
            }
            const slides = document.querySelector('.reveal .slides');
            if (slides) {
              const r = slides.getBoundingClientRect();
              if (r.width > 1 && r.height > 1) return { x: r.left, y: r.top, w: r.width, h: r.height };
            }
            return { x: 0, y: 0, w: Math.max(1, window.innerWidth), h: Math.max(1, window.innerHeight) };
          },
          inkContext() {
            const c = document.getElementById('muyan-ink');
            if (!c) return null;
            if (c.width !== Math.max(1, Math.round(window.innerWidth)) ||
                c.height !== Math.max(1, Math.round(window.innerHeight))) {
              c.width = Math.max(1, Math.round(window.innerWidth));
              c.height = Math.max(1, Math.round(window.innerHeight));
            }
            return c.getContext('2d');
          },
          setWhiteCanvas(on, broadcast) {
            this.whiteCanvas = !!on;
            document.documentElement.classList.toggle('muyan-whitecanvas', !!on);
            this.redrawInk();
            if (broadcast && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.whiteCanvas) {
              window.webkit.messageHandlers.whiteCanvas.postMessage({ on: this.whiteCanvas });
            }
          },
          setInk(on) {
            this.inkMode = !!on;
            document.documentElement.classList.toggle('muyan-ink-on', !!on);
            if (on) {
              this.inkContext();
              if (!this.inkBound) {
                this.inkBound = true;
                const c = document.getElementById('muyan-ink');
                const pt = (ev) => {
                  const fr = this.inkFrame();
                  return [ (ev.clientX - fr.x) / fr.w, (ev.clientY - fr.y) / fr.h ];
                };
                c.addEventListener('mousedown', (ev) => {
                  if (!this.inkMode) return;
                  ev.preventDefault();
                  this.inkDown = true;
                  this.inkLast = pt(ev);
                  this.inkCurrent = { color: this.inkColor, width: this.inkWidth, brush: this.inkBrush, segs: [] };
                  this.inkList().push(this.inkCurrent);
                });
                c.addEventListener('mousemove', (ev) => {
                  if (!this.inkMode || !this.inkDown || !this.inkLast || !this.inkCurrent) return;
                  const p = pt(ev);
                  const seg = [this.inkLast[0], this.inkLast[1], p[0], p[1]];
                  this.inkCurrent.segs.push(seg);
                  this.drawInk(seg[0], seg[1], seg[2], seg[3], this.inkCurrent.color, this.inkCurrent.width, this.inkCurrent.brush);
                  if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.ink) {
                    window.webkit.messageHandlers.ink.postMessage({
                      x0: seg[0], y0: seg[1], x1: seg[2], y1: seg[3],
                      color: this.inkCurrent.color, width: this.inkCurrent.width, brush: this.inkCurrent.brush
                    });
                  }
                  this.inkLast = p;
                });
                const up = () => {
                  let changed = false;
                  if (this.inkCurrent && this.inkCurrent.segs.length === 0) {
                    const list = this.inkList();
                    const i = list.lastIndexOf(this.inkCurrent);
                    if (i >= 0) list.splice(i, 1);
                  } else if (this.inkCurrent) {
                    changed = true;
                  }
                  this.inkDown = false;
                  this.inkLast = null;
                  this.inkCurrent = null;
                  if (changed) {
                    this.inkRedoBySlide[this.inkKey()] = [];
                    this.notifyInkChanged();
                  }
                };
                c.addEventListener('mouseup', up);
                c.addEventListener('mouseleave', up);
              }
            }
          },
          drawInk(x0, y0, x1, y1, color, width, brush) {
            const ctx = this.inkContext();
            if (!ctx) return;
            const fr = this.inkFrame();
            const hi = brush === 'highlighter';
            ctx.save();
            ctx.globalAlpha = hi ? 0.35 : 1;
            ctx.strokeStyle = color || '#ff3b30';
            ctx.lineWidth = hi ? Math.max(8, (width || 4) * 3) : (width || 4);
            ctx.lineCap = 'round';
            ctx.lineJoin = 'round';
            ctx.beginPath();
            ctx.moveTo(fr.x + x0 * fr.w, fr.y + y0 * fr.h);
            ctx.lineTo(fr.x + x1 * fr.w, fr.y + y1 * fr.h);
            ctx.stroke();
            ctx.restore();
          },
          redrawInk() {
            const ctx = this.inkContext();
            const c = document.getElementById('muyan-ink');
            if (!ctx || !c) return;
            ctx.clearRect(0, 0, c.width, c.height);
            for (const stroke of this.inkList()) {
              const segs = stroke.segs || stroke;
              const color = stroke.color || '#ff3b30';
              const width = stroke.width || 4;
              for (const seg of segs) {
                this.drawInk(seg[0], seg[1], seg[2], seg[3], color, width, stroke.brush || 'pen');
              }
            }
          },
          setInkStyle(color, width, brush) {
            if (color) this.inkColor = color;
            if (width) this.inkWidth = width;
            if (brush) this.inkBrush = brush;
          },
          undoInk(broadcast) {
            const list = this.inkList();
            if (!list.length) return;
            const popped = list.pop();
            const k = this.inkKey();
            if (!this.inkRedoBySlide[k]) this.inkRedoBySlide[k] = [];
            this.inkRedoBySlide[k].push(popped);
            this.redrawInk();
            if (broadcast && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.inkRedraw) {
              window.webkit.messageHandlers.inkRedraw.postMessage({ slide: this.currentFlat(), strokes: list, white: this.whiteCanvas });
            }
            if (broadcast) this.notifyInkChanged();
          },
          redoInk(broadcast) {
            const k = this.inkKey();
            const stack = this.inkRedoBySlide[k];
            if (!stack || !stack.length) return;
            const stroke = stack.pop();
            this.inkList().push(stroke);
            this.redrawInk();
            if (broadcast && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.inkRedraw) {
              window.webkit.messageHandlers.inkRedraw.postMessage({ slide: this.currentFlat(), strokes: this.inkList(), white: this.whiteCanvas });
            }
            if (broadcast) this.notifyInkChanged();
          },
          setInkStrokes(strokes) {
            this.inkBySlide[this.inkKey()] = Array.isArray(strokes) ? strokes : [];
            this.redrawInk();
          },
          setInkStrokesForSlide(slide, strokes, white) {
            this.inkBySlide['s' + slide + (white ? 'w' : '')] = Array.isArray(strokes) ? strokes : [];
            this.redrawInk();
          },
          onSlideChangedInk() {
            this.loadPDFPageImages();
            this.redrawInk();
            this.layoutPDFOverlays();
            if (!this.remoteNav && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.inkRedraw) {
              window.webkit.messageHandlers.inkRedraw.postMessage({ slide: this.currentFlat(), strokes: this.inkList(), white: this.whiteCanvas });
            }
          },
          clearPageInk(broadcast) {
            const k = this.inkKey();
            this.inkBySlide[k] = [];
            this.inkRedoBySlide[k] = [];
            this.inkCurrent = null;
            this.redrawInk();
            if (broadcast && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.inkRedraw) {
              window.webkit.messageHandlers.inkRedraw.postMessage({ slide: this.currentFlat(), strokes: [], white: this.whiteCanvas });
            }
            if (broadcast) this.notifyInkChanged();
          },
          clearInk(broadcast) {
            this.inkBySlide = {};
            this.inkRedoBySlide = {};
            this.inkCurrent = null;
            const ctx = this.inkContext();
            const c = document.getElementById('muyan-ink');
            if (ctx && c) ctx.clearRect(0, 0, c.width, c.height);
            if (broadcast && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.inkClear) {
              window.webkit.messageHandlers.inkClear.postMessage({});
            }
            if (broadcast) this.notifyInkChanged();
          },
          resetInkSilently() {
            this.inkBySlide = {};
            this.inkCurrent = null;
            const ctx = this.inkContext();
            const c = document.getElementById('muyan-ink');
            if (ctx && c) ctx.clearRect(0, 0, c.width, c.height);
          },
          setLaser(on) {
            this.laserOn = !!on;
            const el = document.getElementById('muyan-laser');
            if (!on && el) el.style.display = 'none';
            if (!on) this.drawLaserTrailAt(0, 0, false);
            if (on && !this.laserBound) {
              this.laserBound = true;
              document.addEventListener('mousemove', (ev) => {
                if (!this.laserOn) return;
                const r = document.documentElement.getBoundingClientRect();
                const x = (ev.clientX - r.left) / r.width;
                const y = (ev.clientY - r.top) / r.height;
                this.laserAt(x, y, true);
                if (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.laser) {
                  window.webkit.messageHandlers.laser.postMessage({ x: x, y: y, on: true });
                }
              });
              document.addEventListener('mouseleave', () => {
                this.laserAt(0, 0, false);
              });
            }
            if (!on && window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.laser) {
              window.webkit.messageHandlers.laser.postMessage({ x: 0, y: 0, on: false });
            }
          },
          laserAt(x, y, on) {
            const el = document.getElementById('muyan-laser');
            if (!el) return;
            el.style.display = on ? 'block' : 'none';
            if (on) {
              el.style.left = (x * 100) + '%';
              el.style.top = (y * 100) + '%';
            }
            this.drawLaserTrailAt(x, y, on);
          },
          drawLaserTrailAt(x, y, on) {
            const c = document.getElementById('muyan-laser-trail');
            if (!c) return;
            if (c.width !== Math.max(1, Math.round(window.innerWidth)) ||
                c.height !== Math.max(1, Math.round(window.innerHeight))) {
              c.width = Math.max(1, Math.round(window.innerWidth));
              c.height = Math.max(1, Math.round(window.innerHeight));
            }
            const ctx = c.getContext('2d');
            if (!ctx) return;
            if (!on) {
              this.laserTrail = [];
              ctx.clearRect(0, 0, c.width, c.height);
              return;
            }
            this.laserTrail.push([x, y]);
            if (this.laserTrail.length > 12) this.laserTrail.shift();
            ctx.clearRect(0, 0, c.width, c.height);
            const n = this.laserTrail.length;
            for (let i = 0; i < n; i++) {
              const p = this.laserTrail[i];
              const t = (i + 1) / n;
              ctx.beginPath();
              ctx.fillStyle = 'rgba(255,59,48,' + (t * 0.45).toFixed(3) + ')';
              ctx.arc(p[0] * c.width, p[1] * c.height, 1.5 + t * 4.5, 0, Math.PI * 2);
              ctx.fill();
            }
          },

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
                const m = this.flatToIndices(i);
                Reveal.slide(m.h, m.v, f || 0);
                const ind = Reveal.getIndices();
                this.current = [ind.h || 0, ind.v || 0];
              } catch (e) {}
            }
          },

          load(slides, config, jumpTo, demo) {
            this.arrowMode = (config && config.arrowMode) || 'standard';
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
            // Annotations are ephemeral (never written into the markdown):
            // a live re-render starts with clean canvases.
            this.inkBySlide = {};
            this.inkCurrent = null;
            try {
              const inkC = document.getElementById('muyan-ink');
              const inkCtx = inkC ? inkC.getContext('2d') : null;
              if (inkCtx) inkCtx.clearRect(0, 0, inkC.width, inkC.height);
            } catch (e) {}
            const theme = document.getElementById('sd-theme');
            if (theme) theme.remove();
            const t = (config && config.theme) ? String(config.theme) : 'black';
            const injectedThemeCSS = (config && config.__themeCSS) ? String(config.__themeCSS) : '';
            if (config) delete config.__themeCSS;
            if (injectedThemeCSS) {
              const st = document.createElement('style');
              st.id = 'sd-theme';
              st.textContent = injectedThemeCSS;
              document.head.appendChild(st);
            } else {
              const link = document.createElement('link');
              link.id = 'sd-theme';
              link.rel = 'stylesheet';
              link.href = 'theme/' + t + '.css';
              document.head.appendChild(link);
            }

            this.flatMap = [];
            let topSec = null;       // current horizontal slide OR wrapper stack
            let stackSec = null;     // wrapper once a vertical stack has begun
            let currentH = -1;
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
              if (s.vertical && topSec) {
                // Reveal vertical stacks wrap ALL children, including the
                // preceding horizontal slide: convert it into a wrapper.
                if (!stackSec) {
                  const wrapper = document.createElement('section');
                  deck.replaceChild(wrapper, topSec);
                  wrapper.appendChild(topSec);
                  stackSec = wrapper;
                  topSec = wrapper;
                }
                stackSec.appendChild(sec);
                const nested = stackSec.querySelectorAll(':scope > section');
                this.flatMap.push({ h: currentH, v: nested.length - 1 });
              } else {
                deck.appendChild(sec);
                topSec = sec;
                stackSec = null;
                currentH += 1;
                this.flatMap.push({ h: currentH, v: 0 });
              }
            }
            this.total = slides.length;

            // Mermaid: fenced ```mermaid blocks become .mermaid divs, then
            // rendered locally (no CDN). Pick a mermaid theme close to the
            // deck's Reveal theme.
            const darkThemes = ['black', 'league', 'night', 'blood', 'moon',
                                'dracula', 'simple', 'beige', 'uncover'];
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

            const plugins = [ RevealHighlight, RevealNotes, RevealZoom, RevealMath.KaTeX ];
            if (typeof RevealSearch !== 'undefined') plugins.push(RevealSearch);
            const cfg = Object.assign({
              embedded: false,
              plugins: plugins
            }, { controls: false, hash: false, progress: true, showHiddenSlides: true }, Muyan.defaults(), config || {});
            try {
              document.documentElement.style.setProperty('--muyan-slide-w', (cfg.width || 1280) + 'px');
              document.documentElement.style.setProperty('--muyan-slide-h', (cfg.height || 720) + 'px');
            } catch (e) {}
            cfg.showHiddenSlides = true;
            const hlTheme = (config && (config.codeTheme === 'zenburn' || config.codeTheme === 'monokai')) ? config.codeTheme : 'monokai';
            const hlLink = document.getElementById('hljs-theme');
            if (hlLink && hlLink.getAttribute('href') !== 'plugin/highlight/' + hlTheme + '.css') {
              hlLink.setAttribute('href', 'plugin/highlight/' + hlTheme + '.css');
            }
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
              try { this.applyGradientBackgrounds(); } catch (e) {}
              // Listener first: the initial Reveal.slide below must be seen.
              const postFragmentState = () => {
                const ind = Reveal.getIndices();
                if (window.webkit && window.webkit.messageHandlers &&
                    window.webkit.messageHandlers.fragmentchanged) {
                  window.webkit.messageHandlers.fragmentchanged.postMessage({ h: window.Muyan.flatIndex(ind.h || 0, ind.v || 0), f: (ind.f == null ? -1 : ind.f) });
                }
              };
              // Reveal 4.3 has no single "fragmentschanged" event; mirror both.
              Reveal.on('fragmentshown', postFragmentState);
              Reveal.on('fragmenthidden', postFragmentState);
              const paginateDefault = !(config && config.__paginateDefault === false);
              const syncPaginate = (slide) => {
                try {
                  const sn = document.querySelector('.reveal .slide-number');
                  if (!sn) return;
                  const sec = slide || Reveal.getCurrentSlide();
                  const attr = sec ? sec.getAttribute('data-paginate') : null;
                  const show = attr === 'true' ? true : (attr === 'false' ? false : paginateDefault);
                  sn.style.display = show ? '' : 'none';
                } catch (e) {}
              };
              Reveal.on('slidechanged', (event) => {
                syncPaginate(event.currentSlide);
                try { window.Muyan.applyGradientBackgrounds(); } catch (e) {}
                this.current = [event.indexh, event.indexv || 0];
                const flatH = window.Muyan.flatIndex(event.indexh, event.indexv || 0);
                if (window.webkit && window.webkit.messageHandlers &&
                    window.webkit.messageHandlers.slidechanged) {
                  window.webkit.messageHandlers.slidechanged.postMessage({
                    h: flatH, v: event.indexv || 0, total: slides.length
                  });
                  if (window.webkit.messageHandlers.probe) {
                    window.webkit.messageHandlers.probe.postMessage({ ev: 'slide', h: event.indexh });
                  }
                }
                window.Muyan.onSlideChangedInk();
              });
              // Hidden slides stay in the DOM (so editing preview keeps a
              // stable deck index mapping); navigation skips them unless
              // editing preview is active.
              try {
                if (!window.Muyan._hiddenWrapped) {
                  window.Muyan._hiddenWrapped = true;
                  const rawNext = Reveal.next.bind(Reveal);
                  const rawPrev = Reveal.prev.bind(Reveal);
                  const rawLeft = Reveal.left.bind(Reveal);
                  const rawRight = Reveal.right.bind(Reveal);
                  const rawUp = Reveal.up.bind(Reveal);
                  const rawDown = Reveal.down.bind(Reveal);
                  const rawSlide = Reveal.slide.bind(Reveal);
                  const inEdit = () => document.documentElement.classList.contains('muyan-edit-preview');
                  const curHidden = () => { const s = Reveal.getCurrentSlide(); return !!(s && s.getAttribute('data-visibility') === 'hidden'); };
                  const skipHidden = (dir) => {
                    const max = Math.max(2, (window.Muyan.total || 1) + 2);
                    for (let k = 0; k < max && curHidden(); k++) {
                      const before = Reveal.getIndices();
                      if (dir > 0) rawNext({ skipFragments: true }); else rawPrev({ skipFragments: true });
                      const after = Reveal.getIndices();
                      if ((after.h || 0) === (before.h || 0) && (after.v || 0) === (before.v || 0)) break;
                    }
                  };
                  Reveal.next = function(o){ rawNext(o); if (!inEdit() && curHidden()) skipHidden(1); };
                  Reveal.prev = function(o){ rawPrev(o); if (!inEdit() && curHidden()) skipHidden(-1); };
                  Reveal.left = function(o){ rawLeft(o); if (!inEdit() && curHidden()) skipHidden(-1); };
                  Reveal.right = function(o){ rawRight(o); if (!inEdit() && curHidden()) skipHidden(1); };
                  Reveal.up = function(o){ rawUp(o); if (!inEdit() && curHidden()) skipHidden(-1); };
                  Reveal.down = function(o){ rawDown(o); if (!inEdit() && curHidden()) skipHidden(1); };
                  Reveal.slide = function(h, v, f){
                    rawSlide(h, v, f);
                    if (!inEdit() && curHidden()) { skipHidden(1); if (curHidden()) skipHidden(-1); }
                  };
                }
              } catch (e) {}
              // Split arrow mode + overview text filter.
              try {
                if (!window.Muyan._extraKeysWrapped) {
                  window.Muyan._extraKeysWrapped = true;
                  const zh = (navigator.language || 'zh').toLowerCase().indexOf('zh') === 0;
                  const applyFilter = (q) => {
                    const secs = Array.prototype.slice.call(document.querySelectorAll('#slides > section'));
                    secs.forEach(function(sec){
                      const ok = !q || (sec.textContent || '').toLowerCase().indexOf(q) >= 0;
                      sec.style.visibility = ok ? '' : 'hidden';
                      sec.style.opacity = ok ? '' : '0.05';
                    });
                    let lbl = document.getElementById('muyan-overview-query');
                    if (!q) { if (lbl) lbl.remove(); return; }
                    if (!lbl) {
                      lbl = document.createElement('div');
                      lbl.id = 'muyan-overview-query';
                      lbl.style.cssText = 'position:fixed;left:50%;top:14px;transform:translateX(-50%);z-index:100001;padding:8px 14px;border-radius:8px;background:rgba(20,20,20,.85);color:#fff;font:13px -apple-system,system-ui,sans-serif;';
                      document.body.appendChild(lbl);
                    }
                    lbl.textContent = (zh ? '总览筛选：' : 'Overview filter: ') + q + (zh ? '（Esc 清除）' : ' (Esc clears)');
                  };
                  window.Muyan._ovQuery = '';
                  window.Muyan._applyOverviewFilter = applyFilter;
                  Reveal.on('overviewhidden', function(){ window.Muyan._ovQuery = ''; try { applyFilter(''); } catch(e){} });
                  document.addEventListener('keydown', function(e){
                    try {
                      const el = document.activeElement;
                      if (el && (el.tagName === 'INPUT' || el.tagName === 'TEXTAREA' || el.isContentEditable)) return;
                      if (document.documentElement.classList.contains('muyan-edit-preview')) return;
                      if (Reveal.isOverview && Reveal.isOverview()) {
                        if (e.key === 'Escape' && window.Muyan._ovQuery) { window.Muyan._ovQuery = ''; applyFilter(''); e.preventDefault(); e.stopPropagation(); return; }
                        if (e.key === 'Backspace' && window.Muyan._ovQuery) { window.Muyan._ovQuery = window.Muyan._ovQuery.slice(0,-1); applyFilter(window.Muyan._ovQuery); e.preventDefault(); e.stopPropagation(); return; }
                        if (e.key && e.key.length === 1 && e.key !== ' ' && !e.ctrlKey && !e.metaKey && !e.altKey) {
                          window.Muyan._ovQuery = (window.Muyan._ovQuery || '') + e.key.toLowerCase();
                          applyFilter(window.Muyan._ovQuery);
                          e.preventDefault(); e.stopPropagation(); return;
                        }
                        return;
                      }
                      if (window.Muyan.arrowMode === 'split') {
                        if (e.keyCode === 37) { if (Reveal.availableFragments().prev) Reveal.prev(); e.preventDefault(); e.stopPropagation(); }
                        else if (e.keyCode === 39) { if (Reveal.availableFragments().next) Reveal.next(); e.preventDefault(); e.stopPropagation(); }
                        else if (e.keyCode === 38) { Reveal.prev({ skipFragments: true }); e.preventDefault(); e.stopPropagation(); }
                        else if (e.keyCode === 40) { Reveal.next({ skipFragments: true }); e.preventDefault(); e.stopPropagation(); }
                      }
                    } catch (err) {}
                  }, true);
                }
              } catch (e) {}
              const target = (this.jumpTo != null) ? this.jumpTo : this.current[0];
              this.jumpTo = null;
              if (target != null && target < slides.length) {
                const tm = window.Muyan.flatToIndices(target);
                Reveal.slide(tm.h, tm.v);
              }
              const ind = Reveal.getIndices();
              this.current = [ind.h || 0, ind.v || 0];
              try { Reveal.configure({ transition: this._restoreTransition || 'slide' }); } catch (e) {}
              requestAnimationFrame(() => {
                try { window.Muyan.applyGradientBackgrounds(); } catch (e) {}
                try { window.Muyan.applyAutoScaling(config && (config.autoScaling === true || config.autoScaling === 'true')); } catch (e) {}
                try { window.Muyan.fitHeadings(); } catch (e) {}
                try { const sn = document.querySelector('.reveal .slide-number'); const sec = Reveal.getCurrentSlide(); if (sn && sec) { const a = sec.getAttribute('data-paginate'); const pd = !(config && config.__paginateDefault === false); const show = a === 'true' ? true : (a === 'false' ? false : pd); sn.style.display = show ? '' : 'none'; } } catch (e) {}
                deck.style.visibility = 'visible';
                window.Muyan.layoutPDFOverlays();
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
        var config: [String: EncodableAny] = [:]
        if let data = defaultConfigJSON.data(using: .utf8),
           let defaults = try? JSONDecoder().decode([String: AnyValue].self, from: data) {
            config = defaults
        }
        for (k, v) in deck.config { config[k] = v }
        // If a page opts into pagination locally while the deck numbers are off,
        // enable Reveal's slide-number element and let syncPaginate show it only
        // on pages that asked for it.
        let hasLocalPaginateOn = deck.slides.contains { $0.meta["data-paginate"] == "true" }
        var globalNumberOn = false
        if let b = config["slideNumber"]?.value as? Bool { globalNumberOn = b }
        else if let s = config["slideNumber"]?.value as? String { globalNumberOn = !s.isEmpty && s.lowercased() != "false" }
        if hasLocalPaginateOn && !globalNumberOn {
            config["slideNumber"] = AnyValue("c/t")
            config["__paginateDefault"] = AnyValue(false)
        }
        if UserDefaults.standard.bool(forKey: "muyan.crossfade"),
           let fade = MarkdownPipeline.toEncodable(["transition": "fade"])["transition"] {
            config["transition"] = fade
        }
        if let themeID = config["theme"]?.value as? String,
           DeckTemplates.themeNeedsResolution(id: themeID),
           let resolved = DeckTemplates.resolvedThemeCSS(id: themeID) {
            config["__themeCSS"] = MarkdownPipeline.toEncodable(["css": resolved])["css"]
        }
        guard let slidesJSON = try? JSONEncoder().encode(deck.slides),
              let configJSON = try? JSONEncoder().encode(config) else {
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

    static func navStateJS() -> String {
        """
        (function(){
          try {
            var r = Reveal.availableRoutes();
            var f = Reveal.availableFragments();
            var i = Reveal.getIndices();
            var cur = Reveal.getCurrentSlide();
            var frags = cur ? Array.prototype.slice.call(cur.querySelectorAll('.fragment:not(.disabled)')) : [];
            var shown = cur ? Array.prototype.slice.call(cur.querySelectorAll('.fragment:not(.disabled).visible')) : [];
            function fragKey(el, i) {
              var raw = el.getAttribute('data-fragment-index');
              return raw !== null ? ('x' + parseFloat(raw)) : ('a' + i);
            }
            function fragSteps(list) {
              var groups = list.map(function(el, i){
                var raw = el.getAttribute('data-fragment-index');
                return { key: fragKey(el, i), num: raw !== null ? parseFloat(raw) : null, i: i };
              });
              groups.sort(function(a, b){
                if (a.num !== null && b.num !== null && a.num !== b.num) return a.num - b.num;
                if (a.num !== null && b.num === null) return -1;
                if (a.num === null && b.num !== null) return 1;
                return a.i - b.i;
              });
              var map = {}, step = 0;
              groups.forEach(function(g){ if (map[g.key] === undefined) { step += 1; map[g.key] = step; } });
              return { map: map, total: step };
            }
            var stepInfo = fragSteps(frags);
            var visibleSteps = 0;
            shown.forEach(function(el){
              var raw = el.getAttribute('data-fragment-index');
              var key = raw !== null ? ('x' + parseFloat(raw)) : ('a' + frags.indexOf(el));
              if (stepInfo.map[key] && stepInfo.map[key] > visibleSteps) visibleSteps = stepInfo.map[key];
            });
            var hs = Reveal.getHorizontalSlides();
            var hasV = false;
            hs.forEach(function(x){ if (x.querySelectorAll(':scope > section').length > 0) hasV = true; });
            var vIdx = i.v || 0;
            var vTot = 1;
            if (cur && cur.parentElement && cur.parentElement.classList && cur.parentElement.classList.contains('slides')) {
              vIdx = 0; vTot = 1;
            } else if (cur && cur.parentElement) {
              var sib = Array.prototype.filter.call(cur.parentElement.children, function(e){ return e.tagName === 'SECTION'; });
              vIdx = Math.max(0, sib.indexOf(cur));
              vTot = Math.max(1, sib.length);
            }
            var flat = (window.Muyan && window.Muyan.currentFlat) ? window.Muyan.currentFlat() : (i.h || 0);
            var topSections = Array.prototype.slice.call(document.querySelectorAll('#slides > section'));
            var countedTop = topSections.filter(function(sec){
              var vis = sec.getAttribute('data-visibility');
              return vis !== 'hidden' && vis !== 'uncounted';
            });
            var curTop = cur;
            if (cur && cur.parentElement && cur.parentElement.id !== 'slides') curTop = cur.parentElement;
            var hDispIdx = countedTop.indexOf(curTop);
            var hDispTotal = Math.max(1, countedTop.length);
            return JSON.stringify({
              flat: flat, h: i.h || 0, hTotal: hs.length,
              hDisp: hDispIdx >= 0 ? hDispIdx : 0, hDispTotal: hDispTotal,
              v: vIdx, vTotal: vTot, hasVertical: hasV,
              left: !!r.left, right: !!r.right, up: !!r.up, down: !!r.down,
              prevFragment: !!f.prev, nextFragment: !!f.next,
              fragmentVisible: visibleSteps, fragmentTotal: stepInfo.total
            });
          } catch (e) { return '{}'; }
        })()
        """
    }
}
