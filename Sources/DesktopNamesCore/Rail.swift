import Foundation

public struct Chip: Equatable {
    public let number: Int
    public let name: String?
    public let color: Int?
    public let isCurrent: Bool

    public init(number: Int, name: String?, color: Int?, isCurrent: Bool) {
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
        return Chip(number: desktop.number, name: label?.name, color: label?.color, isCurrent: desktop.isCurrent)
    })
}

public func railFrame(display: CGRect, bandBottom: CGFloat, size: CGSize, primaryHeight: CGFloat) -> CGRect {
    CGRect(x: display.midX - size.width / 2,
           y: primaryHeight - (bandBottom + 10 + size.height),
           width: size.width, height: size.height)
}
