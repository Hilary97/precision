// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PrecisionCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "PrecisionCore", targets: ["PrecisionCore"])
    ],
    targets: [
        .target(name: "PrecisionCore"),
        .testTarget(name: "PrecisionCoreTests", dependencies: ["PrecisionCore"]),
    ]
)
