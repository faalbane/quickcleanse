// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "QuickCleanse",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "QuickCleanse", targets: ["QuickCleanse"])],
    targets: [
        .executableTarget(name: "QuickCleanse"),
        .testTarget(name: "QuickCleanseTests", dependencies: ["QuickCleanse"]),
    ]
)
