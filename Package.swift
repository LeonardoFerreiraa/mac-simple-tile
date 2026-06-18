// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "mac-simple-tile",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "mac-simple-tile", targets: ["SimpleTile"]),
        .library(name: "SimpleTileCore", targets: ["SimpleTileCore"]),
    ],
    dependencies: [
        .package(url: "https://github.com/LebJe/TOMLKit.git", from: "0.6.0")
    ],
    targets: [

        .target(
            name: "SimpleTileCore",
            dependencies: ["TOMLKit"]
        ),

        .executableTarget(
            name: "SimpleTile",
            dependencies: ["SimpleTileCore"]
        ),
        .testTarget(
            name: "SimpleTileCoreTests",
            dependencies: ["SimpleTileCore"]
        ),
    ]
)
