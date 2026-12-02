// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Dictado",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "Dictado", targets: ["Dictado"]),
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/argmax-oss-swift.git", exact: "1.1.1"),
        // AI editor (ADR 0013): Qwen3.5-4B on the GPU with MLX. The Foundation
        // Models bridge trait is off: Dictado calls Apple's model directly.
        .package(url: "https://github.com/ml-explore/mlx-swift-lm", .upToNextMinor(from: "3.33.0"), traits: []),
        .package(url: "https://github.com/huggingface/swift-huggingface", .upToNextMinor(from: "1.0.1")),
        .package(url: "https://github.com/huggingface/swift-transformers", .upToNextMinor(from: "1.4.0")),
    ],
    targets: [
        // Pure logic with no AppKit dependency: hotkey state machine,
        // history storage and text cleanup. Fully unit-tested.
        .target(
            name: "DictadoCore",
            linkerSettings: [.linkedLibrary("sqlite3")]
        ),
        // The macOS app: menu bar, event tap, audio, WhisperKit, AI editor, paste.
        .executableTarget(
            name: "Dictado",
            dependencies: [
                "DictadoCore",
                .product(name: "WhisperKit", package: "argmax-oss-swift"),
                .product(name: "MLXLLM", package: "mlx-swift-lm"),
                .product(name: "MLXLMCommon", package: "mlx-swift-lm"),
                .product(name: "MLXHuggingFace", package: "mlx-swift-lm"),
                .product(name: "HuggingFace", package: "swift-huggingface"),
                .product(name: "Tokenizers", package: "swift-transformers"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "DictadoCoreTests",
            dependencies: ["DictadoCore"]
        ),
    ]
)
