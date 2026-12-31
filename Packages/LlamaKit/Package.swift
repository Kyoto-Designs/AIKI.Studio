// swift-tools-version: 5.10
import PackageDescription

// llama.cpp oficial (ggml-org), pinado por release + checksum SHA-256 do zip.
// Atualizar = mudar URL e checksum juntos (swift package compute-checksum).
let package = Package(
    name: "LlamaKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "LlamaKit", targets: ["LlamaKit"])],
    targets: [
        .binaryTarget(
            name: "llama",
            url: "https://github.com/ggml-org/llama.cpp/releases/download/b11887/llama-b11887-xcframework.zip",
            checksum: "85aa7c9195918470c2de8dadf432bd8d01f5f7de2a4e65c1014491880ce673b6"
        ),
        .target(name: "LlamaKit", dependencies: ["llama"], linkerSettings: [.unsafeFlags(["-weak_framework", "llama"])])
    ]
)
