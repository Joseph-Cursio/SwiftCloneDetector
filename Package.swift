// swift-tools-version: 6.2
import PackageDescription

let kSwiftSettings: [SwiftSetting] = [
    .swiftLanguageMode(.v6)
]

let kPackage = Package(
    name: "SwiftCloneDetector",
    platforms: [.macOS(.v14)],
    products: [
        .executable(
            name: "swift-clone-detector",
            targets: ["swift-clone-detector"]
        ),
        .library(
            name: "SwiftCloneDetectorKit",
            targets: ["SwiftCloneDetectorKit"]
        )
    ],
    dependencies: [
        .package(
            url: "https://github.com/swiftlang/swift-syntax.git",
            "600.0.0"..<"700.0.0"
        ),
        .package(
            url: "https://github.com/apple/swift-argument-parser.git",
            from: "1.5.0"
        ),
        // Test-only: the Gherkin runner for the specs in Specs/. Only the
        // SwiftCloneDetectorSpecs target uses it, so a package that depends on
        // SwiftCloneDetectorKit never fetches it.
        .package(
            url: "https://github.com/Joseph-Cursio/SwiftGherkin.git",
            from: "0.1.0"
        )
    ],
    targets: [
        .target(
            name: "SwiftCloneDetectorKit",
            dependencies: [
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax")
            ],
            swiftSettings: kSwiftSettings
        ),
        .executableTarget(
            name: "swift-clone-detector",
            dependencies: [
                "SwiftCloneDetectorKit",
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ],
            swiftSettings: kSwiftSettings
        ),
        .testTarget(
            name: "SwiftCloneDetectorKitTests",
            dependencies: ["SwiftCloneDetectorKit"],
            swiftSettings: kSwiftSettings
        ),
        .testTarget(
            name: "SwiftCloneDetectorCLITests",
            dependencies: [
                "swift-clone-detector",
                "SwiftCloneDetectorKit",
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ],
            swiftSettings: kSwiftSettings
        ),
        // The living documentation: Specs/Features run as tests. See Specs/README.md.
        .testTarget(
            name: "SwiftCloneDetectorSpecs",
            dependencies: [
                "SwiftCloneDetectorKit",
                "swift-clone-detector",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "Gherkin", package: "SwiftGherkin"),
                .product(name: "GherkinTesting", package: "SwiftGherkin")
            ],
            path: "Specs/SwiftCloneDetectorSpecs",
            swiftSettings: kSwiftSettings
        )
    ]
)
