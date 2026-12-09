// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "RulesLawyerCore",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "RulesContent", targets: ["RulesContent"]),
        .library(name: "TermMatcher", targets: ["TermMatcher"]),
        .library(name: "Feed", targets: ["Feed"]),
    ],
    targets: [
        .target(name: "RulesContent"),
        .target(name: "TermMatcher", dependencies: ["RulesContent"]),
        .target(name: "Feed", dependencies: ["RulesContent", "TermMatcher"]),
        .testTarget(name: "RulesContentTests", dependencies: ["RulesContent"]),
        .testTarget(name: "TermMatcherTests", dependencies: ["TermMatcher", "RulesContent"]),
        .testTarget(name: "FeedTests", dependencies: ["Feed", "TermMatcher", "RulesContent"]),
    ]
)
