// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VPSButler",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "VPSButlerCore", targets: ["VPSButlerCore"]),
        .executable(name: "VPSButler", targets: ["VPSButler"]),
        .executable(name: "VPSButlerWidget", targets: ["VPSButlerWidget"]),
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
        .executableTarget(
            name: "VPSButlerWidget",
            dependencies: ["VPSButlerCore"],
            path: "Sources/VPSButlerWidget",
            swiftSettings: [
                .unsafeFlags(["-application-extension"]),
            ],
            linkerSettings: [
                .unsafeFlags(["-Xlinker", "-e", "-Xlinker", "_NSExtensionMain", "-application-extension"]),
            ]
        ),
        .testTarget(
            name: "VPSButlerTests",
            dependencies: ["VPSButlerCore"],
            path: "Tests/VPSButlerTests"
        ),
    ]
)
