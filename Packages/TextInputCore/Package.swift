// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TextInputCore",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "TextInputCore", targets: ["TextInputCore"]),
    ],
    targets: [
        .target(
            name: "TextInputCore",
            dependencies: [],
            path: "Sources/TextInputCore"
        ),
    ]
)
