import AppKit

/// Unified sharing/remote entry: remote control, LAN audience page,
/// standalone HTML and .muyan data package in one place.
@MainActor
final class ShareCenterController: NSObject {
    static let shared = ShareCenterController()
    private weak var editor: EditorWindowController?
    private let popup = NSPopUpButton(frame: .zero, pullsDown: false)
    private var alert: NSAlert?

    func present(for editor: EditorWindowController) {
        guard let window = editor.window else { return }
        self.editor = editor
        let remoteOn = AppModel.shared.isRemoteControlOn
        let lanOn = editor.isLANShareActive
        let isPDF = editor.currentDocumentIsPDF
        var items: [(String, String)] = [
            ("remote", remoteOn ? L10n.t("手机遥控：关闭", "Phone Remote: Turn Off") : L10n.t("手机遥控：开启（配对码控制）", "Phone Remote: Turn On (pairing code)")),
            ("lan", L10n.t("分享到局域网（手机/电脑观众页 + 二维码）", "Share on LAN (audience page + QR)")),
        ]
        if lanOn { items.append(("lan-stop", L10n.t("停止局域网分享", "Stop LAN Share"))) }
        if !isPDF {
            items.append(("html", L10n.t("导出单文件 HTML", "Export Standalone HTML")))
        }
        items.append(("package", L10n.t("导出数据包 .muyan", "Export Data Package (.muyan)")))
        popup.removeAllItems()
        popup.addItems(withTitles: items.map(\.1))
        popup.widthAnchor.constraint(equalToConstant: 360).isActive = true

        let a = NSAlert()
        a.messageText = L10n.t("分享中心", "Share Center")
        let status = L10n.t("手机遥控：\(remoteOn ? "已开启" : "未开启") · 局域网分享：\(lanOn ? "已开启" : "未开启")",
                             "Phone Remote: \(remoteOn ? "On" : "Off") · LAN Share: \(lanOn ? "On" : "Off")")
        a.informativeText = status + "\n" + L10n.t("选择一种方式后继续", "Choose a method to continue")
        a.accessoryView = popup
        a.addButton(withTitle: L10n.t("继续", "Continue"))
        a.addButton(withTitle: L10n.t("取消", "Cancel"))
        self.alert = a
        a.beginSheetModal(for: window) { [weak self] resp in
            guard resp == .alertFirstButtonReturn, let self, let editor = self.editor else { return }
            let key = items[self.popup.indexOfSelectedItem].0
            switch key {
            case "remote":
                AppModel.shared.toggleRemoteControl()
            case "lan":
                editor.presentLANShare()
            case "lan-stop":
                editor.stopLANShare()
            case "html":
                editor.presentExportStandaloneHTML()
            case "package":
                AppModel.shared.showExportDataPackagePanel()
            default: break
            }
        }
    }
}
