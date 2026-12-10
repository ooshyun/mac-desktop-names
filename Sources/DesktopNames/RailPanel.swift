import AppKit
import DesktopNamesCore

final class RailPanel: NSPanel {
    private(set) var model: RailModel?
    private var chips: [(chip: Chip, view: NSView)] = []
    private var hovered: SpaceKey?

    private static let palette: [NSColor] = [
        color(0x4c9bff), color(0xff9f43), color(0x2ec4b6),
        color(0xb18cff), color(0xff6b9a), color(0xffd166)
    ]

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
        ignoresMouseEvents = true
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func render(_ model: RailModel) {
        guard self.model != model else { return }
        self.model = model
        chips = model.chips.map { chip in (chip, Self.chipView(chip, nameView: Self.nameLabel(chip))) }
        let row = NSStackView(views: chips.map(\.view))
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 4
        let rail = Self.container(row)
        contentView = rail
        let size = rail.fittingSize
        setContentSize(NSSize(width: ceil(size.width), height: ceil(size.height)))
        rail.layoutSubtreeIfNeeded()
        hovered = nil
        applyHighlight()
    }

    func show() {
        guard !isVisible else { return }
        alphaValue = 0
        orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            animator().alphaValue = 1
        }
    }

    func chip(at point: NSPoint) -> (chip: Chip, frame: NSRect)? {
        guard isVisible, frame.contains(point) else { return nil }
        for entry in chips {
            let rect = convertToScreen(entry.view.convert(entry.view.bounds, to: nil))
            if rect.contains(point) { return (entry.chip, rect) }
        }
        return nil
    }

    func setHovered(_ key: SpaceKey?) {
        guard key != hovered else { return }
        hovered = key
        applyHighlight()
    }

    private func applyHighlight() {
        for entry in chips {
            let isHovered = entry.chip.key == hovered
            entry.view.layer?.backgroundColor = NSColor.white.withAlphaComponent((entry.chip.isCurrent ? 0.2 : 0) + (isHovered ? 0.08 : 0)).cgColor
            entry.view.layer?.borderWidth = isHovered ? 1 : 0
            entry.view.layer?.borderColor = NSColor.white.withAlphaComponent(0.6).cgColor
        }
    }

    static func container(_ content: NSView, solid: Bool = false) -> NSView {
        if solid {
            let box = NSView()
            box.wantsLayer = true
            box.layer?.cornerRadius = 14
            box.layer?.backgroundColor = NSColor(white: 0.12, alpha: 0.96).cgColor
            embed(content, in: box, horizontal: 5, vertical: 5)
            return box
        }
        let rail = NSVisualEffectView()
        rail.material = .hudWindow
        rail.blendingMode = .behindWindow
        rail.state = .active
        rail.appearance = NSAppearance(named: .darkAqua)
        rail.wantsLayer = true
        rail.layer?.cornerRadius = 14
        rail.layer?.masksToBounds = true
        embed(content, in: rail, horizontal: 5, vertical: 5)
        return rail
    }

    static func chipView(_ chip: Chip, nameView: NSView) -> NSView {
        let number = NSTextField(labelWithString: String(chip.number))
        number.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        number.textColor = .white.withAlphaComponent(0.55)

        let dot = NSView()
        dot.wantsLayer = true
        let dotColor = chip.color.flatMap { palette.indices.contains($0) ? palette[$0] : nil } ?? color(0xa0a4ad)
        dot.layer?.backgroundColor = dotColor.cgColor
        dot.layer?.cornerRadius = 4
        dot.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            dot.widthAnchor.constraint(equalToConstant: 8),
            dot.heightAnchor.constraint(equalToConstant: 8)
        ])

        let row = NSStackView(views: [number, dot, nameView])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 7
        let chipView = NSView()
        chipView.wantsLayer = true
        chipView.layer?.cornerRadius = 10
        embed(row, in: chipView, horizontal: 10, vertical: 6)
        return chipView
    }

    private static func nameLabel(_ chip: Chip) -> NSTextField {
        let name = NSTextField(labelWithString: chip.name ?? "Desktop \(chip.number)")
        name.font = .systemFont(ofSize: 13, weight: .medium)
        name.textColor = .white.withAlphaComponent(chip.name == nil ? 0.45 : 1)
        name.lineBreakMode = .byTruncatingTail
        name.maximumNumberOfLines = 1
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.widthAnchor.constraint(lessThanOrEqualToConstant: 190).isActive = true
        return name
    }

    private static func embed(_ row: NSView, in container: NSView, horizontal: CGFloat, vertical: CGFloat) {
        row.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(row)
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: horizontal),
            row.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -horizontal),
            row.topAnchor.constraint(equalTo: container.topAnchor, constant: vertical),
            row.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -vertical)
        ])
    }

    private static func color(_ rgb: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}
