import AppKit
import WebKit

/// Renders lightweight per-slide thumbnail images offscreen using the same
/// Reveal template and bridge as the real preview. Results are delivered on
/// the main actor; the service coalesces rapid edits to the latest deck.
@MainActor
final class SlideThumbnailService {
    static let shared = SlideThumbnailService()

    private var window: NSWindow?
    private var web: PreviewWebView?
    private var busy = false
    private var generation = 0
    private var queued: (deck: MarkdownDeck, generation: Int, completion: ([Int: NSImage]) -> Void)?
    private var current: (deck: MarkdownDeck, generation: Int, completion: ([Int: NSImage]) -> Void)?
    private var cache: [String: NSImage] = [:]

    private func key(for slide: Slide) -> String {
        // Stable within a session; covers content + attributes that affect looks.
        let meta = slide.meta.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ";")
        let note = slide.notes.joined(separator: "|")
        return "\(slide.html.hashValue)-\(meta.hashValue)-\(note.hashValue)-\(slide.vertical)"
    }

    func request(deck: MarkdownDeck, completion: @escaping ([Int: NSImage]) -> Void) {
        generation += 1
        queued = (deck, generation, completion)
        if !busy { startNext() }
    }

    private func ensureWeb() {
        if web != nil { return }
        let w = NSWindow(contentRect: NSRect(x: -6000, y: -6000, width: 640, height: 360),
                         styleMask: [.borderless], backing: .buffered, defer: false)
        w.isReleasedWhenClosed = false
        let pv = PreviewWebView()
        pv.frame = NSRect(x: 0, y: 0, width: 640, height: 360)
        pv.configure()
        w.contentView = pv
        w.orderBack(nil)
        web = pv
        window = w
    }

    private func startNext() {
        guard let job = queued else { return }
        queued = nil
        current = job
        busy = true
        ensureWeb()
        waitReady(deadline: Date().addingTimeInterval(6)) { [weak self] ready in
            guard let self else { return }
            guard ready, let web = self.web else { self.finish(job, images: [:]); return }
            web.push(deck: job.deck, jumpTo: 0, demo: false, clean: false)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                self.snapshotNext(index: 0, images: [:], job: job)
            }
        }
    }

    private func waitReady(deadline: Date, completion: @escaping (Bool) -> Void) {
        if let web, web.isPageReady { completion(true); return }
        if Date() > deadline { completion(false); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.waitReady(deadline: deadline, completion: completion)
        }
    }

    private func snapshotNext(index: Int, images: [Int: NSImage], job: (deck: MarkdownDeck, generation: Int, completion: ([Int: NSImage]) -> Void)) {
        guard let web else { finish(job, images: images); return }
        let slides = job.deck.slides
        if index >= slides.count || job.generation != generation {
            finish(job, images: images); return
        }
        let slide = slides[index]
        let k = key(for: slide)
        if let img = cache[k] {
            var next = images; next[index] = img
            snapshotNext(index: index + 1, images: next, job: job)
            return
        }
        web.goToSlide(index, fragment: 0)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
            guard let self, let web = self.web else { self?.finish(job, images: images); return }
            let cfg = WKSnapshotConfiguration()
            cfg.rect = web.bounds
            cfg.snapshotWidth = NSNumber(value: 320)
            web.takeSnapshot(with: cfg) { image, _ in
                DispatchQueue.main.async {
                    var next = images
                    if let image {
                        self.cache[k] = image
                        next[index] = image
                    }
                    self.snapshotNext(index: index + 1, images: next, job: job)
                }
            }
        }
    }

    private func finish(_ job: (deck: MarkdownDeck, generation: Int, completion: ([Int: NSImage]) -> Void), images: [Int: NSImage]) {
        if job.generation == generation {
            job.completion(images)
        }
        busy = false
        current = nil
        if queued != nil { startNext() }
    }
}
