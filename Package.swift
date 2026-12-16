// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FormnilKit",
    platforms: [.macOS(.v14)],
    products: [.library(name: "FormnilKit", targets: ["FormnilKit"])],
    targets: [
        .target(name: "FormnilKit"),
        .testTarget(name: "FormnilKitTests", dependencies: ["FormnilKit"])
    ]
)
