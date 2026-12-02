// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SpecStream",
    platforms: [.macOS(.v12), .iOS(.v15), .tvOS(.v15), .watchOS(.v8), .visionOS(.v1)],
    products: [
        .library(name: "SpecStream", targets: ["SpecStream"]),
        .executable(name: "specstream-cli", targets: ["specstream-cli"]),
    ],
    targets: [
        .target(name: "SpecStream"),
        .executableTarget(name: "specstream-cli", dependencies: ["SpecStream"]),
        .testTarget(name: "SpecStreamTests", dependencies: ["SpecStream"]),
    ]
)
