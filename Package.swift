// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Flanvas",
    platforms: [.iOS(.v14), .macOS(.v12)],
    products: [
        .library(name: "Flanvas", targets: ["Flanvas"])
    ],
    targets: [
        .target(name: "Flanvas"),
        .testTarget(name: "FlanvasTests", dependencies: ["Flanvas"], resources: [.copy("Fixtures")])
    ]
)
