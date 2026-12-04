// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "Mustache",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
    ],
    products: [
        .library(name: "Mustache", targets: ["Mustache"]),
    ],
    targets: [
        .target(name: "Mustache"),
        .executableTarget(
            name: "Bench",
            dependencies: ["Mustache"]
        ),
        .testTarget(
            name: "MustacheTests",
            dependencies: ["Mustache"],
            path: "Tests",
            resources: [.copy("Conformance/spec")]
        ),
    ]
)
