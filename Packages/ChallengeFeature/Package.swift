// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ChallengeFeature",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "ChallengeFeature", targets: ["ChallengeFeature"])],
    dependencies: [
        .package(path: "../WakeDashCore"),
        .package(path: "../WakeDashDesignSystem"),
    ],
    targets: [
        .target(
            name: "ChallengeFeature",
            dependencies: [.product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), ]
        ),
        .testTarget(
            name: "ChallengeFeatureTests",
            dependencies: ["ChallengeFeature", .product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashDesignSystem", package: "WakeDashDesignSystem"), .product(name: "WakeDashTestSupport", package: "WakeDashCore")]
        ),
    ]
)
