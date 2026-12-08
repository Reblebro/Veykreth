// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Veykreth",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "VeykrethCore", targets: ["VeykrethCore"]),
        .executable(name: "VeykrethDemo", targets: ["VeykrethDemo"])
    ],
    targets: [
        .target(name: "VeykrethCore"),
        .executableTarget(name: "VeykrethDemo", dependencies: ["VeykrethCore"]),
        .testTarget(name: "VeykrethCoreTests", dependencies: ["VeykrethCore"])
    ]
)
