import Foundation
import CoreGraphics

@_silgen_name("CGSMainConnectionID") private func CGSMainConnectionID() -> UInt32
@_silgen_name("CGSCopyManagedDisplaySpaces") private func CGSCopyManagedDisplaySpaces(_ connection: UInt32) -> CFArray
@_silgen_name("CGSAddWindowsToSpaces") private func CGSAddWindowsToSpaces(_ connection: UInt32, _ windows: CFArray, _ spaces: CFArray)

public struct SpaceKey: Hashable {
    public let raw: String

    public init(raw: String) { self.raw = raw }
}

public struct Desktop: Equatable {
    public let key: SpaceKey
    public let number: Int
    public let isCurrent: Bool

    public init(key: SpaceKey, number: Int, isCurrent: Bool) {
        self.key = key
        self.number = number
        self.isCurrent = isCurrent
    }
}

public struct DisplaySpaces: Equatable {
    public let displayID: String
    public let desktops: [Desktop]
    public let spaceIDs: [Int]

    public init(displayID: String, desktops: [Desktop], spaceIDs: [Int]) {
        self.displayID = displayID
        self.desktops = desktops
        self.spaceIDs = spaceIDs
    }
}

// Mission Control numbers desktops across all displays in this order ("Desktop 6" on a
// second display after five on the first), so numbering continues between displays.
public func parseDisplaySpaces(_ raw: [[String: Any]]) -> [DisplaySpaces] {
    var numbered = 0
    return raw.compactMap { display in
        guard let id = display["Display Identifier"] as? String,
              let spaces = display["Spaces"] as? [[String: Any]] else { return nil }
        let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int
        var desktops: [Desktop] = []
        for space in spaces {
            guard space["type"] as? Int == 0,
                  let managedID = space["ManagedSpaceID"] as? Int,
                  let uuid = space["uuid"] as? String else { continue }
            numbered += 1
            desktops.append(Desktop(
                key: SpaceKey(raw: uuid.isEmpty ? "id:\(managedID)" : uuid),
                number: numbered,
                isCurrent: managedID == current
            ))
        }
        return DisplaySpaces(displayID: id, desktops: desktops,
                             spaceIDs: spaces.compactMap { $0["ManagedSpaceID"] as? Int })
    }
}

public func readDisplaySpaces() -> [DisplaySpaces] {
    let raw = CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as? [[String: Any]] ?? []
    return parseDisplaySpaces(raw).map { display in
        DisplaySpaces(
            displayID: display.displayID == "Main" ? displayUUID(CGMainDisplayID()) : display.displayID,
            desktops: display.desktops,
            spaceIDs: display.spaceIDs
        )
    }
}

// Measured on macOS 27.2.1: a stationary, all-spaces panel shown during Mission Control is
// pinned to the one Space it first appeared on and stays hidden on every other desktop.
// Dropping .stationary keeps it off Mission Control entirely, so membership is set explicitly.
public func addWindow(_ windowNumber: Int, toSpaces spaceIDs: [Int]) {
    CGSAddWindowsToSpaces(CGSMainConnectionID(), [windowNumber] as CFArray, spaceIDs as CFArray)
}
