// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "HelloSwift",
    platforms: [
        .iOS(.v17),
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "HelloSwift",
            targets: ["HelloSwift"]
        )
    ],
    targets: [
        .target(
            name: "HelloSwift",
            path: "Sources/HelloSwift"
        ),
        .testTarget(
            name: "HelloSwiftTests",
            dependencies: ["HelloSwift"]
        )
    ]
)
