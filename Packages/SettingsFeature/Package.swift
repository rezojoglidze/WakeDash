// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SettingsFeature",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "SettingsFeature", targets: ["SettingsFeature"])],
    dependencies: [
        .package(path: "../WakeDashCore"),
        .package(path: "../WakeDashDesignSystem"),
    ],
    targets: [
        .target(
            name: "SettingsFeature",
            dependencies: [.product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), ]
        ),
        .testTarget(
            name: "SettingsFeatureTests",
            dependencies: ["SettingsFeature", .product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), .product(name: "WakeDashTestSupport", package: "WakeDashCore")]
        ),
    ]
)
