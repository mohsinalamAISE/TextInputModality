// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TextInputUI",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "TextInputUI", targets: ["TextInputUI"]),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "TextInputUI",
            dependencies: [],
            path: "Sources/TextInputUI"
        ),
    ]
)
