import AppKit
import Foundation
import PDFKit

/// Turns a PDF into a Reveal deck of image slides (one page per slide).
/// Text/vector fidelity is preserved as high-resolution bitmaps; the PDF
/// file itself is never modified. P0 keeps the rendered pages in memory.
final class PDFDeck {
    struct OutlineEntry: Equatable {
        let title: String
        let pageIndex: Int
        let level: Int
    }

    struct SearchHit: Equatable {
        let pageIndex: Int
        let snippet: String
        let range: NSRange
        let isOCR: Bool
    }

    struct LinkInfo {
        let x: Double
        let y: Double
        let w: Double
        let h: Double
        let kind: String   // "page" | "url"
        let target: String
    }

    let url: URL
    let pageCount: Int
    /// Per-page notes loaded from / saved to `<pdf>.muyan-notes.json`.
    var notesByPage: [String: String] = [:]
    /// Bookmark / table-of-contents entries read from PDFKit's outline.
    let outlineEntries: [OutlineEntry]
    /// OCR text per page (keyed by string index), loaded from `<pdf>.muyan-ocr.json`.
    var ocrTextsByPage: [String: String] = [:]

    private let config: [String: EncodableAny]
    private let pageHTML: [String]
    private let pdfDocument: PDFDocument
    private var thumbnailCache: [Int: NSImage] = [:]
    private var pageTexts: [String]?
    private var embeddedNotesCache: [Int: String] = [:]

    /// Lazily renders a small navigator thumbnail (long edge 360px); avoids
    /// touching every page up front for very long PDFs.
    func pageImage(at index: Int) -> NSImage? {
        if let cached = thumbnailCache[index] { return cached }
        guard let page = pdfDocument.page(at: index) else { return nil }
        let box = page.bounds(for: .mediaBox)
        let w = max(1, box.width), h = max(1, box.height)
        let scale = 360 / max(w, h)
        let size = CGSize(width: max(1, (w * scale).rounded()), height: max(1, (h * scale).rounded()))
        let image = page.thumbnail(of: size, for: .mediaBox)
        thumbnailCache[index] = image
        return image
    }

    /// Built on demand so edited notes show up immediately in the HUD and
    /// next-slide preview without re-rendering the page bitmaps.
    var deck: MarkdownDeck {
        let slides = pageHTML.enumerated().map { index, html in
            let note = notesByPage["\(index)"] ?? ""
            return Slide(html: html, notes: note.isEmpty ? [] : [note])
        }
        return MarkdownDeck(config: config, slides: slides)
    }

