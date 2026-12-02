// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "LocalizationGate",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "LocalizationGate", targets: ["LocalizationGate"]),
        // Sample catalog, ledger and guides for the demo app and the tests. Not needed in your app.
        .library(name: "LocalizationGateFixtures", targets: ["LocalizationGateFixtures"])
    ],
    targets: [
        .target(name: "LocalizationGate"),
        .target(name: "LocalizationGateFixtures", dependencies: ["LocalizationGate"]),
        .testTarget(name: "LocalizationGateTests", dependencies: ["LocalizationGate", "LocalizationGateFixtures"])
    ]
)
