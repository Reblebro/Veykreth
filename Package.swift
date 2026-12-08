// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Veykreth",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "VeykrethCore", targets: ["VeykrethCore"]),
        .executable(name: "VeykrethDemo", targets: ["VeykrethDemo"]),
        .library(name: "VeykrethUI", targets: ["VeykrethUI"]),
        .executable(name: "VeykrethWorkbench", targets: ["VeykrethWorkbench"])
    ],
    targets: [
        .target(name: "VeykrethCore"),
        .target(name: "VeykrethUI", dependencies: ["VeykrethCore"]),
        .executableTarget(name: "VeykrethWorkbench", dependencies: ["VeykrethUI", "VeykrethCore"]),
        .executableTarget(name: "VeykrethDemo", dependencies: ["VeykrethCore"]),
        .testTarget(name: "VeykrethCoreTests", dependencies: ["VeykrethCore"])
    ]
)
