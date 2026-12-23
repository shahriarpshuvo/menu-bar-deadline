// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Deadline",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.7", traits: ["TTS", "NemoTextProcessing"]),
    ],
    targets: [
        .executableTarget(name: "Deadline", dependencies: [.product(name: "FluidAudio", package: "FluidAudio")]),
        .testTarget(name: "DeadlineTests", dependencies: ["Deadline"]),
    ],
    swiftLanguageModes: [.v5]
)
