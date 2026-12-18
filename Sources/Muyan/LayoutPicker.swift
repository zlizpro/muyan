import AppKit
import QuartzCore

/// Visual layout picker: thumbnails + plain-language descriptions, with the
/// most common recipes shown first and low-frequency layouts behind a toggle.
@MainActor
final class LayoutPickerController: NSViewController {
    private let commonRecipes: [SlideLayoutRecipe]
    private let moreRecipes: [SlideLayoutRecipe]
    private let currentID: String
    private let headingText: String?
    private let subheadingText: String?
    private let onPick: (String) -> Void
    private var extraVisible = false
    private let scroll = NSScrollView()
    private let doc = LayoutPickerDocView()
    private let toggleButton = NSButton()

    private let width: CGFloat = 558
    private let margin: CGFloat = 14
    private let gap: CGFloat = 10
    private let cols = 3
    private let cardH: CGFloat = 102
    private let sectionH: CGFloat = 22

    init(common: [SlideLayoutRecipe], more: [SlideLayoutRecipe], current: String,
         heading: String? = nil, subheading: String? = nil,
         onPick: @escaping (String) -> Void) {
        self.commonRecipes = common
        self.moreRecipes = more
        self.currentID = current
        self.headingText = heading
        self.subheadingText = subheading
        self.onPick = onPick
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func loadView() {
        let root = LayoutPickerRootView(frame: NSRect(x: 0, y: 0, width: width, height: 544))

        let header = NSTextField(labelWithString: headingText ?? L10n.t("选择版式", "Choose a layout"))
        header.font = .systemFont(ofSize: 13, weight: .semibold)
        header.textColor = .labelColor
        header.frame = NSRect(x: margin, y: 9, width: width - margin * 2, height: 17)
        root.addSubview(header)

        let sub = NSTextField(labelWithString: subheadingText ?? L10n.t("选择后立即应用到当前页；空白页会自动插入可编辑骨架。", "Applies to the current slide; empty slides get an editable starter skeleton."))
        sub.font = .systemFont(ofSize: 10.5)
        sub.textColor = .secondaryLabelColor
        sub.lineBreakMode = .byTruncatingTail
        sub.frame = NSRect(x: margin, y: 27, width: width - margin * 2, height: 14)
        root.addSubview(sub)

        scroll.frame = NSRect(x: 0, y: 45, width: width, height: 544 - 45 - 32)
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder
        scroll.documentView = doc
        root.addSubview(scroll)

        toggleButton.isBordered = false
        toggleButton.bezelStyle = .inline
        toggleButton.font = .systemFont(ofSize: 11.5, weight: .medium)
        toggleButton.contentTintColor = .controlAccentColor
        toggleButton.target = self
        toggleButton.action = #selector(toggleMore)
        toggleButton.frame = NSRect(x: margin - 4, y: 544 - 26, width: width - margin * 2, height: 22)
        toggleButton.alignment = .left
        root.addSubview(toggleButton)

        self.view = root
        self.preferredContentSize = NSSize(width: width, height: 544)
        rebuild(focusExtra: false)
        updateToggleTitle()
    }

    @objc private func toggleMore() {
        extraVisible.toggle()
        rebuild(focusExtra: extraVisible)
        updateToggleTitle()
    }

    private func updateToggleTitle() {
        let n = moreRecipes.count
        if extraVisible {
            toggleButton.title = L10n.t("收起更多布局", "Hide more layouts")
        } else {
            toggleButton.title = L10n.t("显示更多布局（\(n)）▾", "Show more layouts (\(n)) ▾")
        }
    }

    private func rebuild(focusExtra: Bool) {
        let cardW = (width - margin * 2 - gap * CGFloat(cols - 1)) / CGFloat(cols)
        let docW = width - 14
        let commonRows = Int(ceil(Double(commonRecipes.count) / Double(cols)))
        let commonGridH = CGFloat(commonRows) * cardH + CGFloat(max(0, commonRows - 1)) * gap
        let commonTotal = sectionH + commonGridH + 8
        let moreRows = Int(ceil(Double(moreRecipes.count) / Double(cols)))
        let moreGridH = CGFloat(moreRows) * cardH + CGFloat(max(0, moreRows - 1)) * gap
        let totalH = commonTotal + (extraVisible ? sectionH + moreGridH + 8 : 0)
        doc.frame = NSRect(x: 0, y: 0, width: docW, height: max(totalH, 1))
        doc.subviews.forEach { $0.removeFromSuperview() }

        func place(_ recipes: [SlideLayoutRecipe], startY: CGFloat) {
            for (i, r) in recipes.enumerated() {
                let col = i % cols
                let row = i / cols
                let x = margin + CGFloat(col) * (cardW + gap)
                let y = startY + CGFloat(row) * (cardH + gap)
                let card = LayoutCardView(frame: NSRect(x: x, y: y, width: cardW, height: cardH),
                                          recipe: r, selected: r.id == currentID) { [weak self] in
                    self?.onPick(r.id)
                }
                doc.addSubview(card)
            }
        }

        let commonLabel = sectionLabel(L10n.t("常用版式", "Common layouts"))
        commonLabel.frame = NSRect(x: margin, y: 4, width: docW - margin * 2, height: 16)
        doc.addSubview(commonLabel)
        place(commonRecipes, startY: sectionH)

        if extraVisible {
            let extraLabel = sectionLabel(L10n.t("更多布局", "More layouts"))
            extraLabel.frame = NSRect(x: margin, y: commonTotal + 2, width: docW - margin * 2, height: 16)
            doc.addSubview(extraLabel)
            place(moreRecipes, startY: commonTotal + sectionH)
        }

        scroll.documentView = doc
        scroll.layoutSubtreeIfNeeded()
        let maxY = max(0, max(totalH, 1) - scroll.contentSize.height)
        if focusExtra {
            // Scroll down to the newly revealed "More layouts" section.
            let target = min(max(0, commonTotal - 4), maxY)
            scroll.contentView.scroll(to: NSPoint(x: 0, y: target))
        } else {
            scroll.contentView.scroll(to: .zero)
        }
        scroll.reflectScrolledClipView(scroll.contentView)
    }

    private func sectionLabel(_ text: String) -> NSTextField {
        let l = NSTextField(labelWithString: text)
        l.font = .systemFont(ofSize: 10.5, weight: .semibold)
        l.textColor = .secondaryLabelColor
        return l
    }
}

private final class LayoutPickerRootView: NSView {
    override var isFlipped: Bool { true }
}

private final class LayoutPickerDocView: NSView {
    override var isFlipped: Bool { true }
}

@MainActor
private final class LayoutCardView: NSView {
    private let recipe: SlideLayoutRecipe
    private let selected: Bool
    private let onClick: () -> Void
    private let thumb: LayoutThumbView
    private var hovered = false { didSet { needsDisplay = true } }
    private var tracking: NSTrackingArea?

