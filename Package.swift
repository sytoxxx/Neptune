// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NeptuneCore",
    platforms: [.macOS(.v12)],
    products: [.library(name: "NeptuneCore", targets: ["NeptuneCore"])],
    targets: [
        .target(name: "NeptuneCore", path: "Shared",
                exclude: ["Connectivity.swift", "DesignSystem"],
                sources: ["Models.swift", "Archive.swift", "Storage.swift", "TransferState.swift",
                          "Renderer.swift", "TileCache.swift"]),
        .testTarget(name: "NeptuneCoreTests", dependencies: ["NeptuneCore"], path: "Tests")
    ]
)
