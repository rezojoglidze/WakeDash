// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WakeDashCore",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [
        .library(name: "WakeDashCore", targets: ["WakeDashCore"]),
        .library(name: "WakeDashTestSupport", targets: ["WakeDashTestSupport"]),
    ],
    targets: [
        .target(name: "WakeDashCore"),
        .target(name: "WakeDashTestSupport", dependencies: ["WakeDashCore"]),
        .testTarget(name: "WakeDashCoreTests", dependencies: ["WakeDashCore", "WakeDashTestSupport"]),
    ]
)
