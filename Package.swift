// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "UllageGUI",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "UllageGUI", targets: ["UllageGUI"]),
        .executable(name: "UllageCoreTests", targets: ["UllageCoreTests"])
    ],
    targets: [
        .target(name: "UllageCore"),
        .executableTarget(
            name: "UllageGUI",
            dependencies: ["UllageCore"]
        ),
        .executableTarget(
            name: "UllageCoreTests",
            dependencies: ["UllageCore"],
            path: "Tests/UllageCoreTests"
        )
    ]
)
