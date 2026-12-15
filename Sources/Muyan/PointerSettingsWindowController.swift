import AppKit

/// Live editor for the custom laser/pointer appearance (shape, size, colors,
/// border, shadow). Persists to UserDefaults via AppModel.setCustomLaserStyle.
@MainActor
final class PointerSettingsWindowController: NSWindowController {
    private let panel: NSPanel
    private let shapePopup = NSPopUpButton()
    private let colorWell = NSColorWell()
    private let sizeSlider = NSSlider(value: 30, minValue: 8, maxValue: 80, target: nil, action: nil)
    private let sizeLabel = NSTextField(labelWithString: "30 px")
    private let borderSlider = NSSlider(value: 4, minValue: 0, maxValue: 12, target: nil, action: nil)
    private let borderLabel = NSTextField(labelWithString: "4 px")
    private let borderColorWell = NSColorWell()
    private let shadowCheck = NSButton(checkboxWithTitle: L10n.t("阴影", "Shadow"), target: nil, action: nil)
    private let preview = PointerPreviewView()

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 430, height: 470),
                        styleMask: [.titled, .closable, .utilityWindow],
                        backing: .buffered, defer: false)
        panel.title = L10n.t("自定义激光外观", "Custom Laser Appearance")
        panel.isFloatingPanel = true
        panel.isReleasedWhenClosed = false
        panel.center()
        super.init(window: panel)
        buildUI()
        loadConfig()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func buildUI() {
        let root = NSView()
        panel.contentView = root

        let shapes = [(L10n.t("圆点", "Dot"), "dot"), (L10n.t("圆环", "Ring"), "ring"),
                      (L10n.t("靶心", "Target"), "target"), (L10n.t("方形", "Square"), "square")]
        for (title, id) in shapes {
            shapePopup.addItem(withTitle: title)
            shapePopup.lastItem?.representedObject = id
        }
        shapePopup.target = self
        shapePopup.action = #selector(changed)
        colorWell.target = self
        colorWell.action = #selector(changed)
        borderColorWell.target = self
        borderColorWell.action = #selector(changed)
        sizeSlider.target = self
        sizeSlider.action = #selector(changed)
        borderSlider.target = self
        borderSlider.action = #selector(changed)
        shadowCheck.target = self
        shadowCheck.action = #selector(changed)
        for v in [shapePopup, sizeSlider, borderSlider, colorWell, borderColorWell, shadowCheck] {
            v.translatesAutoresizingMaskIntoConstraints = false
        }
        sizeLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        borderLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)

        let previewHost = NSView()
        previewHost.wantsLayer = true
        previewHost.layer?.backgroundColor = NSColor(calibratedWhite: 0.10, alpha: 1).cgColor
        previewHost.layer?.cornerRadius = 10
        preview.translatesAutoresizingMaskIntoConstraints = false
        previewHost.addSubview(preview)

        func row(_ label: String, _ controls: [NSView]) -> NSStackView {
            let l = NSTextField(labelWithString: label)
            l.font = .systemFont(ofSize: 12)
            l.textColor = .secondaryLabelColor
            l.widthAnchor.constraint(equalToConstant: 78).isActive = true
            let stack = NSStackView(views: controls)
            stack.orientation = .horizontal
            stack.alignment = .centerY
            stack.spacing = 8
            let r = NSStackView(views: [l, stack])
            r.orientation = .horizontal
            r.alignment = .centerY
            r.spacing = 8
            return r
        }

        let sizeRow = row(L10n.t("大小", "Size"), [sizeSlider, sizeLabel])
        sizeSlider.widthAnchor.constraint(equalToConstant: 180).isActive = true
        let borderRow = row(L10n.t("边框粗细", "Border"), [borderSlider, borderLabel])
        borderSlider.widthAnchor.constraint(equalToConstant: 180).isActive = true

        let reset = NSButton(title: L10n.t("恢复默认", "Reset"), target: self, action: #selector(resetDefaults))
        let done = NSButton(title: L10n.t("完成", "Done"), target: self, action: #selector(closePanel))
        done.keyEquivalent = "\r"
        let footer = NSStackView(views: [reset, NSView(), done])
        footer.orientation = .horizontal

        let stack = NSStackView(views: [
            row(L10n.t("形状", "Shape"), [shapePopup]),
            row(L10n.t("颜色", "Color"), [colorWell]),
            sizeRow,
            row(L10n.t("边框颜色", "Border Color"), [borderColorWell]),
            borderRow,
            row("", [shadowCheck]),
            previewHost,
            footer,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 16),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 18),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -18),
            stack.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -14),
            previewHost.widthAnchor.constraint(equalTo: stack.widthAnchor),
            previewHost.heightAnchor.constraint(equalToConstant: 150),
            preview.centerXAnchor.constraint(equalTo: previewHost.centerXAnchor),
            preview.centerYAnchor.constraint(equalTo: previewHost.centerYAnchor),
            preview.widthAnchor.constraint(equalTo: previewHost.widthAnchor),
            preview.heightAnchor.constraint(equalTo: previewHost.heightAnchor),
            footer.widthAnchor.constraint(equalTo: stack.widthAnchor),
        ])
    }

    private func loadConfig() {
        let c = AppModel.shared.laserCustomConfig
        if let shape = c["shape"] as? String, let i = shapePopup.itemArray.firstIndex(where: { ($0.representedObject as? String) == shape }) {
            shapePopup.selectItem(at: i)
        }
        colorWell.color = NSColor(hexString: c["color"] as? String ?? "#ff3b30") ?? .systemRed
        borderColorWell.color = NSColor(hexString: c["borderColor"] as? String ?? "#ff3b30") ?? .systemRed
        sizeSlider.doubleValue = (c["size"] as? NSNumber)?.doubleValue ?? 30
        borderSlider.doubleValue = (c["borderWidth"] as? NSNumber)?.doubleValue ?? 4
        shadowCheck.state = (c["shadow"] as? Bool ?? false) ? .on : .off
        refreshPreview()
    }

    private func currentConfig() -> [String: Any] {
        let shape = (shapePopup.selectedItem?.representedObject as? String) ?? "ring"
        return [
            "shape": shape,
            "color": colorWell.color.hexString,
            "size": Int(sizeSlider.doubleValue.rounded()),
            "borderWidth": Int(borderSlider.doubleValue.rounded()),
            "borderColor": borderColorWell.color.hexString,
            "shadow": shadowCheck.state == .on,
        ]
    }

    private func refreshPreview() {
        let c = currentConfig()
        sizeLabel.stringValue = "\(c["size"] ?? 30) px"
        borderLabel.stringValue = "\(c["borderWidth"] ?? 4) px"
        preview.config = c
        preview.needsDisplay = true
    }

    @objc private func changed() {
        refreshPreview()
        AppModel.shared.setCustomLaserStyle(currentConfig())
    }

    @objc private func resetDefaults() {
        let defaults: [String: Any] = [
            "shape": "ring", "color": "#ff3b30", "size": 30,
            "borderWidth": 4, "borderColor": "#ff3b30", "shadow": false,
        ]
        AppModel.shared.setCustomLaserStyle(defaults)
        loadConfig()
    }

    @objc private func closePanel() { panel.orderOut(nil) }

    func show() {
        loadConfig()
        panel.orderFront(nil)
    }

    func refreshFromModel() {
        loadConfig()
    }
}

