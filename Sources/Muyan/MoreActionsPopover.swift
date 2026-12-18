import AppKit

struct MoreActionItem {
    let id: String
    let title: String
    let value: String?
    let danger: Bool
    let enabled: Bool
    let opensChoices: Bool

    init(id: String, title: String, value: String? = nil, danger: Bool = false,
         enabled: Bool = true, opensChoices: Bool = false) {
        self.id = id
        self.title = title
        self.value = value
        self.danger = danger
        self.enabled = enabled
        self.opensChoices = opensChoices
    }
}

struct MoreActionSection {
    let title: String
    let items: [MoreActionItem]
}

/// Grouped popover for the editor toolbar's "more" button. Keeps page actions,
/// slide properties and deck tools visually separated instead of a long flat menu.
@MainActor
final class MoreActionsPopoverController: NSViewController {
    private let sections: [MoreActionSection]
    private let onAction: (String, NSView) -> Void
    private let width: CGFloat = 276

    init(sections: [MoreActionSection], onAction: @escaping (String, NSView) -> Void) {
        self.sections = sections
        self.onAction = onAction
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let root = MoreFlippedView(frame: NSRect(x: 0, y: 0, width: width, height: 200))
        var y: CGFloat = 8
        let inset: CGFloat = 8
        let rowH: CGFloat = 30
        let headerH: CGFloat = 22
        for (si, section) in sections.enumerated() {
            let header = NSTextField(labelWithString: section.title)
            header.font = .systemFont(ofSize: 10.5, weight: .semibold)
            header.textColor = .secondaryLabelColor
            header.frame = NSRect(x: inset + 8, y: y, width: width - inset * 2 - 16, height: 14)
            root.addSubview(header)
            y += headerH
            for item in section.items {
                let row = MoreActionRowView(item: item)
                row.frame = NSRect(x: inset, y: y, width: width - inset * 2, height: rowH - 2)
                row.onTap = { [weak self, weak row] in
                    guard let self, let row else { return }
                    self.onAction(item.id, row)
                }
                root.addSubview(row)
                y += rowH
            }
            if si < sections.count - 1 {
                y += 4
                let sep = NSView(frame: NSRect(x: inset + 8, y: y, width: width - inset * 2 - 16, height: 1))
                sep.wantsLayer = true
                sep.layer?.backgroundColor = NSColor.separatorColor.withAlphaComponent(0.35).cgColor
                root.addSubview(sep)
                y += 9
            }
        }
        y += 8
        root.frame = NSRect(x: 0, y: 0, width: width, height: y)
        self.view = root
        self.preferredContentSize = NSSize(width: width, height: y)
    }
}

private final class MoreFlippedView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class MoreActionRowView: NSView {
    let item: MoreActionItem
    var onTap: (() -> Void)?
    private var hovered = false { didSet { updateBackground() } }
    private var tracking: NSTrackingArea?

    init(item: MoreActionItem) {
        self.item = item
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6

        let title = NSTextField(labelWithString: item.title)
        title.font = .systemFont(ofSize: 12, weight: item.danger ? .medium : .regular)
        if !item.enabled {
            title.textColor = .disabledControlTextColor
        } else if item.danger {
            title.textColor = .systemRed
        } else {
            title.textColor = .labelColor
        }
        title.lineBreakMode = .byTruncatingTail
        title.translatesAutoresizingMaskIntoConstraints = false
        addSubview(title)

        let value = NSTextField(labelWithString: item.value ?? "")
        value.font = .systemFont(ofSize: 11)
        value.textColor = item.enabled ? .secondaryLabelColor : .disabledControlTextColor
        value.alignment = .right
        value.lineBreakMode = .byTruncatingTail
        value.translatesAutoresizingMaskIntoConstraints = false
        addSubview(value)

        let chevron = NSTextField(labelWithString: item.opensChoices ? "›" : "")
        chevron.font = .systemFont(ofSize: 13, weight: .medium)
        chevron.textColor = item.enabled ? .tertiaryLabelColor : .disabledControlTextColor
        chevron.alignment = .center
        chevron.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chevron)

        NSLayoutConstraint.activate([
            title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            title.centerYAnchor.constraint(equalTo: centerYAnchor),
            value.trailingAnchor.constraint(equalTo: chevron.leadingAnchor, constant: -5),
            value.centerYAnchor.constraint(equalTo: centerYAnchor),
            value.leadingAnchor.constraint(greaterThanOrEqualTo: title.trailingAnchor, constant: 10),
            chevron.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            chevron.centerYAnchor.constraint(equalTo: centerYAnchor),
            chevron.widthAnchor.constraint(equalToConstant: item.opensChoices ? 10 : 0),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) {
        guard item.enabled else { return }
        hovered = true
    }

    override func mouseExited(with event: NSEvent) { hovered = false }

    override func mouseDown(with event: NSEvent) {
        guard item.enabled else { return }
        onTap?()
    }

    override func resetCursorRects() {
        if item.enabled { addCursorRect(bounds, cursor: .pointingHand) }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateBackground()
    }

    private func updateBackground() {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        if hovered && item.enabled {
            layer?.backgroundColor = (dark ? NSColor.white.withAlphaComponent(0.08) : NSColor.black.withAlphaComponent(0.055)).cgColor
        } else {
            layer?.backgroundColor = NSColor.clear.cgColor
        }
    }
}
