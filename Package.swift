// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "pinward",
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "PinwardCore"),
        .testTarget(name: "PinwardCoreTests", dependencies: ["PinwardCore"]),
    ]
)

// The program needs AppKit and the Secure Enclave, so a Mac alone builds it.
#if os(macOS)
    package.targets += [
        .executableTarget(name: "pinward", dependencies: ["PinwardCore"]),
        .testTarget(name: "pinwardTests", dependencies: ["pinward", "PinwardCore"]),
    ]
#endif
