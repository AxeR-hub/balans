// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "BalanceCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "BalanceCore", targets: ["BalanceCore"])],
    targets: [
        .target(name: "BalanceCore"),
        .testTarget(name: "BalanceCoreTests", dependencies: ["BalanceCore"])
    ]
)
