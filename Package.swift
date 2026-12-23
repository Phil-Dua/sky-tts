// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SkyTTS",
    platforms: [
        .macOS(.v15)
    ],
    products: [
        .executable(name: "SkyTTS", targets: ["SkyTTS"]),
        .library(name: "SkyTTSCore", targets: ["SkyTTSCore"])
    ],
    targets: [
        .target(
            name: "SkyTTSCore",
            path: "Sources/SkyTTSCore"
        ),
        .executableTarget(
            name: "SkyTTS",
            dependencies: ["SkyTTSCore"],
            path: "Sources/SkyTTS",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("ScreenCaptureKit"),
                .linkedFramework("Vision"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics")
            ]
        ),
        .testTarget(
            name: "SkyTTSCoreTests",
            dependencies: ["SkyTTSCore"],
            path: "Tests/SkyTTSCoreTests"
        )
    ]
)
