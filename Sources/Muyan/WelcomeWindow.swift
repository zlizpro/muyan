import AppKit
import Foundation

/// First-run welcome window: three obvious entry points (new / open / example),
/// plus a "don't show again" switch. Shown only when the app starts with no
/// document and the flag has not been set.
@MainActor
final class WelcomeWindowController: NSWindowController, NSWindowDelegate {
    private(set) var recentCount = 0
    private var recentPaths: [String] = []

    var onNew: (() -> Void)?
    var onOpen: (() -> Void)?
    var onExample: (() -> Void)?


    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 448),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = L10n.t("欢迎使用幕演", "Welcome to Muyan")
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isMovableByWindowBackground = true
        window.center()
        super.init(window: window)
        window.delegate = self
        build()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    private func build() {
        guard let content = window?.contentView else { return }

        let icon = NSImageView()
        icon.image = NSApp.applicationIconImage
        icon.imageScaling = .scaleProportionallyUpOrDown
        icon.translatesAutoresizingMaskIntoConstraints = false

        let title = NSTextField(labelWithString: "幕演")
        title.font = .systemFont(ofSize: 30, weight: .bold)
        title.alignment = .center

        let subtitle = NSTextField(labelWithString: L10n.t(
            "本地 Markdown 演示 · 边写边播 · 100% 离线",
            "Local-first Markdown slides · write and present · fully offline"))
        subtitle.font = .systemFont(ofSize: 13)
        subtitle.textColor = .secondaryLabelColor
        subtitle.alignment = .center

        let newButton = makeButton(
            L10n.t("新建演示…", "New Presentation…"),
            action: #selector(newTapped), keyEquivalent: "\r")
        newButton.bezelColor = .controlAccentColor
        let openButton = makeButton(L10n.t("打开文件夹…", "Open Folder…"), action: #selector(openTapped))
        let exampleButton = makeButton(L10n.t("先看看内置示例", "Open the built-in example"), action: #selector(exampleTapped))
        let libraryButton = NSButton(title: L10n.t("浏览演示库…", "Browse deck library…"),
                                     target: self, action: #selector(libraryTapped))
        libraryButton.bezelStyle = .inline
        libraryButton.font = .systemFont(ofSize: 12)
        libraryButton.contentTintColor = .secondaryLabelColor

        // Recent decks: the visible answer to "where are my other files?"
        var views: [NSView] = [icon, title, subtitle, newButton, openButton, exampleButton, libraryButton]
        let recents = RecentFiles.paths().filter { FileManager.default.fileExists(atPath: $0) }
        recentCount = min(recents.count, 5)
        if !recents.isEmpty {
            let recentTitle = NSTextField(labelWithString: L10n.t("最近演示", "Recent decks"))
            recentTitle.font = .systemFont(ofSize: 11, weight: .semibold)
            recentTitle.textColor = .secondaryLabelColor
            views.append(recentTitle)
            recentPaths = Array(recents.prefix(5))
            for (index, path) in recentPaths.enumerated() {
                let name = (path as NSString).lastPathComponent
                let folder = ((path as NSString).deletingLastPathComponent as NSString).abbreviatingWithTildeInPath
                let row = NSButton(title: "", target: self, action: #selector(recentTapped(_:)))
                row.isBordered = false
                row.alignment = .left
                row.attributedTitle = NSAttributedString(
                    string: "\(name)    \(folder)",
                    attributes: [.font: NSFont.systemFont(ofSize: 12),
                                 .foregroundColor: NSColor.labelColor])
                row.toolTip = path
                row.tag = index
                row.widthAnchor.constraint(equalToConstant: 420).isActive = true
                views.append(row)
            }
            window?.setContentSize(NSSize(width: 560, height: 448 + CGFloat(recentCount) * 26 + 34))
        }

        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 12
        stack.setCustomSpacing(16, after: subtitle)
        stack.setCustomSpacing(6, after: newButton)
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)

        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 72),
            icon.heightAnchor.constraint(equalToConstant: 72),
            newButton.widthAnchor.constraint(equalToConstant: 320),
            openButton.widthAnchor.constraint(equalToConstant: 320),
            exampleButton.widthAnchor.constraint(equalToConstant: 320),
            stack.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: content.centerYAnchor, constant: 6),
        ])
    }

    private func makeButton(_ title: String, action: Selector, keyEquivalent: String = "") -> NSButton {
        let button = NSButton(title: title, target: self, action: action)
        button.bezelStyle = .rounded
        button.controlSize = .large
        button.keyEquivalent = keyEquivalent
        return button
    }

    // MARK: - actions

    @objc private func newTapped() { finish(then: onNew) }
    @objc private func openTapped() { finish(then: onOpen) }
    @objc private func exampleTapped() { finish(then: onExample) }

    @objc private func libraryTapped() {
        close()
        AppModel.shared.showLibrary()
    }

    @objc private func recentTapped(_ sender: NSButton) {
        guard recentPaths.indices.contains(sender.tag) else { return }
        let path = recentPaths[sender.tag]
        close()
        AppModel.shared.openPath(path)
    }

    func debugRecentCount() -> Int { recentCount }

    private func finish(then action: (() -> Void)?) {
        close()
        action?()
    }

    func windowWillClose(_ notification: Notification) {
        AppModel.shared.welcomeClosed()
    }
}
