// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "CookiePanda",
    defaultLocalization: "en",
    platforms: [
        .tvOS(.v16),
        .iOS(.v15),
    ],
    products: [
        .library(name: "CookiePanda", targets: ["CookiePanda"]),
    ],
    targets: [
        .target(
            name: "CookiePanda",
            path: "Sources/CookiePanda"
        ),
        .testTarget(
            name: "CookiePandaTests",
            dependencies: ["CookiePanda"],
            path: "Tests/CookiePandaTests"
        ),
    ]
)
