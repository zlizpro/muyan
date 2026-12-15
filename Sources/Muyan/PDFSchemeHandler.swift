import AppKit
import Foundation
import PDFKit
import WebKit

/// Serves PDF page bitmaps on demand for `muyan-pdf://page/<index>?file=...&w=...`.
/// Page images are lazily requested by Reveal (data-src) and cached in a bounded
/// NSCache so long PDFs don't keep every page bitmap in memory.
final class PDFSchemeHandler: NSObject, WKURLSchemeHandler {
    private static let cache: NSCache<NSString, NSData> = {
        let c = NSCache<NSString, NSData>()
        c.totalCostLimit = 128 * 1024 * 1024
        c.countLimit = 80
        return c
    }()
    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url,
              let comps = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let file = comps.queryItems?.first(where: { $0.name == "file" })?.value,
              let index = Int(comps.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))) else {
            fail(urlSchemeTask)
            return
        }
        let maxDim = Double(comps.queryItems?.first(where: { $0.name == "w" })?.value ?? "1600") ?? 1600
        let key = "\(file)#\(index)#\(Int(maxDim))" as NSString
        if let cached = PDFSchemeHandler.cache.object(forKey: key) {
            respond(urlSchemeTask, url: url, data: cached as Data)
            return
        }
        guard let doc = PDFDocument(url: URL(fileURLWithPath: file)),
              let page = doc.page(at: index) else {
            fail(urlSchemeTask)
            return
        }
        let box = page.bounds(for: .mediaBox)
        let w = max(1, box.width), h = max(1, box.height)
        let scale = CGFloat(maxDim) / max(w, h)
        let size = CGSize(width: max(1, (w * scale).rounded()), height: max(1, (h * scale).rounded()))
        let image = page.thumbnail(of: size, for: .mediaBox)
        var png: Data?
        if let tiff = image.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff) {
            png = rep.representation(using: .png, properties: [:])
        }
        guard let data = png else { fail(urlSchemeTask); return }
        PDFSchemeHandler.cache.setObject(data as NSData, forKey: key, cost: data.count)
        respond(urlSchemeTask, url: url, data: data)
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        // Nothing to cancel; the render task is short and completion is ignored
        // if the webview has already gone away.
    }

    private func respond(_ task: WKURLSchemeTask, url: URL, data: Data) {
        let response = URLResponse(url: url, mimeType: "image/png", expectedContentLength: data.count, textEncodingName: nil)
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    private func fail(_ task: WKURLSchemeTask) {
        task.didFailWithError(NSError(domain: "dev.muyan.pdfscheme", code: 1, userInfo: nil))
    }
}
