import CoreGraphics

public enum CropGeometry {
    /// AppKitの左下原点の選択範囲を、画像の左上原点のピクセル範囲へ変換します。
    public static func pixelRect(
        selection: CGRect,
        viewSize: CGSize,
        pixelSize: CGSize
    ) -> CGRect {
        guard viewSize.width > 0, viewSize.height > 0,
              pixelSize.width > 0, pixelSize.height > 0 else {
            return .zero
        }

        let bounds = CGRect(origin: .zero, size: viewSize)
        let clipped = selection.standardized.intersection(bounds)
        guard !clipped.isNull, !clipped.isEmpty else { return .zero }

        let scaleX = pixelSize.width / viewSize.width
        let scaleY = pixelSize.height / viewSize.height
        let rect = CGRect(
            x: clipped.minX * scaleX,
            y: (viewSize.height - clipped.maxY) * scaleY,
            width: clipped.width * scaleX,
            height: clipped.height * scaleY
        ).integral

        return rect.intersection(CGRect(origin: .zero, size: pixelSize))
    }
}
