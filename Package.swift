// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Dictado",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Dictado", targets: ["Dictado"]),
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", exact: "1.1.1"),
    ],
    targets: [
        // Pure logic with no AppKit dependency: hotkey state machine,
        // history storage and text cleanup. Fully unit-tested.
        .target(
            name: "DictadoCore",
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        // The macOS app: menu bar, event tap, audio, WhisperKit, paste.
        .executableTarget(
            name: "Dictado",
            dependencies: [
                "DictadoCore",
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "DictadoCoreTests",
            dependencies: ["DictadoCore"]
        ),
    ]
)
