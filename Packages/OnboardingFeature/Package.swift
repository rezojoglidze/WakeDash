// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "OnboardingFeature",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "OnboardingFeature", targets: ["OnboardingFeature"])],
    dependencies: [
        .package(path: "../WakeDashCore"),
        .package(path: "../WakeDashDesignSystem"),
    ],
    targets: [
        .target(
            name: "OnboardingFeature",
            dependencies: [.product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), ]
        ),
        .testTarget(
            name: "OnboardingFeatureTests",
            dependencies: ["OnboardingFeature", .product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), .product(name: "WakeDashTestSupport", package: "WakeDashCore")]
        ),
    ]
)
