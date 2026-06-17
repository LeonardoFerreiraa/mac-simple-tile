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
        // Pure logic: zero system side-effects. May use Foundation/CoreGraphics/
        // AppKit value types (CGRect, NSColor) but performs NO real AX/tap/hotkey/
        // window/file calls. All side-effecting APIs live behind protocols.
        .target(
            name: "SimpleTileCore",
            dependencies: ["TOMLKit"]
        ),
        // Thin AppKit/AX/Carbon shell over Core.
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
