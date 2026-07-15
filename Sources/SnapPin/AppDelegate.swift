import AppKit
import Carbon
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let historyStore = HistoryStore()
    private lazy var captureCoordinator: CaptureCoordinator = {
        let coordinator = CaptureCoordinator()
        coordinator.delegate = self
        return coordinator
    }()

    private var statusItem: NSStatusItem?
    private var launchAtLoginItem: NSMenuItem?
    private var captureHotKey: GlobalHotKey?
    private var historyHotKey: GlobalHotKey?
    private var pins: [PinWindowController] = []
    private var historyWindow: HistoryWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        configureStatusItem()
        configureHotKeys()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func configureStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(
                systemSymbolName: "rectangle.on.rectangle.angled",
                accessibilityDescription: "SnapPin"
            )
            button.toolTip = "SnapPin"
        }

        let menu = NSMenu()
        menu.delegate = self
        let captureItem = menu.addItem(
            withTitle: "範囲を撮影してピン留め",
            action: #selector(beginCapture),
            keyEquivalent: "2"
        )
        captureItem.target = self
        captureItem.keyEquivalentModifierMask = [.command, .option]

        let historyItem = menu.addItem(
            withTitle: "履歴を表示",
            action: #selector(showHistory),
            keyEquivalent: "h"
        )
        historyItem.target = self
        historyItem.keyEquivalentModifierMask = [.command, .option]

        menu.addItem(NSMenuItem.separator())
        let launchAtLoginItem = menu.addItem(
            withTitle: "Macログイン時に自動起動",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLoginItem.target = self
        self.launchAtLoginItem = launchAtLoginItem
        updateLaunchAtLoginItem()

        let helpItem = menu.addItem(withTitle: "使い方", action: #selector(showHelp), keyEquivalent: "")
        helpItem.target = self
        menu.addItem(NSMenuItem.separator())
        let quitItem = menu.addItem(withTitle: "SnapPinを終了", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        item.menu = menu
        statusItem = item
    }

    private func configureHotKeys() {
        let modifiers = UInt32(cmdKey | optionKey)
        captureHotKey = GlobalHotKey(
            keyCode: UInt32(kVK_ANSI_2),
            modifiers: modifiers,
            identifier: 1
        ) { [weak self] in
            self?.beginCapture()
        }
        historyHotKey = GlobalHotKey(
            keyCode: UInt32(kVK_ANSI_H),
            modifiers: modifiers,
            identifier: 2
        ) { [weak self] in
            self?.showHistory()
        }
    }

    @objc private func beginCapture() {
        captureCoordinator.beginCapture()
    }

    @objc private func showHistory() {
        historyWindow?.close()
        let controller = HistoryWindowController(store: historyStore) { [weak self] image in
            self?.showPin(image, saveToHistory: false)
        }
        historyWindow = controller
        controller.showWindow(nil)
        controller.window?.center()
        controller.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func showHelp() {
        let alert = NSAlert()
        alert.messageText = "SnapPinの使い方"
        alert.informativeText = "⌥⌘2で撮影を始め、残したい範囲をドラッグします。\n\nピンはドラッグで移動、端や角のドラッグまたはスクロールで拡大・縮小できます。クリックして青い枠が出たピンは、DeleteまたはBackspaceキーで閉じられます。右クリックからコピー・保存・文字読み取りもできます。\n\n⌥⌘Hで履歴を開けます。⌘キーまたはShiftキーを使って複数の画像を選び、「選んだ画像を保存」から指定したフォルダへまとめて保存できます。"
        alert.addButton(withTitle: "閉じる")
        alert.runModal()
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp

        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .notRegistered:
                guard isInstalledInApplicationsFolder else {
                    showError(
                        title: "先にSnapPinを移動してください",
                        message: "SnapPin.appを「アプリケーション」フォルダへ移動し、開き直してから自動起動をオンにしてください。"
                    )
                    updateLaunchAtLoginItem()
                    return
                }
                try service.register()
                if service.status == .requiresApproval {
                    try showLaunchAtLoginApproval()
                }
            case .requiresApproval:
                try showLaunchAtLoginApproval()
            case .notFound:
                showError(
                    title: "自動起動を設定できませんでした",
                    message: "SnapPin.appを「アプリケーション」フォルダへ移動し、開き直してからもう一度お試しください。"
                )
            @unknown default:
                showError(
                    title: "自動起動の状態を確認できませんでした",
                    message: "SnapPinを開き直してから、もう一度お試しください。"
                )
            }
        } catch {
            showError(
                title: "自動起動を変更できませんでした",
                message: "\(error.localizedDescription)\n\nうまくいかない場合は、システム設定の「一般」→「ログイン項目と機能拡張」からSnapPinを追加してください。"
            )
        }

        updateLaunchAtLoginItem()
    }

    private func updateLaunchAtLoginItem() {
        guard let launchAtLoginItem else { return }

        switch SMAppService.mainApp.status {
        case .enabled:
            launchAtLoginItem.title = "Macログイン時に自動起動"
            launchAtLoginItem.state = .on
            launchAtLoginItem.isEnabled = true
        case .requiresApproval:
            launchAtLoginItem.title = "Macログイン時に自動起動（許可が必要）"
            launchAtLoginItem.state = .mixed
            launchAtLoginItem.isEnabled = true
        case .notRegistered:
            launchAtLoginItem.title = "Macログイン時に自動起動"
            launchAtLoginItem.state = .off
            launchAtLoginItem.isEnabled = true
        case .notFound:
            launchAtLoginItem.title = "Macログイン時に自動起動（利用できません）"
            launchAtLoginItem.state = .off
            launchAtLoginItem.isEnabled = false
        @unknown default:
            launchAtLoginItem.title = "Macログイン時に自動起動（状態不明）"
            launchAtLoginItem.state = .off
            launchAtLoginItem.isEnabled = false
        }
    }

    private func showLaunchAtLoginApproval() throws {
        let alert = NSAlert()
        alert.messageText = "Macの許可が必要です"
        alert.informativeText = "システム設定の「一般」→「ログイン項目と機能拡張」でSnapPinを許可してください。"
        alert.addButton(withTitle: "システム設定を開く")
        alert.addButton(withTitle: "自動起動を解除")
        alert.addButton(withTitle: "あとで")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            SMAppService.openSystemSettingsLoginItems()
        case .alertSecondButtonReturn:
            try SMAppService.mainApp.unregister()
        default:
            break
        }
    }

    private var isInstalledInApplicationsFolder: Bool {
        let appPath = Bundle.main.bundleURL.resolvingSymlinksInPath().standardizedFileURL.path
        return appPath.hasPrefix("/Applications/")
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    private func showPin(_ image: NSImage, saveToHistory: Bool) {
        let controller = PinWindowController(image: image)
        controller.delegate = self
        pins.append(controller)
        controller.show()

        guard saveToHistory else { return }
        do {
            try historyStore.save(image)
        } catch {
            showError(title: "履歴へ保存できませんでした", message: error.localizedDescription)
        }
    }

    private func showError(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}

extension AppDelegate: CaptureCoordinatorDelegate {
    func captureCoordinator(_ coordinator: CaptureCoordinator, didCapture image: NSImage) {
        showPin(image, saveToHistory: true)
    }

    func captureCoordinator(_ coordinator: CaptureCoordinator, didFail message: String) {
        showError(title: "撮影を開始できませんでした", message: message)
    }
}

extension AppDelegate: PinWindowControllerDelegate {
    func pinWindowDidClose(_ controller: PinWindowController) {
        pins.removeAll { $0 === controller }
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        updateLaunchAtLoginItem()
    }
}
