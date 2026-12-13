// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "rasq_frame_encoder",
    platforms: [
        .iOS("15.0"),
        .macOS("12.0"),
    ],
    products: [
        .library(name: "rasq-frame-encoder", targets: ["rasq_frame_encoder"]),
    ],
    dependencies: [
        .package(name: "FlutterFramework", path: "../FlutterFramework"),
    ],
    targets: [
        .target(
            name: "rasq_frame_encoder",
            dependencies: [
                .product(name: "FlutterFramework", package: "FlutterFramework"),
            ]
        ),
    ]
)
