// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "apple-test-support",
    platforms: [.macOS(.v10_15), .iOS(.v15)],
    products: [
        .library(name: "AppleTestSupport", targets: ["AppleTestSupport"]),
        .library(name: "AppleTestSupportAppKit", targets: ["AppleTestSupportAppKit"]),
    ],
    targets: [
        .target(name: "AppleTestSupport"),
        .target(name: "AppleTestSupportAppKit", dependencies: ["AppleTestSupport"]),
        .testTarget(name: "AppleTestSupportTests", dependencies: ["AppleTestSupport"]),
        .testTarget(name: "AppleTestSupportAppKitTests", dependencies: ["AppleTestSupportAppKit"]),
    ]
)
