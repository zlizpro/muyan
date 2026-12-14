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
            let manifestFile = dest.appendingPathComponent("__manifest.txt")
            let srcManifest = manifest(for: source)
            let destManifest = (try? String(contentsOf: manifestFile, encoding: .utf8)) ?? ""
            if srcManifest != destManifest {
                // Overlay-copy: overwrite bundled files but NEVER delete
                // extras — that's where user-imported themes live.
                try copyTree(from: source, to: dest)
                try srcManifest.write(to: manifestFile, atomically: true, encoding: .utf8)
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

    /// Deterministic signature of a tree: sorted "relative/path|size" lines.
    /// Catches added/removed/changed files, not just reveal.js's mtime.
    private static func manifest(for dir: URL) -> String {
        let fm = FileManager.default
        guard let e = fm.enumerator(at: dir, includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey]) else {
            return ""
        }
        var rows: [String] = []
        for case let url as URL in e {
            let attrs = (try? url.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey]))
            if attrs?.isDirectory == true { continue }
            let rel = url.path.replacingOccurrences(of: dir.path + "/", with: "")
            rows.append("\(rel)|\(attrs?.fileSize ?? 0)")
        }
        return rows.sorted().joined(separator: "\n")
    }
}
