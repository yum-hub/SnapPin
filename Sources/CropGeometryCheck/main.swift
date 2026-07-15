import CoreGraphics
import SnapPinCore

private func check(_ actual: CGRect, equals expected: CGRect, _ message: String) {
    guard actual == expected else {
        fatalError("\(message): expected \(expected), got \(actual)")
    }
}

check(
    CropGeometry.pixelRect(
        selection: CGRect(x: 10, y: 20, width: 30, height: 40),
        viewSize: CGSize(width: 100, height: 100),
        pixelSize: CGSize(width: 200, height: 200)
    ),
    equals: CGRect(x: 20, y: 80, width: 60, height: 80),
    "座標の上下変換"
)

check(
    CropGeometry.pixelRect(
        selection: CGRect(x: -10, y: 80, width: 40, height: 40),
        viewSize: CGSize(width: 100, height: 100),
        pixelSize: CGSize(width: 100, height: 100)
    ),
    equals: CGRect(x: 0, y: 0, width: 30, height: 20),
    "画面外の切り詰め"
)

check(
    CropGeometry.pixelRect(
        selection: CGRect(x: 0, y: 0, width: 10, height: 10),
        viewSize: .zero,
        pixelSize: CGSize(width: 100, height: 100)
    ),
    equals: .zero,
    "空サイズの拒否"
)

print("CropGeometryCheck: PASS")
