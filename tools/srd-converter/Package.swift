// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "SRDConverter",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "srd-converter", targets: ["SRDConverter"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
        .package(path: "../../Packages/RulesLawyerCore"),
    ],
    targets: [
        .target(
            name: "SRDConverterCore",
            dependencies: [.product(name: "RulesContent", package: "RulesLawyerCore")]
        ),
        .executableTarget(
            name: "SRDConverter",
            dependencies: [
                "SRDConverterCore",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(
            name: "SRDConverterCoreTests",
            dependencies: ["SRDConverterCore", .product(name: "RulesContent", package: "RulesLawyerCore")]
        ),
    ]
)
