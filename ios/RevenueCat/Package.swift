// swift-tools-version:5.10
import PackageDescription

/// 구독 결제. 소스를 함께 빌드하면 몇 분씩 걸려서 만들어 둔 것을 받는다
let package = Package(
    name: "RevenueCat",
    platforms: [.iOS(.v17)],
    products: [.library(name: "RevenueCat", targets: ["RevenueCat"])],
    targets: [.binaryTarget(name: "RevenueCat", url: "https://github.com/RevenueCat/purchases-ios/releases/download/5.115.1/RevenueCat.xcframework.zip",
                            checksum: "3474f466259576db4947dbdb834b8b35e40752aebab9b5a1f29130fbfd5fbe51")]
)
