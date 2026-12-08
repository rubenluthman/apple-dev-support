// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "apple-dev-support",
    // Package-wide: Swift Testing, which AppleTestSupport uses, is built for macOS 14 and iOS 17.
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "AppleAppSupport", targets: ["AppleAppSupport"]),
        .library(name: "AppleTestSupport", targets: ["AppleTestSupport"]),
        .library(name: "AppleTestSupportAppKit", targets: ["AppleTestSupportAppKit"]),
    ],
    targets: [
        .target(name: "AppleAppSupport"),
        .target(name: "AppleTestSupport"),
        .target(name: "AppleTestSupportAppKit", dependencies: ["AppleTestSupport"]),
        .testTarget(name: "AppleAppSupportTests", dependencies: ["AppleAppSupport", "AppleTestSupport"]),
        .testTarget(name: "AppleTestSupportTests", dependencies: ["AppleTestSupport"]),
        .testTarget(name: "AppleTestSupportAppKitTests", dependencies: ["AppleTestSupport", "AppleTestSupportAppKit"]),
    ]
)
