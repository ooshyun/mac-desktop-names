import Foundation
import CoreGraphics

@_silgen_name("CGSMainConnectionID") private func CGSMainConnectionID() -> UInt32
@_silgen_name("CGSCopyManagedDisplaySpaces") private func CGSCopyManagedDisplaySpaces(_ connection: UInt32) -> CFArray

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

    public init(displayID: String, desktops: [Desktop]) {
        self.displayID = displayID
        self.desktops = desktops
    }
}

public func parseDisplaySpaces(_ raw: [[String: Any]]) -> [DisplaySpaces] {
    raw.compactMap { display in
        guard let id = display["Display Identifier"] as? String,
              let spaces = display["Spaces"] as? [[String: Any]] else { return nil }
        let current = (display["Current Space"] as? [String: Any])?["ManagedSpaceID"] as? Int
        var desktops: [Desktop] = []
        for space in spaces {
            guard space["type"] as? Int == 0,
                  let managedID = space["ManagedSpaceID"] as? Int,
                  let uuid = space["uuid"] as? String else { continue }
            desktops.append(Desktop(
                key: SpaceKey(raw: uuid.isEmpty ? "id:\(managedID)" : uuid),
                number: desktops.count + 1,
                isCurrent: managedID == current
            ))
        }
        return DisplaySpaces(displayID: id, desktops: desktops)
    }
}

public func readDisplaySpaces() -> [DisplaySpaces] {
    let raw = CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as? [[String: Any]] ?? []
    return parseDisplaySpaces(raw).map { display in
        DisplaySpaces(
            displayID: display.displayID == "Main" ? displayUUID(CGMainDisplayID()) : display.displayID,
            desktops: display.desktops
        )
    }
}