    /// - Parameters:
    ///   - url: PDF file to open.
    ///   - maxDimension: Longest edge of each rendered page bitmap in pixels.
    init?(url: URL, maxDimension: CGFloat? = nil) {
        guard let pdf = PDFDocument(url: url), pdf.pageCount > 0 else { return nil }
        self.url = url
        self.pageCount = pdf.pageCount
        // Memory optimization: adaptive page bitmap resolution for long PDFs.
        let effectiveDimension: CGFloat = maxDimension ?? (pdf.pageCount > 150 ? 1000 : (pdf.pageCount > 60 ? 1200 : 1600))

        // Base config for a borderless image stage (no Reveal padding/margins).
        let base = MarkdownPipeline.render(text: """
        ---
        width: 1280
        height: 720
        margin: 0
        center: false
        transition: none
        backgroundTransition: none
        theme: black
        progress: true
        slideNumber: false
        ---
        """)
        self.config = base.config

        var pages: [String] = []
        pages.reserveCapacity(pdf.pageCount)
        for index in 0..<pdf.pageCount {
            guard let page = pdf.page(at: index) else {
                pages.append("<div class=\"pdf-slide\"></div>")
                continue
            }
            let box = page.bounds(for: .mediaBox)
            let w = max(1, box.width)
            let h = max(1, box.height)
            // The big page bitmap is rendered on demand by PDFSchemeHandler
            // (muyan-pdf://) and loaded lazily by Reveal via data-src.
            var comps = URLComponents()
            comps.scheme = "muyan-pdf"
            comps.host = "page"
            comps.path = "/\(index)"
            comps.queryItems = [
                URLQueryItem(name: "file", value: url.path),
                URLQueryItem(name: "w", value: "\(Int(effectiveDimension))"),
            ]
            let src = (comps.string ?? "").replacingOccurrences(of: "&", with: "&amp;")
            let hdDimension = min(4096, max(2000, effectiveDimension * 2))
            var compsHD = comps
            compsHD.queryItems = [
                URLQueryItem(name: "file", value: url.path),
                URLQueryItem(name: "w", value: "\(Int(hdDimension))"),
            ]
            let srcHD = (compsHD.string ?? "").replacingOccurrences(of: "&", with: "&amp;")
            let alt = "PDF page \(index + 1)"
            let links = PDFDeck.links(forPage: page, pageIndex: index, pdf: pdf)
            var linkAttr = ""
            if !links.isEmpty,
               let data = try? JSONSerialization.data(withJSONObject: links.map { d -> [String: Any] in
                   ["x": d.x, "y": d.y, "w": d.w, "h": d.h, "kind": d.kind, "target": d.target]
               }),
               let json = String(data: data, encoding: .utf8) {
                let escaped = json.replacingOccurrences(of: "&", with: "&amp;")
                    .replacingOccurrences(of: "\"", with: "&quot;")
                    .replacingOccurrences(of: "<", with: "&lt;")
                    .replacingOccurrences(of: ">", with: "&gt;")
                linkAttr = " data-links=\"\(escaped)\""
            }
            pages.append("<div class=\"pdf-slide\"\(linkAttr)><div class=\"pdf-zoom-layer\"><img data-muyan-src=\"\(src)\" data-muyan-hd=\"\(srcHD)\" alt=\"\(alt)\"></div></div>")
        }
        self.pageHTML = pages
        self.pdfDocument = pdf
        self.outlineEntries = PDFDeck.readOutline(pdf)
    }

