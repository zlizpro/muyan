import AppKit
import CoreGraphics
import Foundation
import PDFKit

/// Flattens幕演 ink strokes onto a copy of a PDF (vector source page preserved)
/// so the exported PDF shows the presenter's annotations in any viewer.
enum PDFInkExporter {
    static func export(pdfURL: URL, inkJSON: String?, to destination: URL, includeWhiteCanvas: Bool = false) -> Bool {
        guard let doc = PDFDocument(url: pdfURL) else { return false }
        var strokesBySlide: [Int: [[String: Any]]] = [:]
        var whiteStrokesBySlide: [Int: [[String: Any]]] = [:]
        if let inkJSON, let data = inkJSON.data(using: .utf8),
           let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            for (k, v) in raw {
                guard let arr = v as? [[String: Any]], !arr.isEmpty else { continue }
                if k.hasPrefix("s") && k.hasSuffix("w"),
                   let idx = Int(k.dropFirst().dropLast()) {
                    whiteStrokesBySlide[idx] = arr
                } else if k.hasPrefix("s"), let idx = Int(k.dropFirst()) {
                    strokesBySlide[idx] = arr
                }
            }
        }

        try? FileManager.default.removeItem(at: destination)
        if strokesBySlide.isEmpty && (!includeWhiteCanvas || whiteStrokesBySlide.isEmpty) {
            return (try? FileManager.default.copyItem(at: pdfURL, to: destination)) != nil
        }

