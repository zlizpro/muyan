import Foundation

/// Local version history: before each save the current on-disk content is
/// kept in Application Support (last 10 versions per document). Lets the user
/// recover from accidental deletes or bad cleanups without git.
enum DeckHistory {
    private static let keep = 10

    private static func root() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        return base.appendingPathComponent("Muyan/history", isDirectory: true)
    }

    private static func key(for url: URL) -> String {
        var hash: UInt64 = 5381
        for b in url.standardizedFileURL.path.utf8 { hash = ((hash << 5) &+ hash) &+ UInt64(b) }
        let name = url.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "/", with: "_")
        return "\(name)-\(String(hash, radix: 16))"
    }

    static func dir(for document: URL) -> URL {
        root().appendingPathComponent(key(for: document), isDirectory: true)
    }

    /// Snapshot the current disk contents (if any) before overwriting.
    static func snapshotBeforeSave(url: URL) {
        guard FileManager.default.fileExists(atPath: url.path),
              let current = try? String(contentsOf: url, encoding: .utf8),
              !current.isEmpty else { return }
        let d = dir(for: url)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let existing = snapshots(for: url)
        // Skip duplicates of the newest snapshot (autosave with no edits).
        if let newest = existing.first, let text = try? String(contentsOf: newest, encoding: .utf8), text == current {
            return
        }
        let f = DateFormatter()
        f.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let file = d.appendingPathComponent(f.string(from: Date()) + ".md")
        try? current.write(to: file, atomically: true, encoding: .utf8)
        prune(d)
    }

    /// Snapshots for a document, newest first.
    static func snapshots(for url: URL) -> [URL] {
        let d = dir(for: url)
        let files = (try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.filter { $0.pathExtension == "md" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private static func prune(_ dir: URL) {
        let files = ((try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "md" }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
        for old in files.dropFirst(keep) {
            try? FileManager.default.removeItem(at: old)
        }
    }

    static func read(_ snapshot: URL) -> String? {
        try? String(contentsOf: snapshot, encoding: .utf8)
    }

    /// Human label like "今天 10:25" / "12-14 09:30".
    static func label(for snapshot: URL) -> String {
        let date = (try? snapshot.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()
        let f = DateFormatter()
        f.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm:ss" : "MM-dd HH:mm"
        return f.string(from: date)
    }
}
