// swift-tools-version: 6.1
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "swift-huggingface",
    platforms: [
        .macOS(.v13),
        .macCatalyst(.v16),
        .iOS(.v16),
        .watchOS(.v9),
        .tvOS(.v16),
        .visionOS(.v1),
    ],
    products: [
        .library(
            name: "HuggingFace",
            targets: ["HuggingFace"]
        )
    ],
    traits: [
        .trait(
            name: "Xet",
            description: "Enable Xet transport support.",
        )
    ],
    dependencies: [
        .package(url: "https://github.com/mattt/EventSource.git", from: "1.0.0"),
        .package(url: "https://github.com/apple/swift-crypto.git", "1.0.0" ..< "5.0.0"),
    ],
    targets: [
        .target(
            name: "HuggingFace",
            dependencies: [
                .product(name: "EventSource", package: "eventsource"),
                .product(name: "Crypto", package: "swift-crypto"),
            ],
            path: "Sources/HuggingFace",
            swiftSettings: [
                .define("HUGGINGFACE_ENABLE_XET", .when(traits: ["Xet"]))
            ]
        ),
        .testTarget(
            name: "HuggingFaceTests",
            dependencies: ["HuggingFace"],
            swiftSettings: [
                .define("HUGGINGFACE_ENABLE_XET", .when(traits: ["Xet"]))
            ]
        ),
        .testTarget(
            name: "HubBenchmarks",
            dependencies: ["HuggingFace"],
            swiftSettings: [
                .define("HUGGINGFACE_ENABLE_XET", .when(traits: ["Xet"]))
            ]
        ),
    ]
)

// Modified by PocketGrammar to resolve dependencies from local source folders.
package.dependencies = [.package(path: "../eventsource"), .package(path: "../swift-crypto")]
