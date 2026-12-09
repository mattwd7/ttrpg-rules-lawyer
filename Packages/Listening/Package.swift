// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Listening",
    platforms: [.iOS("26.0"), .macOS("26.0")],
    products: [
        .library(name: "Listening", targets: ["Listening"]),
    ],
    targets: [
        .target(name: "Listening"),
        .testTarget(name: "ListeningTests", dependencies: ["Listening"]),
    ]
)
