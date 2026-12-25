// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Kudzu",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "Kudzu",
            path: "Sources/Kudzu",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "KudzuTests",
            dependencies: ["Kudzu"],
            path: "Tests/KudzuTests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ]
)
