// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "ForUSCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "ForUSCore", targets: ["ForUSCore"])],
    targets: [
        .target(name: "ForUSCore"),
        .testTarget(name: "ForUSCoreTests", dependencies: ["ForUSCore"]),
    ]
)
