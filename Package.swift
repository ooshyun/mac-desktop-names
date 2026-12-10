// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DesktopNames",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "DesktopNamesCore", targets: ["DesktopNamesCore"]),
        .executable(name: "DesktopNames", targets: ["DesktopNames"])
    ],
    targets: [
        .target(name: "DesktopNamesCore"),
        .executableTarget(name: "DesktopNames", dependencies: ["DesktopNamesCore"]),
        .testTarget(name: "DesktopNamesCoreTests", dependencies: ["DesktopNamesCore"])
    ]
)
