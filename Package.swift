// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AtticShelf",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "AtticShelfCore"),
        .executableTarget(name: "AtticShelf", dependencies: ["AtticShelfCore"]),
        .testTarget(name: "AtticShelfCoreTests", dependencies: ["AtticShelfCore"]),
    ]
)
