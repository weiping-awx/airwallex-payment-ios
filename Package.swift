// swift-tools-version: 6.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "Airwallex",
    defaultLocalization: "en",
    platforms: [ .iOS(.v15) ],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "Airwallex",
            targets: [ "Airwallex" ]
        ),
        .library(
            name: "AirwallexPaymentSheet",
            targets: [ "AirwallexPaymentSheet" ]
        ),
        .library(
            name: "AirwallexPayment",
            targets: [ "AirwallexPayment" ]
        ),
        .library(
            name: "AirwallexCore",
            targets: ["AirwallexCore"]
        ),
        .library(
            name: "AirwallexWeChatPay",
            targets: ["AirwallexWeChatPay"]
        )
    ],
    targets: [
        .binaryTarget(
            name: "AirwallexRisk",
            path: "Frameworks/AirwallexRisk.xcframework"
        ),
        .binaryTarget(
            name: "AirTracker",
            path: "Frameworks/AirTracker.xcframework"
        ),
        .binaryTarget(
            name: "WechatOpenSDKDynamic",
            path: "Frameworks/WechatOpenSDKDynamic.xcframework"
        ),
        .target(
            name: "Airwallex",
            dependencies: [
                .target(name: "AirwallexPaymentSheet")
            ],
            path: "Airwallex/Airwallex"
        ),
        .target(
            name: "AirwallexPaymentSheet",
            dependencies: [
                .target(name: "AirwallexPayment")
            ],
            path: "Airwallex/AirwallexPaymentSheet",
            sources: [ "Sources" ],
            resources: [ .process("Resources")]
        ),
        .target(
            name: "AirwallexPayment",
            dependencies: [
                .target(name: "AirwallexCore")
            ],
            path: "Airwallex/AirwallexPayment",
            sources: [ "Sources" ],
            resources: [ .process("Resources")]
        ),
        .target(
            name: "AirwallexCore",
            dependencies: [
                .target(name: "AirwallexRisk"),
                .target(name: "AirTracker")
            ],
            path: "Airwallex/AirwallexCore",
            sources: [ "Sources" ],
            resources: [ .process("Resources")]
        ),
        .target(
            name: "AirwallexWeChatPay",
            dependencies: [
                .target(name: "AirwallexCore"),
                .target(name: "WechatOpenSDKDynamic")
            ],
            path: "Airwallex/AirwallexWeChatPay",
            exclude: ["Info.plist"]
        ),
        .testTarget(
            name: "AirwallexCoreTests",
            dependencies: [ "AirwallexCore" ],
            path: "Airwallex/AirwallexCoreTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
