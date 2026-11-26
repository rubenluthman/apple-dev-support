// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "apple-app-support",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .library(name: "AppleAppSupport", targets: ["AppleAppSupport"]),
    ],
    dependencies: [
        .package(url: "https://github.com/rubenluthman/apple-test-support", exact: "0.1.4"),
    ],
    targets: [
        .target(name: "AppleAppSupport"),
        .testTarget(
            name: "AppleAppSupportTests",
            dependencies: [
                "AppleAppSupport",
                .product(name: "AppleTestSupport", package: "apple-test-support"),
            ]
        ),
    ]
)
