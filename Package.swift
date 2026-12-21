// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VPSButler",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "VPSButlerCore", targets: ["VPSButlerCore"]),
        .executable(name: "VPSButler", targets: ["VPSButler"]),
    ],
    targets: [
        .target(
            name: "VPSButlerCore",
            path: "Sources/VPSButlerCore"
        ),
        .executableTarget(
            name: "VPSButler",
            dependencies: ["VPSButlerCore"],
            path: "Sources/VPSButler"
        ),
        .testTarget(
            name: "VPSButlerTests",
            dependencies: ["VPSButlerCore"],
            path: "Tests/VPSButlerTests"
        ),
    ]
)
