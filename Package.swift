// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CharacterExportPlayer",
    platforms: [.macOS("15.8")],
    products: [
        .library(name: "CharacterExportPlayer", targets: ["CharacterExportPlayer"]),
    ],
    dependencies: [
        .package(url: "https://github.com/weichsel/ZIPFoundation.git", exact: "0.9.20"),
        .package(url: "https://github.com/jvcleave/CMCaptureKit.git", revision: "05a3d740602fd695632dca82b07513bc35bf93fc"),
        .package(url: "https://github.com/jvcleave/MessUSDZImportKIt.git", revision: "0b5728c38eb8d04d4f5b74b40865f126424b7674"),
    ],
    targets: [
        .target(name: "CharacterExportPlayer", dependencies: [
            .product(name: "ZIPFoundation", package: "ZIPFoundation"),
            .product(name: "CMData", package: "CMCaptureKit"),
            .product(name: "MessUSDZImportKit", package: "MessUSDZImportKIt"),
        ]),
        .testTarget(name: "CharacterExportPlayerTests", dependencies: [
            "CharacterExportPlayer",
            .product(name: "CMData", package: "CMCaptureKit"),
        ]),
    ],
)
