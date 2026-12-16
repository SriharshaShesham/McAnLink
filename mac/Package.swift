// swift-tools-version: 6.0
import PackageDescription

// Tests use Swift Testing. With Command Line Tools only (no Xcode) run them via
// Scripts/test.sh, which adds the framework search and runtime paths SwiftPM
// leaves out in that setup. With Xcode selected, plain `swift test` works.
let package = Package(
    name: "McAnLink",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "McAnLink",
            path: "Sources/McAnLink"
        ),
        .testTarget(
            name: "McAnLinkTests",
            dependencies: ["McAnLink"],
            path: "Tests/McAnLinkTests"
        ),
    ]
)
