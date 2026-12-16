// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PadDial",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "PadDial", targets: ["PadDial"])],
    targets: [
        .target(name: "PadDialCore"),
        .target(name: "TrackpadBridge", linkerSettings: [.linkedFramework("CoreFoundation"), .linkedFramework("CoreGraphics")]),
        .executableTarget(name: "PadDial", dependencies: ["PadDialCore", "TrackpadBridge"],
            linkerSettings: [.linkedFramework("AppKit"), .linkedFramework("CoreAudio"),
                             .linkedFramework("CoreGraphics"), .linkedFramework("ServiceManagement")]),
        .testTarget(name: "PadDialCoreTests", dependencies: ["PadDialCore"])
    ]
)
