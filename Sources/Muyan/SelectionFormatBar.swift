import AppKit

/// Small floating formatting pill shown above a text selection in the editor.
/// Buttons refuse first responder so the text selection never disappears.
final class SelectionFormatBar: NSView {
    var onFormat: ((String) -> Void)?

    /// Slide-layout choices exposed in the selection pill. Values must come
    /// from `DirectiveRegistry.layoutValues`; labels are localized at build.
    static let layoutFormats: [(value: String, zh: String, en: String, tipZh: String, tipEn: String)] = [
        ("two-cols", "两栏", "Two cols", "两栏布局", "Two-column layout"),
        ("two-cols-header", "两栏+标题", "Two cols+title", "两栏+标题布局", "Two-column layout with header"),
    ]

    private let kinds: [(kind: String, title: String, tip: (String, String))] = {
        let base: [(kind: String, title: String, tip: (String, String))] = [
            ("bold", "B", ("加粗 ⌘B", "Bold ⌘B")),
            ("italic", "I", ("斜体 ⌘I", "Italic ⌘I")),
            ("code", "</>", ("行内代码", "Inline code")),
            ("link", "🔗", ("链接", "Link")),
            ("h1", "H1", ("标题 1", "Heading 1")),
            ("h2", "H2", ("标题 2", "Heading 2")),
            ("h3", "H3", ("标题 3", "Heading 3")),
            ("bullet", "•", ("无序列表", "Bullet list")),
            ("ordered", "1.", ("有序列表", "Numbered list")),
            ("quote", "❝", ("引用", "Quote")),
        ]
        let layouts: [(kind: String, title: String, tip: (String, String))] = layoutFormats.map {
            (kind: "layout:\($0.value)", title: L10n.t($0.zh, $0.en), tip: ($0.tipZh, $0.tipEn))
        }
        return base + layouts
    }()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        layer?.cornerRadius = 8
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.22
        layer?.shadowRadius = 8
        layer?.shadowOffset = CGSize(width: 0, height: -2)

        let stack = NSStackView()
        stack.orientation = .horizontal
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 3, left: 4, bottom: 3, right: 4)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        for (i, item) in kinds.enumerated() {
            let b = NSButton(title: item.title, target: self, action: #selector(tapped(_:)))
            b.isBordered = false
            b.refusesFirstResponder = true
            b.tag = i
            b.font = .systemFont(ofSize: 12, weight: item.kind == "bold" || item.kind == "h1" ? .bold : .medium)
            b.contentTintColor = .labelColor
            b.toolTip = L10n.t(item.tip.0, item.tip.1)
            b.translatesAutoresizingMaskIntoConstraints = false
            let minWidth: CGFloat = item.kind.hasPrefix("layout:") ? 40 : (item.title.count > 2 ? 26 : 22)
            b.widthAnchor.constraint(greaterThanOrEqualToConstant: minWidth).isActive = true
            stack.addArrangedSubview(b)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    @objc private func tapped(_ sender: NSButton) {
        guard kinds.indices.contains(sender.tag) else { return }
        onFormat?(kinds[sender.tag].kind)
    }

    /// Smoke hook: list the pill's entries as `kind=localized title`.
    func debugButtonTitles() -> String {
        kinds.map { "\($0.kind)=\($0.title)" }.joined(separator: "|")
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            layer?.borderColor = NSColor.separatorColor.cgColor
        }
    }
}
