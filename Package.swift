// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "DesktopJungle",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "DesktopJungle",
            path: "Sources/DesktopJungle",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "DesktopJungleTests",
            dependencies: ["DesktopJungle"],
            path: "Tests/DesktopJungleTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
