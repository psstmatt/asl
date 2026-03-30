// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "SoraArchiveKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16)
    ],
    products: [
        .library(name: "SoraArchiveKit", targets: ["SoraArchiveKit"])
    ],
    targets: [
        .target(name: "SoraArchiveKit"),
        .testTarget(
            name: "SoraArchiveKitTests",
            dependencies: ["SoraArchiveKit"],
            resources: [
                .copy("Ingestion/Fixtures")
            ]
        )
    ]
)
