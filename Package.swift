// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ohmyclock",
    defaultLocalization: "en",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "ohmyclock", targets: ["ohmyclock"]),
        .library(name: "OhMyClockCore", targets: ["OhMyClockCore"])
    ],
    targets: [
        .target(
            name: "OhMyClockCore",
            path: "Sources/OhMyClockCore",
            resources: [
                .process("Resources")
            ]
        ),
        .executableTarget(
            name: "ohmyclock",
            dependencies: ["OhMyClockCore"],
            path: "Sources/ohmyclock"
        ),
        .testTarget(
            name: "ohmyclockTests",
            dependencies: ["OhMyClockCore"],
            path: "Tests/ohmyclockTests"
        )
    ]
)