    /// Case-insensitive full-text search across PDF pages (scanned pages with no
    /// text layer return no hits).
    func search(_ query: String, limit: Int = 100) -> [SearchHit] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        if pageTexts == nil {
            var texts: [String] = []
            texts.reserveCapacity(pdfDocument.pageCount)
            for i in 0..<pdfDocument.pageCount {
                texts.append(pdfDocument.page(at: i)?.string ?? "")
            }
            pageTexts = texts
        }
        var hits: [SearchHit] = []
        let texts = pageTexts ?? []
        for pageIndex in 0..<texts.count {
            let pageString = texts[pageIndex]
            let ocrText = pageString.isEmpty ? (ocrTextsByPage["\(pageIndex)"] ?? "") : ""
            let text = pageString.isEmpty ? ocrText : pageString
            guard !text.isEmpty else { continue }
            let usedOCR = pageString.isEmpty
            let ns = text as NSString
            var remaining = NSRange(location: 0, length: ns.length)
            while remaining.length > 0 {
                let r = ns.range(of: q, options: [.caseInsensitive], range: remaining)
                if r.location == NSNotFound { break }
                let start = max(0, r.location - 24)
                let end = min(ns.length, r.location + r.length + 34)
                var snippet = ns.substring(with: NSRange(location: start, length: end - start))
                snippet = snippet.replacingOccurrences(of: "\n", with: " ")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                hits.append(SearchHit(pageIndex: pageIndex, snippet: snippet,
                                      range: usedOCR ? NSRange(location: NSNotFound, length: 0) : r,
                                      isOCR: usedOCR))
                if hits.count >= limit { return hits }
                let next = r.location + r.length
                if next >= ns.length { break }
                remaining = NSRange(location: next, length: ns.length - next)
            }
        }
        return hits
    }

    /// Page indices with no extractable text layer (candidates for OCR).
    func pagesNeedingOCR() -> [Int] {
        if pageTexts == nil {
            var texts: [String] = []
            texts.reserveCapacity(pdfDocument.pageCount)
            for i in 0..<pdfDocument.pageCount {
                texts.append(pdfDocument.page(at: i)?.string ?? "")
            }
            pageTexts = texts
        }
        var out: [Int] = []
        for (i, t) in (pageTexts ?? []).enumerated() where t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            out.append(i)
        }
        return out
    }

    func setOCRText(_ text: String, pageIndex: Int) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ocrTextsByPage.removeValue(forKey: "\(pageIndex)")
        } else {
            ocrTextsByPage["\(pageIndex)"] = text
        }
    }

    /// Embedded `/Text` sticky-note annotations on a page (read-only).
    func embeddedNotes(at pageIndex: Int) -> String {
        if let cached = embeddedNotesCache[pageIndex] { return cached }
        guard let page = pdfDocument.page(at: pageIndex) else { return "" }
        var parts: [String] = []
        for note in page.annotations {
            let type = (note.type ?? "").lowercased()
            guard type == "text" else { continue }
            let text = (note.contents ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { parts.append(text) }
        }
        let joined = parts.joined(separator: "\n\n")
        embeddedNotesCache[pageIndex] = joined
        return joined
    }

    /// Parse link annotations into normalized page rectangles (top-left origin).
    private static func links(forPage page: PDFPage, pageIndex: Int, pdf: PDFDocument) -> [LinkInfo] {
        let box = page.bounds(for: .mediaBox)
        guard box.width > 0, box.height > 0 else { return [] }
        var out: [LinkInfo] = []
        for ann in page.annotations {
            var kind = ""
            var target = ""
            if let goto = ann.action as? PDFActionGoTo, let destPage = goto.destination.page {
                let idx = pdf.index(for: destPage)
                if idx != NSNotFound { kind = "page"; target = String(idx) }
            } else if let linkAnn = ann as? PDFAnnotationLink, let destPage = linkAnn.destination?.page {
                let idx = pdf.index(for: destPage)
                if idx != NSNotFound { kind = "page"; target = String(idx) }
            } else if let urlAction = ann.action as? PDFActionURL, let url = urlAction.url {
                kind = "url"; target = url.absoluteString
            } else if let url = ann.url {
                kind = "url"; target = url.absoluteString
            }
            guard !kind.isEmpty else { continue }
            let b = ann.bounds
            let x = Double((b.minX - box.minX) / box.width)
            let w = Double(b.width / box.width)
            let y = Double(1 - (b.maxY - box.minY) / box.height)
            let h = Double(b.height / box.height)
            guard w > 0.001, h > 0.001, x > -0.05, x < 1.05, y > -0.05, y < 1.05 else { continue }
            out.append(LinkInfo(x: max(0, x), y: max(0, y), w: min(1, w), h: min(1, h), kind: kind, target: target))
        }
        // Internal page links first so keyboard/mouse targeting is deterministic.
        return out.filter { $0.kind == "page" } + out.filter { $0.kind != "page" }
    }

    /// Convert a search hit's text range to normalized highlight rectangles.
    func highlightRects(forPage pageIndex: Int, range: NSRange) -> [CGRect] {
        guard let page = pdfDocument.page(at: pageIndex),
              let selection = page.selection(for: range) else { return [] }
        let box = page.bounds(for: .mediaBox)
        guard box.width > 0, box.height > 0 else { return [] }
        var out: [CGRect] = []
        for line in selection.selectionsByLine() {
            let b = line.bounds(for: page)
            guard b.width > 0, b.height > 0 else { continue }
            let x = (b.minX - box.minX) / box.width
            let w = b.width / box.width
            let y = 1 - ((b.maxY - box.minY) / box.height)
            let h = b.height / box.height
            out.append(CGRect(x: x, y: y, width: w, height: h))
        }
        return out
    }

    /// Flatten PDFKit bookmarks into ordered page targets.
    private static func readOutline(_ pdf: PDFDocument) -> [OutlineEntry] {
        var out: [OutlineEntry] = []
        func walk(_ node: PDFOutline?, level: Int) {
            guard let node else { return }
            let count = node.numberOfChildren
            for i in 0..<count {
                guard let child = node.child(at: i) else { continue }
                let label = (child.label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if !label.isEmpty, let page = child.destination?.page {
                    let idx = pdf.index(for: page)
                    if idx != NSNotFound {
                        out.append(OutlineEntry(title: label, pageIndex: idx, level: level))
                    }
                }
                walk(child, level: level + 1)
            }
        }
        walk(pdf.outlineRoot, level: 0)
        return out
    }
}
