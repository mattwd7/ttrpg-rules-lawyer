// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "EvalHarness",
    platforms: [.macOS("26.0")],
    products: [
        .executable(name: "eval-harness", targets: ["EvalHarness"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        .target(name: "EvalCore"),
        .executableTarget(
            name: "EvalHarness",
            dependencies: [
                "EvalCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ]
        ),
        .testTarget(name: "EvalCoreTests", dependencies: ["EvalCore"]),
    ]
)
