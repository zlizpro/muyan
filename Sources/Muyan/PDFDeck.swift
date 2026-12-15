import AppKit
import Foundation
import PDFKit

/// Turns a PDF into a Reveal deck of image slides (one page per slide).
/// Text/vector fidelity is preserved as high-resolution bitmaps; the PDF
/// file itself is never modified. P0 keeps the rendered pages in memory.
final class PDFDeck {
    let url: URL
    let pageCount: Int
    let deck: MarkdownDeck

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

        var slides: [Slide] = []
        slides.reserveCapacity(pdf.pageCount)
        for index in 0..<pdf.pageCount {
            guard let page = pdf.page(at: index) else {
                slides.append(Slide(html: "<div class=\"pdf-slide\"></div>"))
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
            slides.append(Slide(html: html))
        }
        self.deck = MarkdownDeck(config: base.config, slides: slides)
    }
}
