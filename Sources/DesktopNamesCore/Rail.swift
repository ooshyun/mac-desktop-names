import Foundation

public struct Chip: Equatable {
    public let key: SpaceKey
    public let number: Int
    public let name: String?
    public let color: RGB?
    public let isCurrent: Bool

    public init(key: SpaceKey, number: Int, name: String?, color: RGB?, isCurrent: Bool) {
        self.key = key
        self.number = number
        self.name = name
        self.color = color
        self.isCurrent = isCurrent
    }
}

public struct RailModel: Equatable {
    public let chips: [Chip]

    public init(chips: [Chip]) { self.chips = chips }
}

public func railModel(desktops: [Desktop], labels: [String: Label]) -> RailModel {
    RailModel(chips: desktops.map { desktop in
        let label = labels[desktop.key.raw]
        return Chip(key: desktop.key, number: desktop.number, name: label?.name, color: label?.color, isCurrent: desktop.isCurrent)
    })
}

public func railFrame(display: CGRect, bandBottom: CGFloat, size: CGSize, primaryHeight: CGFloat) -> CGRect {
    CGRect(x: display.midX - size.width / 2,
           y: primaryHeight - (bandBottom + 10 + size.height),
           width: size.width, height: size.height)
}

public func editorOrigin(chipFrame: CGRect, inset: CGFloat, size: CGSize, visible: CGRect) -> CGPoint {
    CGPoint(x: min(max(chipFrame.minX - inset, visible.minX), visible.maxX - size.width),
            y: min(max(chipFrame.minY - inset, visible.minY), visible.maxY - size.height))
}
