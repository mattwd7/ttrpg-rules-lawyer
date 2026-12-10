// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "PackStore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "PackStore", targets: ["PackStore"]),
    ],
    dependencies: [
        .package(path: "../RulesLawyerCore"),
        .package(url: "https://github.com/groue/GRDB.swift", exact: "7.12.1"),
    ],
    targets: [
        .target(
            name: "PackStore",
            dependencies: [
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .testTarget(
            name: "PackStoreTests",
            dependencies: [
                "PackStore",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
            ]
        ),
    ]
)
