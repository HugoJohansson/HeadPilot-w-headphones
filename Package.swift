// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AirMouse",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "AirMouse",
            path: "Sources/AirMouse",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreMotion"),
                .linkedFramework("Carbon"),
                .linkedFramework("MediaPlayer"),
            ]
        )
    ]
)
