import Foundation

/// Versioned portable data package for one PDF document:
/// notes, slide/white-canvas ink, OCR cache and presentation settings.
/// Stored as a single `.muyan` JSON file (PDF itself is never embedded).
struct MuyanDataPackage: Codable {
    var format: String = "muyan-data"
    var kind: String?
    var version: Int = 1
    var sourceFileName: String
    var pageCount: Int
    var exportedAt: Double
    var notes: [String: String]
    var inkJSON: String?
    var ocr: [String: String]
    var settings: [String: String]
}

enum MuyanDataPackageError: LocalizedError {
    case notPDF
    case invalidFile
    case invalidFormat(String)
    case unsupportedVersion(Int)

    var errorDescription: String? {
        switch self {
        case .notPDF: return L10n.t("只有 PDF 文档支持数据包。", "Data packages are only available for PDF decks.")
        case .invalidFile: return L10n.t("无法读取数据包文件。", "Could not read the data package.")
        case .invalidFormat(let f): return L10n.t("不是幕演数据包（格式：\(f)）。", "Not a Muyan data package (format: \(f)).")
        case .unsupportedVersion(let v): return L10n.t("数据包版本 \(v) 高于当前应用支持的版本。", "Package version \(v) is newer than this app supports.")
        }
    }
}

struct MuyanDataPackageImportSummary {
    var notes: Int
    var ink: Bool
    var ocr: Int
    var warnings: [String]
}

enum MuyanDataPackageStore {
    static let fileExtension = "muyan"

    static func notesURL(for pdfURL: URL) -> URL {
        pdfURL.deletingPathExtension().appendingPathExtension("muyan-notes.json")
    }
    static func inkURL(for pdfURL: URL) -> URL {
        pdfURL.deletingPathExtension().appendingPathExtension("muyan-ink.json")
    }
    static func settingsSnapshot() -> [String: String] {
        let d = UserDefaults.standard
        var out: [String: String] = [:]
        out["crossfade"] = d.bool(forKey: "muyan.crossfade") ? "1" : "0"
        out["timerMode"] = d.string(forKey: "muyan.timerMode") ?? "stopwatch"
        out["timerTarget"] = String(d.integer(forKey: "muyan.timerTarget"))
        return out
    }

    static func encode(pdfURL: URL, pageCount: Int, notes: [String: String], inkJSON: String?, ocr: [String: String], splitNotesMode: String = "off", kind: String = "pdf") throws -> Data {
        var settings = settingsSnapshot()
        settings["splitNotesMode"] = splitNotesMode
        let pkg = MuyanDataPackage(
            kind: kind,
            sourceFileName: pdfURL.lastPathComponent,
            pageCount: pageCount,
            exportedAt: Date().timeIntervalSince1970,
            notes: notes.filter { !$0.value.isEmpty },
            inkJSON: inkJSON,
            ocr: ocr.filter { !$0.value.isEmpty },
            settings: settings)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try enc.encode(pkg)
    }

    static func decode(data: Data) throws -> MuyanDataPackage {
        guard let pkg = try? JSONDecoder().decode(MuyanDataPackage.self, from: data) else {
            throw MuyanDataPackageError.invalidFile
        }
        guard pkg.format == "muyan-data" else {
            throw MuyanDataPackageError.invalidFormat(pkg.format)
        }
        guard pkg.version <= 1 else {
            throw MuyanDataPackageError.unsupportedVersion(pkg.version)
        }
        return pkg
    }
}
