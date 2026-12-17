// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoltGuard",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "VoltGuardCore",
            targets: ["VoltGuardCore"]
        ),
        .executable(
            name: "VoltGuard",
            targets: ["VoltGuardApp"]
        )
    ],
    targets: [
        .target(
            name: "VoltGuardCore",
            linkerSettings: [
                .linkedFramework("IOKit"),
                .linkedFramework("CoreAudio"),
                .linkedFramework("AudioToolbox"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ServiceManagement"),
                .linkedFramework("AppKit")
            ]
        ),
        .executableTarget(
            name: "VoltGuardApp",
            dependencies: ["VoltGuardCore"],
            linkerSettings: [
                .linkedFramework("SwiftUI"),
                .linkedFramework("AppKit")
            ]
        ),
        .testTarget(
            name: "VoltGuardCoreTests",
            dependencies: ["VoltGuardCore"]
        )
    ]
)
