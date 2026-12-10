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

public func spacesBars(windows: [[String: Any]], displays: [(id: String, bounds: CGRect)]) -> [SpacesBar] {
    displays.compactMap { display in
        for window in windows {
            guard window[kCGWindowOwnerName as String] as? String == "WindowManager",
                  window[kCGWindowLayer as String] as? Int == 14,
                  let values = window[kCGWindowBounds as String] as? [String: Any],
                  let bounds = CGRect(dictionaryRepresentation: values as CFDictionary),
                  abs(bounds.minX - display.bounds.minX) <= 1,
                  abs(bounds.minY - display.bounds.minY) <= 1,
                  abs(bounds.width - display.bounds.width) <= 1 else { continue }
            return SpacesBar(displayID: display.id, displayBounds: display.bounds,
                             bandBottom: bounds.maxY - measuredSpacesBarBottomInset)
        }
        return nil
    }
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
