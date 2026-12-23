// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "AlarmsFeature",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "AlarmsFeature", targets: ["AlarmsFeature"])],
    dependencies: [
        .package(path: "../WakeDashCore"),
        .package(path: "../WakeDashDesignSystem"),
    ],
    targets: [
        .target(
            name: "AlarmsFeature",
            dependencies: [.product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), ]
        ),
        .testTarget(
            name: "AlarmsFeatureTests",
            dependencies: ["AlarmsFeature", .product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), .product(name: "WakeDashTestSupport", package: "WakeDashCore")]
        ),
    ]
)
