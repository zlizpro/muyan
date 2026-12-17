import AppKit

/// First-run editing guide (non-modal). Shown once when the first Markdown
/// document opens; explains the three visible entry points of the simple editor.
@MainActor
final class EditingGuidePanel: NSWindowController, NSWindowDelegate {
    static let seenKey = "muyan.hasSeenEditingGuide"
    var onExample: (() -> Void)?

    init(onExample: (() -> Void)? = nil) {
        self.onExample = onExample
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 250),
            styleMask: [.titled, .closable, .utilityWindow],
            backing: .buffered, defer: false)
        panel.title = L10n.t("三步开始", "Get started in 3 steps")
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.center()
        super.init(window: panel)

        let root = NSView()
        panel.contentView = root

        let title = NSTextField(labelWithString: L10n.t("欢迎使用幕演", "Welcome to Muyan"))
        title.font = .systemFont(ofSize: 17, weight: .semibold)

        let steps = NSTextField(wrappingLabelWithString: L10n.t(
            "1. 左边是页面列表：点「＋ 新页」增加一页，也可复制/删除/上下移动。\n\n2. 中间直接打字：选中文字会出现格式工具；顶部「＋ 插入」可加标题、列表、图片等。\n\n3. 顶部可改本页布局、背景、换页；点「文档设置…」改主题和画幅。写好了点右上角「开始演示」。\n\n提示：设置块默认折叠；想直接看/改源码，在「显示 → 折叠设置块」关闭即可。",
            "1. Left lists your slides: click “＋ New slide” to add one, or duplicate/delete/move them.\n\n2. Type in the middle: select text for the format bar; use “＋ Insert” on top for headings, lists, images and more.\n\n3. Top bar sets this slide’s layout, background and transition; “Deck settings…” sets theme and size. Hit “Present” when ready.\n\nTip: settings blocks are folded by default; turn off “View → Fold Settings Blocks” to edit raw source."))
        steps.font = .systemFont(ofSize: 12)
        steps.textColor = .labelColor

        let example = NSButton(title: L10n.t("打开示例演示", "Open Example"), target: self, action: #selector(examplePressed))
        example.bezelStyle = .rounded
        let start = NSButton(title: L10n.t("开始使用", "Start"), target: self, action: #selector(startPressed))
        start.bezelStyle = .rounded
        start.keyEquivalent = "\r"
        let buttons = NSStackView(views: [example, start])
        buttons.orientation = .horizontal
        buttons.spacing = 8

        let stack = NSStackView(views: [title, steps, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        root.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: root.topAnchor, constant: 20),
            stack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -22),
            steps.widthAnchor.constraint(equalToConstant: 396),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func present(on parent: NSWindow) {
        guard let win = window else { return }
        UserDefaults.standard.set(true, forKey: Self.seenKey)
        if let frame = parent.screen?.visibleFrame {
            win.setFrameOrigin(NSPoint(x: frame.midX - win.frame.width / 2,
                                       y: frame.midY - win.frame.height / 2))
        }
        parent.addChildWindow(win, ordered: .above)
        showWindow(nil)
        win.makeKey()
    }

    @objc private func examplePressed() {
        finish { [weak self] in self?.onExample?() }
    }
    @objc private func startPressed() { finish(nil) }

    private func finish(_ then: (() -> Void)?) {
        UserDefaults.standard.set(true, forKey: Self.seenKey)
        if let win = window, let parent = win.sheetParent ?? win.parent {
            parent.removeChildWindow(win)
        }
        close()
        then?()
    }

    func windowWillClose(_ notification: Notification) {
        UserDefaults.standard.set(true, forKey: Self.seenKey)
    }
}
