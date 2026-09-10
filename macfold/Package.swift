// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MacFold",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "MacFold",
            path: "Sources/MacFold"
        )
    ]
)
