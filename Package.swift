// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OCNgword",
    defaultLocalization: "en",
    platforms: [
        .iOS(.v13),
        .macOS(.v10_15),
        .tvOS(.v13),
        .watchOS(.v6),
    ],
    products: [
        .library(
            name: "OCNgword",
            targets: ["OCNgword"]
        ),
    ],
    targets: [
        .target(
            name: "OCNgword",
            resources: [
                .process("Resources"),
            ]
        ),
        .testTarget(
            name: "OCNgwordTests",
            dependencies: ["OCNgword"]
        ),
    ]
)
