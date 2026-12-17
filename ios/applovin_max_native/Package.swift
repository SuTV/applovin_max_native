// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "applovin_max_native",
    platforms: [
        .iOS("13.0")
    ],
    products: [
        .library(name: "applovin-max-native", targets: ["applovin_max_native"])
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
        .package(url: "https://github.com/AppLovin/AppLovin-MAX-Swift-Package.git", exact: "13.6.3")
    ],
    targets: [
        .target(
            name: "applovin_max_native",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
                .product(name: "AppLovinSDK", package: "AppLovin-MAX-Swift-Package")
            ],
            resources: [
                .process("PrivacyInfo.xcprivacy")
            ]
        )
    ]
)
