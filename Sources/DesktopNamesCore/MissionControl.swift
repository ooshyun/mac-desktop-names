import Foundation
import CoreGraphics
import ApplicationServices

public struct SpacesBar: Equatable {
    public let displayID: String
    public let displayBounds: CGRect
    public let bandBottom: CGFloat

    public init(displayID: String, displayBounds: CGRect, bandBottom: CGFloat) {
        self.displayID = displayID
        self.displayBounds = displayBounds
        self.bandBottom = bandBottom
    }
}

// Measured on macOS 27.2.1: the visible band ends 56pt above its window's bottom edge.
private let measuredSpacesBarBottomInset: CGFloat = 56

private let spacesBarLayer = 14
// Measured on macOS 27.2.1: when Mission Control starts closing, its full-screen shield
// disappears about 125 ms before the Spaces bar does.
private let shieldLayer = 19

public func spacesBars(windows: [[String: Any]], displays: [(id: String, bounds: CGRect)]) -> [SpacesBar] {
    let frames = windows.compactMap(windowManagerFrame)
    return displays.compactMap { display in
        let anchored = frames.filter { frame in
            abs(frame.bounds.minX - display.bounds.minX) <= 1 &&
                abs(frame.bounds.minY - display.bounds.minY) <= 1 &&
                abs(frame.bounds.width - display.bounds.width) <= 1
        }
        guard anchored.contains(where: { $0.layer == shieldLayer }),
              let bar = anchored.first(where: { $0.layer == spacesBarLayer }) else { return nil }
        return SpacesBar(displayID: display.id, displayBounds: display.bounds,
                         bandBottom: bar.bounds.maxY - measuredSpacesBarBottomInset)
    }
}

private func windowManagerFrame(_ window: [String: Any]) -> (layer: Int, bounds: CGRect)? {
    guard window[kCGWindowOwnerName as String] as? String == "WindowManager",
          let layer = window[kCGWindowLayer as String] as? Int,
          let values = window[kCGWindowBounds as String] as? [String: Any],
          let bounds = CGRect(dictionaryRepresentation: values as CFDictionary) else { return nil }
    return (layer, bounds)
}

public func desktopNumber(fromTitle title: String) -> Int? {
    title.split(separator: " ").last.flatMap { Int($0) }
}

public func displayUUID(_ id: CGDirectDisplayID) -> String {
    CFUUIDCreateString(nil, CGDisplayCreateUUIDFromDisplayID(id).takeRetainedValue()) as String
}

public func currentSpacesBars() -> [SpacesBar] {
    var count: UInt32 = 0
    guard CGGetActiveDisplayList(0, nil, &count) == .success, count > 0 else { return [] }
    var ids = [CGDirectDisplayID](repeating: 0, count: Int(count))
    guard CGGetActiveDisplayList(count, &ids, &count) == .success else { return [] }
    let displays = ids.prefix(Int(count)).map { (id: displayUUID($0), bounds: CGDisplayBounds($0)) }
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    return spacesBars(windows: windows, displays: displays)
}
