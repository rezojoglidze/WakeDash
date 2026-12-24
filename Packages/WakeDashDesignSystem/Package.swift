// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WakeDashDesignSystem",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "WakeDashDesignSystem", targets: ["WakeDashDesignSystem"])],
    targets: [
        .target(name: "WakeDashDesignSystem", resources: [.process("Resources")]),
        .testTarget(name: "WakeDashDesignSystemTests", dependencies: ["WakeDashDesignSystem"]),
    ]
)
