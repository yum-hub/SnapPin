import AppKit
import Vision

@MainActor
protocol PinWindowControllerDelegate: AnyObject {
    func pinWindowDidClose(_ controller: PinWindowController)
}

final class PinWindowController: NSWindowController {
    weak var delegate: PinWindowControllerDelegate?
    let image: NSImage

    init(image: NSImage) {
        self.image = image
        let initialSize = Self.initialSize(for: image.size)
        let windowAspect = Self.windowAspect(for: image.size)
        let window = PinPanel(
            contentRect: CGRect(origin: .zero, size: initialSize),
            styleMask: [.borderless, .resizable, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        super.init(window: window)

        window.level = .floating
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.acceptsMouseMovedEvents = true
        window.isMovableByWindowBackground = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.contentAspectRatio = windowAspect
        if windowAspect.width >= windowAspect.height {
            window.minSize = CGSize(width: 120, height: 120 * windowAspect.height / windowAspect.width)
        } else {
            window.minSize = CGSize(width: 120 * windowAspect.width / windowAspect.height, height: 120)
        }
        window.contentView = PinImageView(image: image, owner: self)
        window.center()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        showWindow(nil)
        window?.orderFrontRegardless()
    }

    func dismiss() {
        close()
        delegate?.pinWindowDidClose(self)
    }

    func copyImage() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.writeObjects([image])
    }

    func saveImage() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "SnapPin-\(Self.fileTimestamp()).png"
        panel.canCreateDirectories = true
        panel.begin { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            do {
                try self.pngData().write(to: url, options: .atomic)
            } catch {
                Self.showAlert(title: "保存できませんでした", message: error.localizedDescription)
            }
        }
    }

    func shareImage(from view: NSView) {
        NSSharingServicePicker(items: [image]).show(relativeTo: view.bounds, of: view, preferredEdge: .minY)
    }

    func copyRecognizedText() {
        guard let cgImage = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["ja-JP", "en-US"]
            request.usesLanguageCorrection = true

            do {
                try VNImageRequestHandler(cgImage: cgImage).perform([request])
                let text = (request.results ?? [])
                    .compactMap { $0.topCandidates(1).first?.string }
                    .joined(separator: "\n")
                DispatchQueue.main.async {
                    guard !text.isEmpty else {
                        Self.showAlert(title: "文字が見つかりませんでした", message: "画像内の文字を読み取れませんでした。")
                        return
                    }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
            } catch {
                DispatchQueue.main.async {
                    Self.showAlert(title: "文字を読み取れませんでした", message: error.localizedDescription)
                }
            }
        }
    }

    private func pngData() throws -> Data {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let data = bitmap.representation(using: .png, properties: [:]) else {
            throw PinError.cannotEncode
        }
        return data
    }

    private static func initialSize(for size: CGSize) -> CGSize {
        guard size.width > 0, size.height > 0 else { return CGSize(width: 320, height: 200) }
        let aspect = windowAspect(for: size)
        let ratio = aspect.width / aspect.height
        let maxWidth: CGFloat = 520
        let maxHeight: CGFloat = 420
        if ratio >= 1 {
            let width = min(maxWidth, maxHeight * ratio)
            return CGSize(width: width, height: width / ratio)
        }
        let height = min(maxHeight, maxWidth / ratio)
        return CGSize(width: height * ratio, height: height)
    }

    private static func windowAspect(for imageSize: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0 else {
            return CGSize(width: 16, height: 10)
        }
        // 極端に細長い画像は、操作できる余白を残すため表示窓だけを最大5:1にします。
        let ratio = max(0.2, min(5, imageSize.width / imageSize.height))
        return CGSize(width: ratio, height: 1)
    }

    private static func fileTimestamp() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }

    private static func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }
}

private enum PinError: LocalizedError {
    case cannotEncode

    var errorDescription: String? { "画像をPNG形式へ変換できませんでした。" }
}

private final class PinPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

private struct PinResizeEdges: OptionSet {
    let rawValue: Int

    static let left = PinResizeEdges(rawValue: 1 << 0)
    static let right = PinResizeEdges(rawValue: 1 << 1)
    static let bottom = PinResizeEdges(rawValue: 1 << 2)
    static let top = PinResizeEdges(rawValue: 1 << 3)
}

private final class PinImageView: NSView {
    private static let resizeHitThickness: CGFloat = 32
    private static let maximumWindowSize = CGSize(width: 1200, height: 900)

    private let image: NSImage
    private weak var owner: PinWindowController?
    private var activeResizeEdges: PinResizeEdges = []
    private var resizeStartFrame = CGRect.zero
    private var resizeStartPointer = CGPoint.zero
    private var cursorTrackingArea: NSTrackingArea?