    init(frame: NSRect, recipe: SlideLayoutRecipe, selected: Bool, onClick: @escaping () -> Void) {
        self.recipe = recipe
        self.selected = selected
        self.onClick = onClick
        self.thumb = LayoutThumbView(frame: .zero, recipeID: recipe.id)
        super.init(frame: frame)
        wantsLayer = true
        let pad: CGFloat = 6
        thumb.frame = NSRect(x: pad, y: pad, width: bounds.width - pad * 2, height: 56)
        addSubview(thumb)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let t = tracking { removeTrackingArea(t) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self, userInfo: nil)
        addTrackingArea(t)
        tracking = t
    }

    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func mouseDown(with event: NSEvent) { onClick() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let bounds = self.bounds
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.75, dy: 0.75), xRadius: 9, yRadius: 9)
        if selected {
            NSColor.controlAccentColor.withAlphaComponent(dark ? 0.16 : 0.10).setFill()
        } else if hovered {
            (dark ? NSColor.white.withAlphaComponent(0.075) : NSColor.black.withAlphaComponent(0.045)).setFill()
        } else {
            (dark ? NSColor(calibratedWhite: 0.185, alpha: 1) : NSColor(calibratedWhite: 0.975, alpha: 1)).setFill()
        }
        path.fill()
        (selected ? NSColor.controlAccentColor : (dark ? NSColor.white.withAlphaComponent(0.10) : NSColor.black.withAlphaComponent(0.10))).setStroke()
        path.lineWidth = selected ? 1.6 : 1
        path.stroke()

        let titleRect = NSRect(x: 7, y: 66, width: bounds.width - 14, height: 16)
        let titleAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .semibold),
            .foregroundColor: NSColor.labelColor
        ]
        (recipe.title as NSString).draw(in: titleRect, withAttributes: titleAttr)
        let descRect = NSRect(x: 7, y: 82, width: bounds.width - 14, height: 13)
        let descAttr: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 9.5, weight: .regular),
            .foregroundColor: NSColor.secondaryLabelColor
        ]
        (recipe.desc as NSString).draw(in: descRect, withAttributes: descAttr)

        if selected {
            let badge = NSRect(x: bounds.width - 21, y: 7, width: 14, height: 14)
            NSColor.controlAccentColor.setFill()
            NSBezierPath(ovalIn: badge).fill()
            let checkAttr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 9, weight: .bold),
                .foregroundColor: NSColor.white
            ]
            ("✓" as NSString).draw(in: NSRect(x: badge.minX + 3.4, y: badge.minY + 0.5, width: 10, height: 12), withAttributes: checkAttr)
        }
    }
}

