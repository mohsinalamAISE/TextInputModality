// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TextInputModality",
    platforms: [.iOS(.v17)],
    products: [],
    dependencies: [
        .package(path: "Packages/ODRManager"),
        .package(path: "Packages/TextInputUI"),
        .package(path: "Packages/TextInputCore"),
    ],
    targets: []
)
