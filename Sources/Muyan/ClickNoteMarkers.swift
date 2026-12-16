import Foundation

struct ClickNoteSegment {
    let step: Int
    let range: NSRange
}

enum ClickNoteMarkers {
    private static let regex = try! NSRegularExpression(pattern: #"\[click(?::(\d+))?\]"#)

    /// Splits presenter notes into slidev-style click marker segments.
    /// Text before the first marker is step 0; `[click]` advances by one,
    /// `[click:n]` jumps to absolute step n.
    static func segments(in text: String) -> [ClickNoteSegment] {
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        guard !matches.isEmpty else {
            return ns.length > 0 ? [ClickNoteSegment(step: 0, range: NSRange(location: 0, length: ns.length))] : []
        }
        var out: [ClickNoteSegment] = []
        var step = 0
        var cursor = 0
        for (idx, m) in matches.enumerated() {
            if m.range.location > cursor {
                out.append(ClickNoteSegment(step: step, range: NSRange(location: cursor, length: m.range.location - cursor)))
            }
            if let nRange = Range(m.range(at: 1), in: text), let n = Int(text[nRange]) {
                step = max(0, n)
            } else {
                step += 1
            }
            cursor = m.range.location + m.range.length
            if idx == matches.count - 1, cursor < ns.length {
                out.append(ClickNoteSegment(step: step, range: NSRange(location: cursor, length: ns.length - cursor)))
            }
        }
        return out
    }

    /// Active segment for a given number of revealed fragments (0 = before first click).
    static func activeSegment(in text: String, fragmentVisible: Int) -> ClickNoteSegment? {
        let segs = segments(in: text)
        return segs.last(where: { $0.step <= fragmentVisible }) ?? segs.first
    }
}