@MainActor
private final class LayoutThumbView: NSView {
    private let recipeID: String
    init(frame: NSRect, recipeID: String) {
        self.recipeID = recipeID
        super.init(frame: frame)
        wantsLayer = true
    }
    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    private func fill(_ rect: NSRect, _ color: NSColor, radius: CGFloat = 1.5) {
        color.setFill()
        if radius > 0 { NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill() }
        else { NSBezierPath(rect: rect).fill() }
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let w = bounds.width, h = bounds.height
        let bg = dark ? NSColor(calibratedWhite: 0.135, alpha: 1) : NSColor(calibratedWhite: 0.955, alpha: 1)
        let ink = dark ? NSColor.white.withAlphaComponent(0.72) : NSColor(calibratedWhite: 0.18, alpha: 0.78)
        let dim = dark ? NSColor.white.withAlphaComponent(0.30) : NSColor(calibratedWhite: 0.18, alpha: 0.28)
        let accent = NSColor.controlAccentColor.withAlphaComponent(0.85)
        fill(bounds, bg, radius: 5)

        let m: CGFloat = 9
        let iw = w - m * 2
        func titleBar(_ x: CGFloat, _ y: CGFloat, _ ww: CGFloat, _ hh: CGFloat = 5, _ c: NSColor? = nil, center: Bool = false) {
            let xx = center ? x + (iw - ww) / 2 : x
            fill(NSRect(x: xx, y: y, width: ww, height: hh), c ?? ink, radius: 1.5)
        }
        func line(_ x: CGFloat, _ y: CGFloat, _ ww: CGFloat, _ hh: CGFloat = 3, _ c: NSColor? = nil) {
            fill(NSRect(x: x, y: y, width: ww, height: hh), c ?? dim, radius: 1)
        }
        func bullet(_ x: CGFloat, _ y: CGFloat, _ ww: CGFloat, _ hh: CGFloat = 3) {
            fill(NSRect(x: x, y: y + 1, width: 3, height: 3), accent, radius: 1.5)
            line(x + 7, y + 1, ww, hh)
        }
        func imageBox(_ rect: NSRect) {
            fill(rect, accent.withAlphaComponent(0.25), radius: 3)
            (dim.withAlphaComponent(0.8)).setStroke()
            let p = NSBezierPath(roundedRect: rect, xRadius: 3, yRadius: 3)
            p.lineWidth = 0.8; p.stroke()
            let sun = NSBezierPath(ovalIn: NSRect(x: rect.maxX - 12, y: rect.minY + 4, width: 4, height: 4))
            accent.setFill(); sun.fill()
            let hill = NSBezierPath()
            hill.move(to: NSPoint(x: rect.minX + 4, y: rect.maxY - 4))
            hill.line(to: NSPoint(x: rect.midX - 4, y: rect.midY + 3))
            hill.line(to: NSPoint(x: rect.midX + 3, y: rect.maxY - 9))
            hill.line(to: NSPoint(x: rect.maxX - 4, y: rect.maxY - 4))
            hill.close()
            accent.withAlphaComponent(0.55).setFill(); hill.fill()
        }

        switch recipeID {
        case "cover":
            titleBar(m, h * 0.32, iw * 0.52, 7, center: true)
            line(m + iw * 0.28, h * 0.32 + 13, iw * 0.44, 3)
            line(m + iw * 0.36, h * 0.32 + 21, iw * 0.28, 2)
        case "center":
            titleBar(m, h * 0.33, iw * 0.48, 6, center: true)
            line(m + iw * 0.30, h * 0.33 + 13, iw * 0.40, 3)
        case "two-cols", "two-cols-header":
            var y = m + 1
            if recipeID == "two-cols-header" {
                titleBar(m, y, iw * 0.46, 5)
                y += 11
            }
            let colW = (iw - 10) / 2
            for c in 0..<2 {
                let x = m + CGFloat(c) * (colW + 10)
                if recipeID == "two-cols" { titleBar(x, y, colW * 0.45, 4, accent) }
                for k in 0..<3 {
                    line(x, y + 11 + CGFloat(k) * 8, colW * (k == 2 ? 0.65 : 0.92), 3)
                }
            }
            if recipeID == "two-cols" { titleBar(m, m + 1, iw * 0.42, 5) }
        case "image-right":
            titleBar(m, m + 1, iw * 0.45, 5)
            for k in 0..<3 { bullet(m, m + 13 + CGFloat(k) * 10, iw * 0.36, 3) }
            imageBox(NSRect(x: m + iw * 0.52, y: m + 8, width: iw * 0.46, height: h - m * 2 - 12))
        case "image-left":
            titleBar(m, m + 1, iw * 0.45, 5)
            imageBox(NSRect(x: m, y: m + 9, width: iw * 0.44, height: h - m * 2 - 12))
            for k in 0..<3 { bullet(m + iw * 0.52, m + 14 + CGFloat(k) * 10, iw * 0.36, 3) }
        case "quote":
            let qAttr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 23, weight: .bold),
                .foregroundColor: accent
            ]
            ("“" as NSString).draw(at: NSPoint(x: m + iw * 0.13, y: h * 0.14), withAttributes: qAttr)
            line(m + iw * 0.26, h * 0.39, iw * 0.52, 4)
            line(m + iw * 0.32, h * 0.39 + 10, iw * 0.38, 3)
            line(m + iw * 0.38, h * 0.39 + 19, iw * 0.24, 2, dim)
        case "fact":
            let fAttr: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 19, weight: .heavy),
                .foregroundColor: accent
            ]
            ("42%" as NSString).draw(at: NSPoint(x: m + iw * 0.28, y: h * 0.22), withAttributes: fAttr)
            line(m + iw * 0.28, h * 0.66, iw * 0.44, 3)
        case "big-points":
            titleBar(m, m + 1, iw * 0.42, 5)
            for k in 0..<3 {
                fill(NSRect(x: m, y: m + 16 + CGFloat(k) * 12, width: 5, height: 5), accent, radius: 2.5)
                line(m + 11, m + 17 + CGFloat(k) * 12, iw * (k == 1 ? 0.72 : 0.88), 4)
            }
        case "section":
            fill(NSRect(x: m, y: m + 3, width: 3, height: h - m * 2 - 6), accent, radius: 1.5)
            titleBar(m + 11, h * 0.34, iw * 0.50, 7)
            line(m + 11, h * 0.34 + 13, iw * 0.32, 3)
        case "end":
            titleBar(m, h * 0.34, iw * 0.38, 7, center: true)
            line(m + iw * 0.34, h * 0.34 + 14, iw * 0.32, 3)
        case "statement":
            line(m + iw * 0.18, h * 0.36, iw * 0.64, 5, ink)
            line(m + iw * 0.26, h * 0.36 + 12, iw * 0.48, 4, ink)
            line(m + iw * 0.36, h * 0.36 + 24, iw * 0.28, 3)
        case "full":
            imageBox(bounds.insetBy(dx: 4, dy: 4))
        case "intro":
            fill(NSRect(x: m, y: m + 2, width: 3, height: h - m * 2 - 4), accent, radius: 1.5)
            titleBar(m + 10, m + 5, iw * 0.42, 6)
            line(m + 10, m + 18, iw * 0.60, 3)
            line(m + 10, m + 27, iw * 0.48, 3)
        case "iframe", "iframe-left", "iframe-right":
            if recipeID == "iframe" {
                let r = bounds.insetBy(dx: 7, dy: 7)
                fill(r, accent.withAlphaComponent(0.13), radius: 4)
                let p = NSBezierPath(roundedRect: r, xRadius: 4, yRadius: 4)
                accent.withAlphaComponent(0.6).setStroke(); p.lineWidth = 1; p.stroke()
                fill(NSRect(x: r.minX + 8, y: r.minY + 8, width: r.width * 0.55, height: 4), accent.withAlphaComponent(0.55), radius: 2)
            } else {
                let iw2 = iw * 0.46
                let r = NSRect(x: recipeID == "iframe-left" ? m : m + iw - iw2, y: m + 5, width: iw2, height: h - m * 2 - 8)
                fill(r, accent.withAlphaComponent(0.13), radius: 3)
                let p = NSBezierPath(roundedRect: r, xRadius: 3, yRadius: 3)
                accent.withAlphaComponent(0.55).setStroke(); p.lineWidth = 0.9; p.stroke()
                let tx = recipeID == "iframe-left" ? m + iw2 + 9 : m
                titleBar(tx, m + 5, iw * 0.3, 4)
                for k in 0..<3 { line(tx, m + 18 + CGFloat(k) * 9, iw * 0.38, 3) }
            }
        default: // default / unknown
            titleBar(m, m + 1, iw * 0.46, 5)
            for k in 0..<3 { bullet(m, m + 14 + CGFloat(k) * 10, iw * 0.80, 3) }
        }
    }
}
