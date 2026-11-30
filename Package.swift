// swift-tools-version: 6.1
import PackageDescription

let package = Package(
    name: "BambuddyCertInstaller",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/Fermium/fermium-kit", .upToNextMinor(from: "0.4.2")),
    ],
    targets: [
        .target(name: "CertKit"),
        .executableTarget(
            name: "BambuddyCertInstaller",
            dependencies: [
                "CertKit",
                .product(name: "FermiumCore", package: "fermium-kit"),
                .product(name: "FermiumUI", package: "fermium-kit"),
                .product(name: "FermiumUpdates", package: "fermium-kit"),
            ]
        ),
        .testTarget(name: "CertKitTests", dependencies: ["CertKit"]),
        .testTarget(
            name: "CopyTests",
            dependencies: [.product(name: "FermiumTesting", package: "fermium-kit")]
        ),
    ]
)