@MainActor
final class PointerPreviewView: NSView {
    var config: [String: Any] = [:] { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let drawSize = max(4, CGFloat((config["size"] as? NSNumber)?.doubleValue ?? 30))
        // Preview keeps actual point size but caps to 110pt.
        let s = min(drawSize, 110)
        let rect = NSRect(x: bounds.midX - s / 2, y: bounds.midY - s / 2, width: s, height: s)
        let shape = config["shape"] as? String ?? "ring"
        let color = NSColor(hexString: config["color"] as? String ?? "#ff3b30") ?? .systemRed
        let borderColor = NSColor(hexString: config["borderColor"] as? String ?? "#ff3b30") ?? .systemRed
        let bw = min(12, max(0, CGFloat((config["borderWidth"] as? NSNumber)?.doubleValue ?? 4)))
        let path: NSBezierPath
        if shape == "square" {
            path = NSBezierPath(roundedRect: rect.insetBy(dx: bw / 2, dy: bw / 2), xRadius: 3, yRadius: 3)
        } else {
            path = NSBezierPath(ovalIn: rect.insetBy(dx: bw / 2, dy: bw / 2))
        }
        NSGraphicsContext.saveGraphicsState()
        if config["shadow"] as? Bool == true {
            let sh = NSShadow()
            sh.shadowBlurRadius = 10
            sh.shadowOffset = .zero
            sh.shadowColor = NSColor.black.withAlphaComponent(0.6)
            sh.set()
        }
        if shape == "ring" {
            borderColor.setStroke()
            path.lineWidth = bw
            path.stroke()
        } else if shape == "target" {
            borderColor.setStroke()
            path.lineWidth = bw
            path.stroke()
            let dot = NSBezierPath(ovalIn: NSRect(x: bounds.midX - s * 0.17, y: bounds.midY - s * 0.17,
                                                  width: s * 0.34, height: s * 0.34))
            color.setFill()
            dot.fill()
        } else {
            color.setFill()
            path.fill()
            if bw > 0 {
                borderColor.setStroke()
                path.lineWidth = bw
                path.stroke()
            }
        }
        NSGraphicsContext.restoreGraphicsState()
    }
}

private extension NSColor {
    convenience init?(hexString: String) {
        var s = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = Int(s, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat((v >> 16) & 0xff) / 255.0,
                  green: CGFloat((v >> 8) & 0xff) / 255.0,
                  blue: CGFloat(v & 0xff) / 255.0,
                  alpha: 1)
    }

    var hexString: String {
        guard let c = usingColorSpace(.sRGB) else { return "#ff3b30" }
        return String(format: "#%02x%02x%02x",
                      Int((c.redComponent * 255).rounded()),
                      Int((c.greenComponent * 255).rounded()),
                      Int((c.blueComponent * 255).rounded()))
    }
}
