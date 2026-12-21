// swift-tools-version: 6.0
import PackageDescription

// The iOS application is in PocketGrammar.xcodeproj. This package runs its
// exact lesson, progress and response-handling code without any model or GPU.
let package = Package(
    name: "StudyCore",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "StudyCore", targets: ["StudyCore"])],
    targets: [
        .target(name: "StudyCore", resources: [.copy("Course.json")]),
        .testTarget(name: "StudyCoreTests", dependencies: ["StudyCore"])
    ]
)
