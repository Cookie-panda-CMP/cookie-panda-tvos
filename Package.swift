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
            path: "Tests/CookiePandaTests",
            // Symlink to the shared sdks/gpp-test-vectors.json, bundled so the
            // simulator never reads the host path directly.
            resources: [.copy("gpp-test-vectors.json")]
        ),
    ]
)
