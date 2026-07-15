import AppKit
import CoreGraphics
import ScreenCaptureKit
import SnapPinCore

@MainActor
protocol CaptureCoordinatorDelegate: AnyObject {
    func captureCoordinator(_ coordinator: CaptureCoordinator, didCapture image: NSImage)
    func captureCoordinator(_ coordinator: CaptureCoordinator, didFail message: String)
}

@MainActor
final class CaptureCoordinator: NSObject {
    weak var delegate: CaptureCoordinatorDelegate?
    private var overlays: [SelectionWindowController] = []
    private var isCapturing = false

    func beginCapture() {
        guard !isCapturing else { return }
        isCapturing = true

        Task {
            do {
                let snapshots = try await makeSnapshots()
                guard !snapshots.isEmpty else {
                    throw CaptureError.noDisplay
                }
                presentSelectionWindows(for: snapshots)
            } catch {
                isCapturing = false
                delegate?.captureCoordinator(
                    self,
                    didFail: "画面を取得できませんでした。システム設定の「プライバシーとセキュリティ」→「画面収録」でSnapPinを許可してください。\n\n\(error.localizedDescription)"
                )
            }
        }
    }

    private func makeSnapshots() async throws -> [ScreenSnapshot] {
        let content = try await SCShareableContent.excludingDesktopWindows(
            false,
            onScreenWindowsOnly: true
        )
        let ownProcessID = ProcessInfo.processInfo.processIdentifier
        let ownApplications = content.applications.filter { $0.processID == ownProcessID }
        var snapshots: [ScreenSnapshot] = []

        for screen in NSScreen.screens {
            guard let displayNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber,
                  let display = content.displays.first(where: { $0.displayID == displayNumber.uint32Value }) else {
                continue
            }

            let filter: SCContentFilter
            if ownApplications.isEmpty {
                filter = SCContentFilter(display: display, excludingWindows: [])
            } else {
                filter = SCContentFilter(
                    display: display,
                    excludingApplications: ownApplications,
                    exceptingWindows: []
                )
            }
            let configuration = SCStreamConfiguration()
            let scale = max(CGFloat(filter.pointPixelScale), 1)
            configuration.width = Int(CGFloat(display.width) * scale)
            configuration.height = Int(CGFloat(display.height) * scale)
            configuration.showsCursor = false
            configuration.capturesAudio = false

            let image = try await SCScreenshotManager.captureImage(
                contentFilter: filter,
                configuration: configuration
            )
            snapshots.append(ScreenSnapshot(screen: screen, image: image))
        }

        return snapshots
    }

    private func presentSelectionWindows(for snapshots: [ScreenSnapshot]) {
        overlays = snapshots.map { snapshot in
            let controller = SelectionWindowController(snapshot: snapshot)
            controller.delegate = self
            controller.showWindow(nil)
            return controller
        }
        overlays.first?.window?.makeKey()
    }

    private func finish() {
        overlays.forEach { $0.close() }
        overlays.removeAll()
        isCapturing = false
    }
}

extension CaptureCoordinator: SelectionWindowControllerDelegate {
    func selectionWindow(_ controller: SelectionWindowController, selected rect: CGRect) {
        let snapshot = controller.snapshot
        let pixelRect = CropGeometry.pixelRect(
            selection: rect,
            viewSize: snapshot.screen.frame.size,
            pixelSize: CGSize(width: snapshot.image.width, height: snapshot.image.height)
        )
        guard pixelRect.width >= 2, pixelRect.height >= 2,
              let cropped = snapshot.image.cropping(to: pixelRect) else {
            finish()
            return
        }

        finish()
        delegate?.captureCoordinator(self, didCapture: NSImage(cgImage: cropped, size: .zero))
    }

    func selectionWindowDidCancel(_ controller: SelectionWindowController) {
        finish()
    }
}

private enum CaptureError: LocalizedError {
    case noDisplay

    var errorDescription: String? {
        "利用できる画面が見つかりません。"
    }
}

struct ScreenSnapshot {
    let screen: NSScreen
    let image: CGImage
}

@MainActor
protocol SelectionWindowControllerDelegate: AnyObject {
    func selectionWindow(_ controller: SelectionWindowController, selected rect: CGRect)
    func selectionWindowDidCancel(_ controller: SelectionWindowController)
}

final class SelectionWindowController: NSWindowController {
    let snapshot: ScreenSnapshot
    weak var delegate: SelectionWindowControllerDelegate?

    init(snapshot: ScreenSnapshot) {
        self.snapshot = snapshot
        let window = SelectionWindow(
            contentRect: snapshot.screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false,
            screen: snapshot.screen
        )
        super.init(window: window)

        window.level = .screenSaver
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let view = SelectionView(snapshot: snapshot)
        view.owner = self
        window.contentView = view
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func showWindow(_ sender: Any?) {
        super.showWindow(sender)
        window?.makeFirstResponder(window?.contentView)
    }
}

private final class SelectionWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

private final class SelectionView: NSView {
    weak var owner: SelectionWindowController?
    private let image: NSImage
    private var dragStart: CGPoint?
    private var selection: CGRect = .zero

    init(snapshot: ScreenSnapshot) {
        self.image = NSImage(cgImage: snapshot.image, size: snapshot.screen.frame.size)
        super.init(frame: CGRect(origin: .zero, size: snapshot.screen.frame.size))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        image.draw(in: bounds)

        NSColor.black.withAlphaComponent(0.42).setFill()
        bounds.fill()

        if !selection.isEmpty {
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: selection).addClip()
            image.draw(in: bounds)
            NSGraphicsContext.restoreGraphicsState()

            NSColor.systemYellow.setStroke()
            let border = NSBezierPath(rect: selection.insetBy(dx: 0.5, dy: 0.5))
            border.lineWidth = 2
            border.stroke()

            let label = "\(Int(selection.width)) × \(Int(selection.height))"
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .semibold),
                .foregroundColor: NSColor.white,
                .backgroundColor: NSColor.black.withAlphaComponent(0.75)
            ]
            label.draw(at: CGPoint(x: selection.minX, y: max(selection.minY - 20, 4)), withAttributes: attributes)
        } else {
            let text = "ドラッグして範囲を選択  •  Escでキャンセル"
            let attributes: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 17, weight: .semibold),
                .foregroundColor: NSColor.white
            ]
            let size = text.size(withAttributes: attributes)
            text.draw(
                at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2),
                withAttributes: attributes
            )
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeKey()
        dragStart = convert(event.locationInWindow, from: nil)
        selection = .zero
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let dragStart else { return }
        let current = convert(event.locationInWindow, from: nil)
        selection = CGRect(
            x: dragStart.x,
            y: dragStart.y,
            width: current.x - dragStart.x,
            height: current.y - dragStart.y
        ).standardized.intersection(bounds)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard selection.width >= 8, selection.height >= 8,
              let owner else {
            dragStart = nil
            return
        }
        owner.delegate?.selectionWindow(owner, selected: selection)
    }

    override func keyDown(with event: NSEvent) {
        guard event.keyCode == 53, let owner else {
            super.keyDown(with: event)
            return
        }
        owner.delegate?.selectionWindowDidCancel(owner)
    }
}
