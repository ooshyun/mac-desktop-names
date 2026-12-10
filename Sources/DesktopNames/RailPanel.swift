import AppKit
import DesktopNamesCore

final class RailPanel: NSPanel {
    private(set) var model: RailModel?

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
        let rail = NSVisualEffectView()
        rail.material = .hudWindow
        rail.blendingMode = .behindWindow
        rail.state = .active
        rail.appearance = NSAppearance(named: .darkAqua)
        rail.wantsLayer = true
        rail.layer?.cornerRadius = 14
        rail.layer?.masksToBounds = true
        let row = NSStackView(views: model.chips.map(Self.chipView))
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 4
        Self.embed(row, in: rail, horizontal: 5, vertical: 5)
        contentView = rail
        let size = rail.fittingSize
        setContentSize(NSSize(width: ceil(size.width), height: ceil(size.height)))
        rail.layoutSubtreeIfNeeded()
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

    private static func chipView(_ chip: Chip) -> NSView {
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

        let name = NSTextField(labelWithString: chip.name ?? "Desktop \(chip.number)")
        name.font = .systemFont(ofSize: 13, weight: .medium)
        name.textColor = .white.withAlphaComponent(chip.name == nil ? 0.45 : 1)
        name.lineBreakMode = .byTruncatingTail
        name.maximumNumberOfLines = 1
        name.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        name.widthAnchor.constraint(lessThanOrEqualToConstant: 190).isActive = true

        let row = NSStackView(views: [number, dot, name])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 7
        let chipView = NSView()
        chipView.wantsLayer = true
        chipView.layer?.cornerRadius = 10
        chipView.layer?.backgroundColor = NSColor.white.withAlphaComponent(chip.isCurrent ? 0.2 : 0).cgColor
        embed(row, in: chipView, horizontal: 10, vertical: 6)
        return chipView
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
