// swift-tools-version: 5.10
import PackageDescription

// Pure logic with no camera or UI code, so it can be unit tested on the build machine.
let package = Package(
    name: "FinalCamCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FinalCamCore", targets: ["FinalCamCore"])
    ],
    targets: [
        .target(name: "FinalCamCore"),
        .testTarget(name: "FinalCamCoreTests", dependencies: ["FinalCamCore"])
    ]
)
