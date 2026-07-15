import AppKit

final class HistoryWindowController: NSWindowController {
    private let store: HistoryStore
    private let onRestore: (NSImage) -> Void
    private let titleLabel = NSTextField(labelWithString: "履歴")
    private let selectionLabel = NSTextField(labelWithString: "画像を選んでください（⌘またはShiftキーで複数選択できます）")
    private let tableView = NSTableView()
    private lazy var exportButton: NSButton = {
        let button = NSButton(title: "選んだ画像を保存", target: self, action: #selector(exportSelected))
        button.bezelStyle = .rounded
        button.isEnabled = false
        return button
    }()
    private var entries: [HistoryStore.Entry] = []

    private lazy var dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale.current
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter
    }()

    init(store: HistoryStore, onRestore: @escaping (NSImage) -> Void) {
        self.store = store
        self.onRestore = onRestore

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 480),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "スクリーンショット履歴"
        window.minSize = NSSize(width: 460, height: 320)
        window.isReleasedWhenClosed = false

        super.init(window: window)
        configureContent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        reloadEntries()
        super.showWindow(sender)
        window?.center()
        window?.makeKeyAndOrderFront(sender)
    }

    func reloadEntries() {
        do {
            entries = try store.loadEntries()
            titleLabel.stringValue = "履歴（\(entries.count)件）"
            tableView.reloadData()
            tableView.deselectAll(nil)
            updateSelectionDisplay()
        } catch {
            entries = []
            tableView.reloadData()
            titleLabel.stringValue = "履歴"
            updateSelectionDisplay()
            showError(message: "履歴を読み込めませんでした。", error: error)
        }
    }

    private func configureContent() {
        guard let contentView = window?.contentView else { return }

        let clearButton = NSButton(title: "全削除", target: self, action: #selector(confirmRemoveAll))
        clearButton.bezelStyle = .rounded

        titleLabel.font = .boldSystemFont(ofSize: 18)
        titleLabel.setContentHuggingPriority(.defaultHigh, for: .horizontal)

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        spacer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let header = NSStackView(views: [titleLabel, spacer, exportButton, clearButton])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 12
        header.translatesAutoresizingMaskIntoConstraints = false

        selectionLabel.font = .systemFont(ofSize: 13)
        selectionLabel.textColor = .secondaryLabelColor
        selectionLabel.translatesAutoresizingMaskIntoConstraints = false

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("history"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.rowHeight = 108
        tableView.intercellSpacing = NSSize(width: 0, height: 8)
        tableView.allowsMultipleSelection = true
        tableView.allowsEmptySelection = true
        tableView.selectionHighlightStyle = .regular
        tableView.dataSource = self
        tableView.delegate = self

        let scrollView = NSScrollView()
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.documentView = tableView

        contentView.addSubview(header)
        contentView.addSubview(selectionLabel)
        contentView.addSubview(scrollView)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            header.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            header.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -20),

            selectionLabel.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            selectionLabel.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 20),
            selectionLabel.trailingAnchor.constraint(lessThanOrEqualTo: contentView.trailingAnchor, constant: -20),

            scrollView.topAnchor.constraint(equalTo: selectionLabel.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 12),
            scrollView.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -12),
            scrollView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        ])
    }

    private func updateSelectionDisplay() {
        let selectedCount = tableView.selectedRowIndexes.count
        exportButton.isEnabled = selectedCount > 0

        if entries.isEmpty {
            selectionLabel.stringValue = "保存されたスクリーンショットはありません"
        } else if selectedCount == 0 {
            selectionLabel.stringValue = "画像を選んでください（⌘またはShiftキーで複数選択できます）"
        } else {
            selectionLabel.stringValue = "\(selectedCount)枚を選択中"
        }
    }

    @objc private func exportSelected() {
        let selectedEntries = tableView.selectedRowIndexes.compactMap { index in
            entries.indices.contains(index) ? entries[index] : nil
        }

        guard !selectedEntries.isEmpty else {
            showMessage(
                title: "保存する画像を選んでください",
                message: "一覧の画像をクリックして選びます。⌘キーを押しながらクリックすると、複数選べます。"
            )
            return
        }

        guard let window else { return }
        let panel = NSOpenPanel()
        panel.title = "画像を保存するフォルダを選ぶ"
        panel.message = "選んだ\(selectedEntries.count)枚の画像を保存する場所を選んでください。"
        panel.prompt = "このフォルダに保存"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true

        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let directoryURL = panel.url else { return }
            self?.save(selectedEntries, to: directoryURL)
        }
    }

    private func save(_ selectedEntries: [HistoryStore.Entry], to directoryURL: URL) {
        let result = store.export(selectedEntries, to: directoryURL)

        if result.failures.isEmpty {
            showMessage(
                title: "\(result.savedURLs.count)枚の画像を保存しました",
                message: "保存先：\(directoryURL.path)"
            )
            return
        }

        let failureDetails = result.failures.prefix(5).map {
            "・\(dateFormatter.string(from: $0.entry.modifiedAt))：\($0.error.localizedDescription)"
        }
        let remainingCount = result.failures.count - failureDetails.count
        let remainingText = remainingCount > 0 ? "\nほか\(remainingCount)枚" : ""
        showMessage(
            title: "一部の画像を保存できませんでした",
            message: "保存できた画像：\(result.savedURLs.count)枚\n保存できなかった画像：\(result.failures.count)枚\n\n\(failureDetails.joined(separator: "\n"))\(remainingText)",
            style: .warning
        )
    }

    @objc private func confirmRemoveAll() {
        guard let window else { return }

        let alert = NSAlert()
        alert.messageText = "履歴をすべて削除しますか？"
        alert.informativeText = "この操作は取り消せません。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "全削除")
        alert.addButton(withTitle: "キャンセル")
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            self?.removeAll()
        }
    }

    private func removeAll() {
        do {
            try store.removeAll()
            reloadEntries()
        } catch {
            showError(message: "履歴を削除できませんでした。", error: error)
        }
    }

    private func showError(message: String, error: Error) {
        showMessage(title: message, message: error.localizedDescription, style: .warning)
    }

    private func showMessage(title: String, message: String, style: NSAlert.Style = .informational) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = style
        alert.addButton(withTitle: "OK")

        if let window, window.isVisible {
            alert.beginSheetModal(for: window)
        } else {
            alert.runModal()
        }
    }
}

