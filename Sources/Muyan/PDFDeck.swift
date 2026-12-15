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

    let url: URL
    let pageCount: Int
    /// Per-page notes loaded from / saved to `<pdf>.muyan-notes.json`.
    var notesByPage: [String: String] = [:]
    /// Bookmark / table-of-contents entries read from PDFKit's outline.
    let outlineEntries: [OutlineEntry]

    private let config: [String: EncodableAny]
    private let pageHTML: [String]
    private let pageImages: [NSImage?]

    func pageImage(at index: Int) -> NSImage? {
        guard pageImages.indices.contains(index) else { return nil }
        return pageImages[index]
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
    init?(url: URL, maxDimension: CGFloat = 1600) {
        guard let pdf = PDFDocument(url: url), pdf.pageCount > 0 else { return nil }
        self.url = url
        self.pageCount = pdf.pageCount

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
        var images: [NSImage?] = []
        pages.reserveCapacity(pdf.pageCount)
        images.reserveCapacity(pdf.pageCount)
        for index in 0..<pdf.pageCount {
            guard let page = pdf.page(at: index) else {
                pages.append("<div class=\"pdf-slide\"></div>")
                images.append(nil)
                continue
            }
            let box = page.bounds(for: .mediaBox)
            let w = max(1, box.width)
            let h = max(1, box.height)
            let scale = maxDimension / max(w, h)
            let size = CGSize(width: max(1, (w * scale).rounded()),
                              height: max(1, (h * scale).rounded()))
            let image = page.thumbnail(of: size, for: .mediaBox)
            var dataURI = ""
            if let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let png = rep.representation(using: .png, properties: [:]) {
                dataURI = "data:image/png;base64," + png.base64EncodedString()
            }
            let alt = "PDF page \(index + 1)"
            let html = dataURI.isEmpty
                ? "<div class=\"pdf-slide\"></div>"
                : "<div class=\"pdf-slide\"><img src=\"\(dataURI)\" alt=\"\(alt)\"></div>"
            pages.append(html)
            // Small navigator thumbnail (long edge 360px).
            let tw = max(1, (w * (360 / max(w, h))).rounded())
            let th = max(1, (h * (360 / max(w, h))).rounded())
            images.append(page.thumbnail(of: CGSize(width: tw, height: th), for: .mediaBox))
        }
        self.pageHTML = pages
        self.pageImages = images
        self.outlineEntries = PDFDeck.readOutline(pdf)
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
