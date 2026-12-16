import Foundation

/// Headless command-line mode: `Muyan export <input.md> [--format html|notes|all] [--out <path>]`
/// Runs before NSApplication starts, so it needs no window server session.
enum MuyanCLI {
    static func handleIfNeeded() -> Int32? {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let first = args.first,
              ["export", "--help", "-h", "help"].contains(first) else { return nil }
        if ["--help", "-h", "help"].contains(first) {
            printUsage()
            return 0
        }
        return runExport(Array(args.dropFirst()))
    }

    private static func printUsage() {
        print("""
        Muyan — 幕演命令行导出

        用法:
          Muyan export <input.md> [--format html|notes|all] [--out <path>]

        选项:
          --format html   导出单文件 HTML（默认）
          --format notes  导出演讲备注 TXT
          --format all    同时导出 HTML 与备注 TXT
          --out <path>    输出文件或目录（默认写在输入文件同目录）

        示例:
          Muyan export demo.md --format all --out ./out
          Muyan export demo.md --format html --out demo.html
        """)
    }

    private static func runExport(_ args: [String]) -> Int32 {
        var input: String?
        var format = "html"
        var out: String?
        var i = 0
        while i < args.count {
            switch args[i] {
            case "--format":
                i += 1
                if i < args.count { format = args[i].lowercased() }
            case "--out":
                i += 1
                if i < args.count { out = args[i] }
            default:
                if input == nil { input = args[i] }
            }
            i += 1
        }
        guard let inputPath = input, FileManager.default.fileExists(atPath: inputPath) else {
            fputs("错误：找不到输入文件\n", stderr)
            printUsage()
            return 2
        }
        guard ["html", "notes", "all"].contains(format) else {
            fputs("错误：不支持的格式 \(format)（支持 html|notes|all）\n", stderr)
            return 2
        }
        do {
            let text = try String(contentsOfFile: inputPath, encoding: .utf8)
            let deck = MarkdownPipeline.render(text: text)
            let inputURL = URL(fileURLWithPath: inputPath)
            let base = inputURL.deletingPathExtension().lastPathComponent
            let inputDir = inputURL.deletingLastPathComponent()

            func htmlDestination() -> URL {
                guard let out else { return inputDir.appendingPathComponent(base + ".html") }
                let u = URL(fileURLWithPath: out)
                if u.pathExtension.lowercased() == "html" { return u }
                return u.appendingPathComponent(base + ".html")
            }
            func notesDestination() -> URL {
                guard let out else { return inputDir.appendingPathComponent(base + "-notes.txt") }
                let u = URL(fileURLWithPath: out)
                if u.pathExtension.lowercased() == "txt" { return u }
                return u.appendingPathComponent(base + "-notes.txt")
            }
            let fm = FileManager.default
            if format == "html" || format == "all" {
                let dest = htmlDestination()
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                let n = try StandaloneHTMLExporter.export(deck: deck, title: base, to: dest)
                print("HTML: \(dest.path) (\(n) slides)")
            }
            if format == "notes" || format == "all" {
                let dest = notesDestination()
                try fm.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
                try MarkdownExports.writeNotes(deck: deck, title: base, to: dest)
                print("NOTES: \(dest.path)")
            }
            return 0
        } catch {
            fputs("错误：\(error.localizedDescription)\n", stderr)
            return 1
        }
    }
}
