// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Keystickr",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "Keystickr", path: "Sources/Keystickr")
    ]
)
