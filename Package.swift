// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "ScoreStudio",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "ScoreStudio",
            path: "Sources/ScoreStudio",
            linkerSettings: [
                .linkedFramework("AVFoundation"),
                .linkedFramework("Accelerate"),
                .linkedFramework("AppKit"),
            ]
        )
    ]
)
