// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "KazFitCore",
    platforms: [.iOS("26.0"), .macOS(.v15)],
    products: [.library(name: "KazFitCore", targets: ["KazFitCore"])],
    targets: [
        .target(name: "KazFitCore", resources: [.process("Resources")]),
        .testTarget(name: "KazFitCoreTests", dependencies: ["KazFitCore"]),
    ]
)
