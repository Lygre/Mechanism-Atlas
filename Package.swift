// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "MechanismAtlas",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "AtlasCore", targets: ["AtlasCore"]),
        .executable(name: "atlas-check", targets: ["AtlasCheck"])
    ],
    targets: [
        .target(name: "AtlasCore"),
        .executableTarget(name: "AtlasCheck", dependencies: ["AtlasCore"]),
        .testTarget(name: "AtlasCoreTests", dependencies: ["AtlasCore"])
    ]
)
