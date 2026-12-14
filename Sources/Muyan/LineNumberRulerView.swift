import AppKit

/// Gutter that draws 1-based line numbers aligned with the text view's
/// line fragments.
final class LineNumberRulerView: NSRulerView {
    weak var textView: NSTextView?

    init(textView: NSTextView, scrollView: NSScrollView) {
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        self.textView = textView
        self.clientView = textView
        self.ruleThickness = 38
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func drawHashMarksAndLabels(in rect: NSRect) {
        guard let textView,
              let layoutManager = textView.layoutManager,
              let textContainer = textView.textContainer,
              let scroll = scrollView else { return }

        // Gutter follows the editor paper (day / night).
        let dark = EditorStyle.currentPalette.bg.brightnessComponent < 0.5
        (dark ? NSColor(calibratedWhite: 1, alpha: 0.045) : NSColor(calibratedWhite: 0, alpha: 0.045)).setFill()
        bounds.fill()

        let text = textView.string as NSString
        let visibleRect = scroll.contentView.bounds
        let containerOrigin = textView.textContainerOrigin
        let relativePoint = convert(NSPoint.zero, from: textView)

        // Newline offsets once per draw; a binary search gives the line number.
        var newlineOffsets: [Int] = []
        var idx = 0
        while idx < text.length {
            let found = text.range(of: "\n", options: [], range: NSRange(location: idx, length: text.length - idx))
            if found.location == NSNotFound { break }
            newlineOffsets.append(found.location)
            idx = found.location + 1
        }
        func lineNumber(forChar c: Int) -> Int {
            var lo = 0, hi = newlineOffsets.count
            while lo < hi {
                let mid = (lo + hi) / 2
                if newlineOffsets[mid] < c { lo = mid + 1 } else { hi = mid }
            }
            return lo + 1
        }

        let glyphRange = layoutManager.glyphRange(forBoundingRect: visibleRect, in: textContainer)
        layoutManager.enumerateLineFragments(forGlyphRange: glyphRange) { _, usedRect, _, range, _ in
            let charIndex = layoutManager.characterIndexForGlyph(at: range.location)
            let lineNumber = lineNumber(forChar: charIndex)
            let y = relativePoint.y + usedRect.minY + containerOrigin.y
            let style = NSMutableParagraphStyle()
            style.alignment = .right
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 10.5, weight: .regular),
                .foregroundColor: dark ? NSColor(calibratedWhite: 1.0, alpha: 0.38)
                                        : NSColor(calibratedWhite: 0.0, alpha: 0.35),
                .paragraphStyle: style,
            ]
            let str = String(lineNumber) as NSString
            let size = str.size(withAttributes: attrs)
            str.draw(at: NSPoint(x: self.bounds.width - size.width - 8,
                                 y: y + (usedRect.height - size.height) / 2),
                     withAttributes: attrs)
        }
    }
}
