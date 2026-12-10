// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "DesktopNames",
    platforms: [.macOS(.v14)],
    products: [.library(name: "DesktopNamesCore", targets: ["DesktopNamesCore"])],
    targets: [
        .target(name: "DesktopNamesCore"),
        .testTarget(name: "DesktopNamesCoreTests", dependencies: ["DesktopNamesCore"])
    ]
)
