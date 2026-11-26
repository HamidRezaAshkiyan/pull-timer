// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PullTimer",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "PullTimerCore", targets: ["PullTimerCore"]),
        .executable(name: "PullTimer", targets: ["PullTimer"])
    ],
    targets: [
        .target(
            name: "PullTimerCore"
        ),
        .executableTarget(
            name: "PullTimer",
            dependencies: ["PullTimerCore"]
        ),
        .executableTarget(
            name: "PullTimerSelfTest",
            dependencies: ["PullTimerCore"]
        ),
        .testTarget(
            name: "PullTimerCoreTests",
            dependencies: ["PullTimerCore"]
        )
    ]
)
