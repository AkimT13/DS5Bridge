// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DS5Bridge",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "DS5Bridge",
            path: "DS5BridgeApp",
            exclude: ["DS5Bridge.entitlements", "Info.plist"],
            linkerSettings: [
                .linkedFramework("GameController"),
                .linkedFramework("CoreHaptics"),
                .linkedFramework("Speech"),
                .linkedFramework("AVFoundation"),
            ]
        ),
    ]
)
