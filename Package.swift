// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HelloSwift",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    targets: [
        .executableTarget(
            name: "HelloSwift",
            path: "Sources/HelloSwift"
        )
    ]
)
