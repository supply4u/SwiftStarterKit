// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SwiftStarterKitCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "SwiftStarterKitCore", targets: ["SwiftStarterKitCore"])
    ],
    targets: [
        .target(
            name: "SwiftStarterKitCore",
            path: "SwiftStarterKitCore"
        ),
        .testTarget(
            name: "SwiftStarterKitTests",
            dependencies: ["SwiftStarterKitCore"],
            path: "SwiftStarterKitTests"
        )
    ]
)
