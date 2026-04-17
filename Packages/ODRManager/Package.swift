// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ODRManager",
    platforms: [.iOS(.v17)],
    products: [
        .library(name: "ODRManager", targets: ["ODRManager"]),
    ],
    dependencies: [],
    targets: [
        .target(
            name: "ODRManager",
            dependencies: [],
            path: "Sources/ODRManager"
        ),
    ]
)
