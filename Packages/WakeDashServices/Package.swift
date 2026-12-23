// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "WakeDashServices",
    defaultLocalization: "en",
    platforms: [.iOS("26.1")],
    products: [.library(name: "WakeDashServices", targets: ["WakeDashServices"])],
    dependencies: [
        .package(path: "../WakeDashCore"),
    ],
    targets: [
        .target(
            name: "WakeDashServices",
            dependencies: [.product(name: "WakeDashCore", package: "WakeDashCore"), ]
        ),
        .testTarget(
            name: "WakeDashServicesTests",
            dependencies: ["WakeDashServices", .product(name: "WakeDashCore", package: "WakeDashCore"), .product(name: "WakeDashTestSupport", package: "WakeDashCore")]
        ),
    ]
)
