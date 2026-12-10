// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerApp",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "LiveSession", targets: ["LiveSession"]),
        .library(name: "AppUI", targets: ["AppUI"]),
    ],
    dependencies: [
        .package(path: "../RulesLawyerCore"),
        .package(path: "../Listening"),
        .package(path: "../PackStore"),
    ],
    targets: [
        .target(
            name: "LiveSession",
            dependencies: [
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .target(
            name: "AppUI",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .testTarget(
            name: "LiveSessionTests",
            dependencies: [
                "LiveSession",
                .product(name: "RulesContent", package: "RulesLawyerCore"),
                .product(name: "TermMatcher", package: "RulesLawyerCore"),
                .product(name: "Feed", package: "RulesLawyerCore"),
                .product(name: "Listening", package: "Listening"),
                .product(name: "PackStore", package: "PackStore"),
            ]
        ),
        .testTarget(name: "AppUITests", dependencies: ["AppUI"]),
    ]
)
