import AppKit
import Foundation
import WebKit

/// WKWebView hosting the Reveal.js deck. Loads the template once, then
/// pushes re-renders through `Muyan.load` (current index preserved).
final class PreviewWebView: WKWebView, WKNavigationDelegate {
    private var pageReady = false
    private var pendingDeck: (deck: MarkdownDeck, jumpTo: Int?, demo: Bool)?
    private var configured = false

    convenience init() {
        self.init(frame: .zero, configuration: WKWebViewConfiguration())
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
        loadFileURL(staged.template, allowingReadAccessTo: staged.dir)
    }

    /// Push a freshly parsed deck; keeps the current slide index.
    func push(deck: MarkdownDeck, jumpTo: Int? = nil, demo: Bool = false) {
        if pageReady {
            evaluateJavaScript(RevealJSBridge.loadCall(deck: deck, jumpTo: jumpTo, demo: demo)) { [weak self] _, err in
                if let err { NSLog("Muyan: push JS error: \(err)") }
                _ = self
            }
        } else {
            pendingDeck = (deck, jumpTo, demo)
        }
    }

    /// Move the deck to a slide without re-rendering (cursor-follow sync).
    func goToSlide(_ index: Int) {
        evaluateJavaScript(RevealJSBridge.gotoCall(index), completionHandler: nil)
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

    func webView(_ webview: WKWebView, didFinish navigation: WKNavigation!) {
        pageReady = true
        if let pending = pendingDeck {
            pendingDeck = nil
            push(deck: pending.deck, jumpTo: pending.jumpTo, demo: pending.demo)
        }
    }
}