        guard let cgDoc = CGPDFDocument(pdfURL as CFURL),
              let consumer = CGDataConsumer(url: destination as CFURL) else { return false }
        var firstBox = doc.page(at: 0)?.bounds(for: .mediaBox) ?? CGRect(x: 0, y: 0, width: 1280, height: 720)
        guard let ctx = CGContext(consumer: consumer, mediaBox: &firstBox, nil) else { return false }

        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i), let cgPage = cgDoc.page(at: i + 1) else { continue }
            let box = page.bounds(for: .mediaBox)
            let boxData = withUnsafeBytes(of: box) { Data($0) }
            let info = [kCGPDFContextMediaBox as String: boxData] as CFDictionary
            ctx.beginPDFPage(info)
            ctx.saveGState()
            // Draw the original page (vector content preserved).
            ctx.translateBy(x: 0, y: box.height)
            ctx.scaleBy(x: 1, y: -1)
            ctx.drawPDFPage(cgPage)
            ctx.restoreGState()

            if let strokes = strokesBySlide[i] {
                draw(strokes: strokes, in: ctx, box: box)
            }
            ctx.endPDFPage()

            if includeWhiteCanvas, let white = whiteStrokesBySlide[i] {
                let whiteBoxData = withUnsafeBytes(of: box) { Data($0) }
                let whiteInfo = [kCGPDFContextMediaBox as String: whiteBoxData] as CFDictionary
                ctx.beginPDFPage(whiteInfo)
                ctx.saveGState()
                ctx.setFillColor(CGColor(gray: 1, alpha: 1))
                ctx.fill(box)
                ctx.restoreGState()
                draw(strokes: white, in: ctx, box: box)
                ctx.endPDFPage()
            }
        }
        ctx.closePDF()
        return FileManager.default.fileExists(atPath: destination.path)
    }

    /// Parses ink JSON into slide and white-canvas stroke dictionaries.
    private static func parseStrokes(_ inkJSON: String?) -> (slide: [Int: [[String: Any]]], white: [Int: [[String: Any]]]) {
        var strokesBySlide: [Int: [[String: Any]]] = [:]
        var whiteStrokesBySlide: [Int: [[String: Any]]] = [:]
        guard let inkJSON, let data = inkJSON.data(using: .utf8),
              let raw = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (strokesBySlide, whiteStrokesBySlide)
        }
        for (k, v) in raw {
            guard let arr = v as? [[String: Any]], !arr.isEmpty else { continue }
            if k.hasPrefix("s") && k.hasSuffix("w"), let idx = Int(k.dropFirst().dropLast()) {
                whiteStrokesBySlide[idx] = arr
            } else if k.hasPrefix("s"), let idx = Int(k.dropFirst()) {
                strokesBySlide[idx] = arr
            }
        }
        return (strokesBySlide, whiteStrokesBySlide)
    }

    /// Exports the PDF with each stroke as a real, editable PDF Ink annotation
    /// (one annotation per stroke). White-canvas strokes go on an appended white page.
    static func exportWithAnnotations(pdfURL: URL, inkJSON: String?, to destination: URL, includeWhiteCanvas: Bool = true) -> Bool {
        guard let doc = PDFDocument(url: pdfURL) else { return false }
        let parsed = parseStrokes(inkJSON)
        try? FileManager.default.removeItem(at: destination)
        if parsed.slide.isEmpty && (!includeWhiteCanvas || parsed.white.isEmpty) {
            return (try? FileManager.default.copyItem(at: pdfURL, to: destination)) != nil
        }
        var whitePages: [(after: Int, page: PDFPage)] = []
        for i in 0..<doc.pageCount {
            guard let page = doc.page(at: i) else { continue }
            let box = page.bounds(for: .mediaBox)
            if let strokes = parsed.slide[i] {
                for stroke in strokes { addInkAnnotation(stroke, to: page, box: box) }
            }
            if includeWhiteCanvas, let white = parsed.white[i], !white.isEmpty {
                let img = NSImage(size: box.size)
                img.lockFocus()
                NSColor.white.setFill()
                NSRect(origin: .zero, size: box.size).fill()
                img.unlockFocus()
                if let wpage = PDFPage(image: img) {
                    for stroke in white { addInkAnnotation(stroke, to: wpage, box: box) }
                    whitePages.append((after: i, page: wpage))
                }
            }
        }
        for item in whitePages.sorted(by: { $0.after > $1.after }) {
            doc.insert(item.page, at: min(doc.pageCount, item.after + 1))
        }
        return doc.write(to: destination) && FileManager.default.fileExists(atPath: destination.path)
    }

    private static func addInkAnnotation(_ stroke: [String: Any], to page: PDFPage, box: CGRect) {
        guard let segs = stroke["segs"] as? [[NSNumber]], !segs.isEmpty else { return }
        let hex = stroke["color"] as? String ?? "#ff3b30"
        let rawWidth = (stroke["width"] as? NSNumber)?.doubleValue ?? 4
        let brush = stroke["brush"] as? String ?? "pen"
        let hi = brush == "highlighter"
        let color = NSColor(hexString: hex) ?? .systemRed
        let path = NSBezierPath()
        var started = false
        for seg in segs where seg.count >= 4 {
            let p0 = NSPoint(x: seg[0].doubleValue * box.width, y: (1 - seg[1].doubleValue) * box.height)
            let p1 = NSPoint(x: seg[2].doubleValue * box.width, y: (1 - seg[3].doubleValue) * box.height)
            if !started {
                path.move(to: p0)
                started = true
            } else {
                let cur = path.currentPoint
                if abs(cur.x - p0.x) > 0.01 || abs(cur.y - p0.y) > 0.01 { path.move(to: p0) }
            }
            path.line(to: p1)
        }
        guard started else { return }
        let ann = PDFAnnotationInk(bounds: box, forType: .ink, withProperties: nil)
        ann.color = color.withAlphaComponent(hi ? 0.35 : 1.0)
        let border = PDFBorder()
        border.lineWidth = max(0.8, rawWidth * box.width / 1000.0 * (hi ? 3 : 1))
        ann.border = border
        ann.add(path)
        page.addAnnotation(ann)
    }

    private static func draw(strokes: [[String: Any]], in ctx: CGContext, box: CGRect) {
        for stroke in strokes {
            guard let segs = stroke["segs"] as? [[NSNumber]], !segs.isEmpty else { continue }
            let hex = stroke["color"] as? String ?? "#ff3b30"
            let rawWidth = (stroke["width"] as? NSNumber)?.doubleValue ?? 4
            let brush = stroke["brush"] as? String ?? "pen"
            let hi = brush == "highlighter"
            let color = NSColor(hexString: hex) ?? .systemRed

            ctx.saveGState()
            ctx.setStrokeColor(color.cgColor)
            ctx.setLineWidth(max(0.8, rawWidth * box.width / 1000.0 * (hi ? 3 : 1)))
            ctx.setLineCap(.round)
            ctx.setLineJoin(.round)
            ctx.setAlpha(hi ? 0.35 : 1)
            for seg in segs where seg.count >= 4 {
                let x0 = seg[0].doubleValue
                let y0 = seg[1].doubleValue
                let x1 = seg[2].doubleValue
                let y1 = seg[3].doubleValue
                let p0 = CGPoint(x: box.minX + x0 * box.width,
                                 y: box.minY + (1 - y0) * box.height)
                let p1 = CGPoint(x: box.minX + x1 * box.width,
                                 y: box.minY + (1 - y1) * box.height)
                ctx.move(to: p0)
                ctx.addLine(to: p1)
            }
            ctx.strokePath()
            ctx.restoreGState()
        }
    }
}

private extension NSColor {
    convenience init?(hexString: String) {
        var s = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat((v >> 16) & 0xff) / 255.0,
                  green: CGFloat((v >> 8) & 0xff) / 255.0,
                  blue: CGFloat(v & 0xff) / 255.0,
                  alpha: 1)
    }
}