extension HistoryWindowController: NSTableViewDataSource, NSTableViewDelegate {
    func numberOfRows(in tableView: NSTableView) -> Int {
        entries.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard entries.indices.contains(row) else { return nil }
        let entry = entries[row]
        return HistoryRowView(
            image: entry.image,
            dateText: dateFormatter.string(from: entry.modifiedAt),
            onRestore: { [weak self] image in
                self?.onRestore(image)
            }
        )
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        updateSelectionDisplay()
    }
}

private final class HistoryRowView: NSView {
    private let image: NSImage?
    private let onRestore: (NSImage) -> Void

    init(image: NSImage?, dateText: String, onRestore: @escaping (NSImage) -> Void) {
        self.image = image
        self.onRestore = onRestore
        super.init(frame: .zero)
        configure(image: image, dateText: dateText)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func configure(image: NSImage?, dateText: String) {
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.separatorColor.cgColor

        let imageView = NSImageView()
        imageView.image = image
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageFrameStyle = .grayBezel
        imageView.translatesAutoresizingMaskIntoConstraints = false

        let dateLabel = NSTextField(labelWithString: dateText)
        dateLabel.font = .systemFont(ofSize: 13)
        dateLabel.textColor = .secondaryLabelColor

        let restoreButton = NSButton(title: "復元", target: self, action: #selector(restoreImage))
        restoreButton.bezelStyle = .rounded
        restoreButton.isEnabled = image != nil

        let details = NSStackView(views: [dateLabel, restoreButton])
        details.orientation = .vertical
        details.alignment = .leading
        details.spacing = 12

        let content = NSStackView(views: [imageView, details])
        content.orientation = .horizontal
        content.alignment = .centerY
        content.spacing = 16
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)

        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            content.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -10),
            content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            imageView.widthAnchor.constraint(equalToConstant: 150),
            imageView.heightAnchor.constraint(equalToConstant: 86),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 390)
        ])
    }

    @objc private func restoreImage() {
        guard let image else { return }
        onRestore(image)
    }
}
