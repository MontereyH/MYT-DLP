// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MYT-DLP",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "MYTDLPCore",
            targets: ["MYTDLPCore"]
        ),
        .executable(
            name: "MYTDLP",
            targets: ["MYTDLP"]
        )
    ],
    targets: [
        .target(
            name: "MYTDLPCore",
            path: "Sources/MYTDLPCore"
        ),
        .executableTarget(
            name: "MYTDLP",
            dependencies: ["MYTDLPCore"],
            path: "Sources/MYTDLP"
        ),
        .testTarget(
            name: "MYTDLPTests",
            dependencies: ["MYTDLPCore"],
            path: "Tests/MYTDLPTests"
        )
    ]
)
