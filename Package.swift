// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SnapPin",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "SnapPin", targets: ["SnapPin"]),
        .executable(name: "CropGeometryCheck", targets: ["CropGeometryCheck"])
    ],
    targets: [
        .target(name: "SnapPinCore"),
        .executableTarget(
            name: "SnapPin",
            dependencies: ["SnapPinCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("Vision")
            ]
        ),
        .executableTarget(
            name: "CropGeometryCheck",
            dependencies: ["SnapPinCore"]
        )
    ],
    swiftLanguageModes: [.v5]
)
