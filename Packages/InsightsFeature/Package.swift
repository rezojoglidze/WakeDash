// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "InsightsFeature",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "InsightsFeature", targets: ["InsightsFeature"])],
    dependencies: [
        .package(path: "../WakeDashCore"),
        .package(path: "../WakeDashDesignSystem"),
    ],
    targets: [
        .target(
            name: "InsightsFeature",
            dependencies: [.product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), ]
        ),
        .testTarget(
            name: "InsightsFeatureTests",
            dependencies: ["InsightsFeature", .product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), .product(name: "WakeDashTestSupport", package: "WakeDashCore")]
        ),
    ]
)
