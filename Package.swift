// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "mTORRENT",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "TorkCore", targets: ["TorkCore"]),
        .executable(name: "tork", targets: ["tork"]),
        .executable(name: "TorkApp", targets: ["TorkApp"])
    ],
    targets: [
        .target(
            name: "TorkCore",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "tork",
            dependencies: ["TorkCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .executableTarget(
            name: "TorkApp",
            dependencies: ["TorkCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "TorkCoreTests",
            dependencies: ["TorkCore"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
