import Foundation

/// Lazy file-tree node shared by the editor sidebar: folders expand, decks
/// are the .md leaves.
final class DeckNode {
    let url: URL
    let isDirectory: Bool
    private var loaded: [DeckNode]?

    init(url: URL, isDirectory: Bool) {
        self.url = url
        self.isDirectory = isDirectory
    }

    var children: [DeckNode] {
        if let loaded { return loaded }
        guard isDirectory else { loaded = []; return [] }
        let keys: [URLResourceKey] = [.isDirectoryKey]
        let items = (try? FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        var nodes: [DeckNode] = []
        for item in items {
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isDir {
                nodes.append(DeckNode(url: item, isDirectory: true))
            } else if item.pathExtension.lowercased() == "md" {
                nodes.append(DeckNode(url: item, isDirectory: false))
            }
        }
        nodes.sort { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
        loaded = nodes
        return nodes
    }

    func invalidate() { loaded = nil }
}
