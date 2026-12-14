import Foundation

/// Locate the vendored Reveal.js assets and stage a writable working copy.
///
/// WKWebView will not load `file://` subresources (scripts/styles/themes)
/// from a `loadHTMLString` page, so the deck template must be a real file
/// next to the assets, loaded with `loadFileURL(_:allowingReadAccessTo:)`.
/// App bundles are read-only, so we mirror the ~2.4MB asset folder into
/// Application Support once (and refresh it when the bundled copy changes).
enum SlideViewAssets {
    /// Folder containing the vendored reveal.js distribution.
    static func sourceRevealDir() -> URL? {
        var candidates: [URL] = []
        if let resourceURL = Bundle.main.resourceURL {
            candidates.append(resourceURL.appendingPathComponent("SlideView/reveal"))
        }
        candidates.append(URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
            .appendingPathComponent("Assets/SlideView/reveal"))
        return candidates.first { FileManager.default.fileExists(atPath: $0.appendingPathComponent("reveal.js").path) }
    }

    /// Where theme CSS lives (staged copy preferred, bundle/source fallback).
    static func themeDir() -> URL? {
        let staged = self.workingDir.appendingPathComponent("theme")
        if FileManager.default.fileExists(atPath: staged.path) { return staged }
        return sourceRevealDir()?.appendingPathComponent("theme")
    }

    static var workingDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Muyan/reveal", isDirectory: true)
    }

    /// Staged template + readable directory, or nil when assets are missing.
    static func prepareWorkingTemplate(templateHTML: String) -> (template: URL, dir: URL)? {
        guard let source = sourceRevealDir() else { return nil }
        let fm = FileManager.default
        let dest = workingDir

        do {
            if needsRefresh(source: source, dest: dest) {
                // Overlay-copy: overwrite bundled files but NEVER delete
                // extras — that's where user-imported themes live.
                try copyTree(from: source, to: dest)
            }
            let templateURL = dest.appendingPathComponent("__deck.html")
            if (try? String(contentsOf: templateURL, encoding: .utf8)) != templateHTML {
                try templateHTML.write(to: templateURL, atomically: true, encoding: .utf8)
            }
            return (templateURL, dest)
        } catch {
            NSLog("Muyan: staging reveal assets failed: \(error)")
            return nil
        }
    }

    private static func copyTree(from: URL, to: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: to, withIntermediateDirectories: true)
        let items = try fm.contentsOfDirectory(at: from, includingPropertiesForKeys: [.isDirectoryKey], options: [])
        for item in items {
            let dest = to.appendingPathComponent(item.lastPathComponent)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: item.path, isDirectory: &isDir), isDir.boolValue {
                try copyTree(from: item, to: dest)
            } else {
                if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                try fm.copyItem(at: item, to: dest)
            }
        }
    }

    /// Refresh when the staged copy is missing or older than the source.
    private static func needsRefresh(source: URL, dest: URL) -> Bool {
        let fm = FileManager.default
        let destFile = dest.appendingPathComponent("reveal.js")
        guard let destAttrs = try? fm.attributesOfItem(atPath: destFile.path),
              let destDate = destAttrs[.modificationDate] as? Date else { return true }
        guard let srcAttrs = try? fm.attributesOfItem(atPath: source.appendingPathComponent("reveal.js").path),
              let srcDate = srcAttrs[.modificationDate] as? Date else { return false }
        return srcDate > destDate
    }
}
