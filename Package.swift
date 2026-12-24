// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "KeySwapper",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "KeySwapper", path: "Sources/KeySwapper"),
        .testTarget(name: "KeySwapperTests", dependencies: ["KeySwapper"], path: "Tests/KeySwapperTests"),
    ]
)
