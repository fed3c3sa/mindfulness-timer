// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MindfulnessTimer",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MindfulnessCore"),
        .executableTarget(
            name: "MindfulnessTimer",
            dependencies: ["MindfulnessCore"]
        ),
        .testTarget(
            name: "MindfulnessCoreTests",
            dependencies: ["MindfulnessCore"]
        ),
    ]
)
