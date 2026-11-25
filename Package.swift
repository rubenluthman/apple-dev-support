// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "apple-test-support",
    platforms: [.macOS(.v14), .iOS(.v17)],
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
