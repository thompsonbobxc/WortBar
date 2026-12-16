// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "WortBar",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "WortBar",
            path: "Sources"
        )
    ]
)