    init(image: NSImage, owner: PinWindowController) {
        self.image = image
        self.owner = owner
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.28).cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var acceptsFirstResponder: Bool { true }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        window?.delegate = self
        updateSelectionAppearance()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let cursorTrackingArea {
            removeTrackingArea(cursorTrackingArea)
        }
        let trackingArea = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(trackingArea)
        cursorTrackingArea = trackingArea
    }

    override func resetCursorRects() {
        super.resetCursorRects()
        let horizontalThickness = horizontalResizeThickness
        let verticalThickness = verticalResizeThickness
        guard horizontalThickness > 0, verticalThickness > 0 else { return }

        let middleWidth = max(0, bounds.width - horizontalThickness * 2)
        let middleHeight = max(0, bounds.height - verticalThickness * 2)

        addCursorRect(
            CGRect(x: 0, y: verticalThickness, width: horizontalThickness, height: middleHeight),
            cursor: .resizeLeftRight
        )
        addCursorRect(
            CGRect(
                x: bounds.maxX - horizontalThickness,
                y: verticalThickness,
                width: horizontalThickness,
                height: middleHeight
            ),
            cursor: .resizeLeftRight
        )
        addCursorRect(
            CGRect(x: horizontalThickness, y: 0, width: middleWidth, height: verticalThickness),
            cursor: .resizeUpDown
        )
        addCursorRect(
            CGRect(
                x: horizontalThickness,
                y: bounds.maxY - verticalThickness,
                width: middleWidth,
                height: verticalThickness
            ),
            cursor: .resizeUpDown
        )

        let corners = [
            CGRect(x: 0, y: 0, width: horizontalThickness, height: verticalThickness),
            CGRect(
                x: bounds.maxX - horizontalThickness,
                y: 0,
                width: horizontalThickness,
                height: verticalThickness
            ),
            CGRect(
                x: 0,
                y: bounds.maxY - verticalThickness,
                width: horizontalThickness,
                height: verticalThickness
            ),
            CGRect(
                x: bounds.maxX - horizontalThickness,
                y: bounds.maxY - verticalThickness,
                width: horizontalThickness,
                height: verticalThickness
            )
        ]
        corners.forEach { addCursorRect($0, cursor: .resizeLeftRight) }
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        window.makeKey()
        window.makeFirstResponder(self)
        updateSelectionAppearance()
        let edges = resizeEdges(at: convert(event.locationInWindow, from: nil))
        guard !edges.isEmpty else {
            window.performDrag(with: event)
            return
        }

        activeResizeEdges = edges
        resizeStartFrame = window.frame
        resizeStartPointer = NSEvent.mouseLocation
    }

    override func mouseDragged(with event: NSEvent) {
        guard !activeResizeEdges.isEmpty, let window else { return }
        resizeWindow(window, pointer: NSEvent.mouseLocation)
        cursor(for: activeResizeEdges).set()
    }

    override func mouseUp(with event: NSEvent) {
        activeResizeEdges = []
        updateCursor(for: event)
    }

    override func mouseEntered(with event: NSEvent) {
        updateCursor(for: event)
    }

    override func mouseMoved(with event: NSEvent) {
        updateCursor(for: event)
    }

    override func mouseExited(with event: NSEvent) {
        if activeResizeEdges.isEmpty {
            NSCursor.arrow.set()
        } else {
            cursor(for: activeResizeEdges).set()
        }
    }

    override func cursorUpdate(with event: NSEvent) {
        updateCursor(for: event)
    }

    override func keyDown(with event: NSEvent) {
        guard event.keyCode == 51 || event.keyCode == 117 else {
            super.keyDown(with: event)
            return
        }
        owner?.dismiss()
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        dirtyRect.fill()
        guard image.size.width > 0, image.size.height > 0 else { return }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let destination = CGRect(
            x: bounds.midX - size.width / 2,
            y: bounds.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
        image.draw(in: destination, from: .zero, operation: .sourceOver, fraction: 1)
    }

    override func scrollWheel(with event: NSEvent) {
        guard let window, abs(event.scrollingDeltaY) > 0 else {
            super.scrollWheel(with: event)
            return
        }

        let factor = max(0.82, min(1.18, 1 + event.scrollingDeltaY * 0.025))
        let oldFrame = window.frame
        var newWidth = max(window.minSize.width, min(1200, oldFrame.width * factor))
        let aspect = window.contentAspectRatio.height / max(window.contentAspectRatio.width, 0.01)
        var newHeight = newWidth * aspect
        if newHeight > 900 {
            newHeight = 900
            newWidth = newHeight / max(aspect, 0.01)
        }
        let newFrame = CGRect(
            x: oldFrame.midX - newWidth / 2,
            y: oldFrame.midY - newHeight / 2,
            width: newWidth,
            height: newHeight
        )
        window.setFrame(newFrame, display: true, animate: false)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(withTitle: "画像をコピー", action: #selector(copyImage), keyEquivalent: "")
        menu.addItem(withTitle: "PNGで保存…", action: #selector(saveImage), keyEquivalent: "")
        menu.addItem(withTitle: "共有…", action: #selector(shareImage), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "文字を読み取ってコピー", action: #selector(copyText), keyEquivalent: "")
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "ピンを閉じる", action: #selector(closePin), keyEquivalent: "")
        menu.items.forEach { $0.target = self }
        return menu
    }

    private var horizontalResizeThickness: CGFloat {
        min(Self.resizeHitThickness, bounds.width / 3)
    }

    private var verticalResizeThickness: CGFloat {
        min(Self.resizeHitThickness, bounds.height / 3)
    }

    private func resizeEdges(at point: CGPoint) -> PinResizeEdges {
        let horizontalThickness = horizontalResizeThickness
        let verticalThickness = verticalResizeThickness
        guard bounds.contains(point), horizontalThickness > 0, verticalThickness > 0 else { return [] }

        var edges: PinResizeEdges = []
        if point.x <= bounds.minX + horizontalThickness { edges.insert(.left) }
        if point.x >= bounds.maxX - horizontalThickness { edges.insert(.right) }
        if point.y <= bounds.minY + verticalThickness { edges.insert(.bottom) }
        if point.y >= bounds.maxY - verticalThickness { edges.insert(.top) }
        return edges
    }

    private func updateCursor(for event: NSEvent) {
        let edges = resizeEdges(at: convert(event.locationInWindow, from: nil))
        cursor(for: edges).set()
    }

    private func cursor(for edges: PinResizeEdges) -> NSCursor {
        if edges.contains(.left) || edges.contains(.right) {
            return .resizeLeftRight
        } else if edges.contains(.top) || edges.contains(.bottom) {
            return .resizeUpDown
        }
        return .arrow
    }

    private func updateSelectionAppearance() {
        let isSelected = window?.isKeyWindow == true
        layer?.borderWidth = isSelected ? 3 : 1
        layer?.borderColor = (isSelected
            ? NSColor.controlAccentColor.withAlphaComponent(0.95)
            : NSColor.white.withAlphaComponent(0.28)).cgColor
    }

    private func resizeWindow(_ window: NSWindow, pointer: CGPoint) {
        guard resizeStartFrame.width > 0, resizeStartFrame.height > 0 else { return }

        let deltaX = pointer.x - resizeStartPointer.x
        let deltaY = pointer.y - resizeStartPointer.y
        var scaleCandidates: [CGFloat] = []

        if activeResizeEdges.contains(.left) {
            scaleCandidates.append((resizeStartFrame.width - deltaX) / resizeStartFrame.width)
        }
        if activeResizeEdges.contains(.right) {
            scaleCandidates.append((resizeStartFrame.width + deltaX) / resizeStartFrame.width)
        }
        if activeResizeEdges.contains(.bottom) {
            scaleCandidates.append((resizeStartFrame.height - deltaY) / resizeStartFrame.height)
        }
        if activeResizeEdges.contains(.top) {
            scaleCandidates.append((resizeStartFrame.height + deltaY) / resizeStartFrame.height)
        }

        guard let requestedScale = scaleCandidates.max(by: {
            abs($0 - 1) < abs($1 - 1)
        }) else { return }

        let minimumScale = max(
            window.minSize.width / resizeStartFrame.width,
            window.minSize.height / resizeStartFrame.height
        )
        let maximumScale = min(
            Self.maximumWindowSize.width / resizeStartFrame.width,
            Self.maximumWindowSize.height / resizeStartFrame.height
        )
        let scale = max(minimumScale, min(maximumScale, requestedScale))
        let size = CGSize(
            width: resizeStartFrame.width * scale,
            height: resizeStartFrame.height * scale
        )

        let originX: CGFloat
        if activeResizeEdges.contains(.left) {
            originX = resizeStartFrame.maxX - size.width
        } else if activeResizeEdges.contains(.right) {
            originX = resizeStartFrame.minX
        } else {
            originX = resizeStartFrame.midX - size.width / 2
        }

        let originY: CGFloat
        if activeResizeEdges.contains(.bottom) {
            originY = resizeStartFrame.maxY - size.height
        } else if activeResizeEdges.contains(.top) {
            originY = resizeStartFrame.minY
        } else {
            originY = resizeStartFrame.midY - size.height / 2
        }

        window.setFrame(CGRect(origin: CGPoint(x: originX, y: originY), size: size), display: true)
    }

    @objc private func copyImage() { owner?.copyImage() }
    @objc private func saveImage() { owner?.saveImage() }
    @objc private func shareImage() { owner?.shareImage(from: self) }
    @objc private func copyText() { owner?.copyRecognizedText() }
    @objc private func closePin() { owner?.dismiss() }
}

extension PinImageView: NSWindowDelegate {
    func windowDidBecomeKey(_ notification: Notification) {
        updateSelectionAppearance()
    }

    func windowDidResignKey(_ notification: Notification) {
        updateSelectionAppearance()
    }
}
