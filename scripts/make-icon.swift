// Draws the Rail app icon and writes Resources/AppIcon.icns and docs/icon.png.
// Run from the repository root: swift scripts/make-icon.swift
import AppKit
import SwiftUI

extension Color {
    init(hex: Int) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

/// The rail of named chips the app shows in Mission Control, on Apple's 1024-point macOS
/// icon grid: an 824-point body inset 100 points, with continuous corners.
struct RailIcon: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 185, style: .continuous)
                .fill(Color(hex: 0x1C2333))
                .frame(width: 824, height: 824)
                .shadow(color: .black.opacity(0.28), radius: 12, y: 10)
                .offset(x: 100, y: 100)
            chip(top: 267, dot: 0x4C9BFF, bar: 334, current: true)
            chip(top: 438, dot: 0xFF9F43, bar: 235, current: false)
            chip(top: 610, dot: 0x2EC4B6, bar: 285, current: false)
        }
        .frame(width: 1024, height: 1024, alignment: .topLeading)
    }

    private func chip(top: CGFloat, dot: Int, bar: CGFloat, current: Bool) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(Color.white.opacity(current ? 0.18 : 0.07)).frame(width: 589, height: 147)
            Circle().fill(Color(hex: dot)).frame(width: 67, height: 67).offset(x: 50)
            Capsule().fill(Color.white).frame(width: bar, height: 43).offset(x: 147)
        }
        .offset(x: 218, y: top)
    }
}

@MainActor
func png(pixels: Int) -> Data {
    let renderer = ImageRenderer(content: RailIcon())
    renderer.scale = CGFloat(pixels) / 1024
    guard let image = renderer.cgImage,
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { fatalError("could not render \(pixels) px") }
    return data
}

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root.appendingPathComponent("build/AppIcon.iconset")
let fm = FileManager.default
for dir in [iconset, root.appendingPathComponent("Resources"), root.appendingPathComponent("docs")] {
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
}

MainActor.assumeIsolated {
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let suffix = scale == 2 ? "@2x" : ""
            let file = iconset.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
            try! png(pixels: points * scale).write(to: file)
        }
    }
    try! png(pixels: 256).write(to: root.appendingPathComponent("docs/icon.png"))
}

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", root.appendingPathComponent("Resources/AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
print("Wrote Resources/AppIcon.icns and docs/icon.png")
