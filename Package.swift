// swift-tools-version: 6.3.3
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
    name: "MdocDataModel18013",
    defaultLocalization: "en",
	platforms: [.macOS(.v15), .iOS(.v17), .tvOS(.v17), .watchOS(.v10)],
    products: [
        // Products define the executables and libraries a package produces, making them visible to other packages.
        .library(
            name: "MdocDataModel18013",
            targets: ["MdocDataModel18013"]),
    ],
    dependencies: [
        .package(url: "https://github.com/eu-digital-identity-wallet/SwiftCBOR.git", from: "0.7.0"),
        .package(url: "https://github.com/SwiftyJSON/SwiftyJSON.git", from: "5.0.1"),
        .package(url: "https://github.com/apple/swift-log.git", from: "1.10.1"),
		.package(url: "https://github.com/eu-digital-identity-wallet/SwiftCopyableMacro.git", from: "0.0.5"),
		.package(url: "https://github.com/apple/swift-docc-plugin", from: "1.5.0"),
    ]
    ,

    targets: [
        // Targets are the basic building blocks of a package, defining a module or a test suite.
        // Targets can depend on other targets in this package and products from dependencies.
        .target(
			name: "MdocDataModel18013",
            dependencies: [
                "SwiftCBOR",
                .product(name: "SwiftyJSON", package: "SwiftyJSON"),
                .product(name: "Logging", package: "swift-log"),
				.product(name: "Copyable", package: "SwiftCopyableMacro"),
                ],
             swiftSettings: [
                .enableUpcomingFeature("InferIsolatedConformances"),
                .enableUpcomingFeature("NonisolatedNonsendingByDefault")
            ]
            ),
        .testTarget(
            name: "MdocDataModel18013Tests",
            dependencies: ["MdocDataModel18013"], resources: [.process("Resources")]),
    ]
)