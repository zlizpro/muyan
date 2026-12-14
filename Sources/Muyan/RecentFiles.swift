import Foundation

/// Recently opened decks/documents (folders or files), persisted in
/// UserDefaults and surfaced through the File menu.
enum RecentFiles {
    private static let key = "muyan.recentFiles"
    private static let limit = 8

    static func paths() -> [String] {
        UserDefaults.standard.stringArray(forKey: key) ?? []
    }

    static func add(_ path: String) {
        var list = paths().filter { $0 != path }
        list.insert(path, at: 0)
        if list.count > limit { list = Array(list.prefix(limit)) }
        UserDefaults.standard.set(list, forKey: key)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
