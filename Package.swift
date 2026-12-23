// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Critter",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "CritterCore"),
        .executableTarget(name: "Critter", dependencies: ["CritterCore"]),
        .testTarget(name: "CritterTests", dependencies: ["Critter", "CritterCore"]),
        .testTarget(name: "CritterCoreTests", dependencies: ["CritterCore"]),
    ],
    swiftLanguageModes: [.v5]
)
