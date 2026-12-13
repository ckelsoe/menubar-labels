// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MenuBarLabels",
    platforms: [.macOS("26.0")],
    targets: [
        .target(name: "Core"),
        .executableTarget(name: "MenuBarLabels", dependencies: ["Core"]),
        .testTarget(name: "CoreTests", dependencies: ["Core"]),
    ]
)
