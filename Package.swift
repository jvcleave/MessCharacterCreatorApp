// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "CharacterExportPlayer",
    platforms: [.macOS("15.8")],
    products: [
        .library(name: "CharacterExportPlayer", targets: ["CharacterExportPlayer"]),
    ],
    dependencies: [
        .package(url: "https://github.com/jvcleave/MessUSDZImportKIt.git", revision: "666bb6033db95cca7d2370bc55ca35391851eaed"),
    ],
    targets: [
        .target(name: "CharacterExportPlayer", dependencies: [
            .product(name: "MessUSDZImportKit", package: "MessUSDZImportKIt"),
        ]),
        .testTarget(name: "CharacterExportPlayerTests", dependencies: ["CharacterExportPlayer"]),
    ],
)
