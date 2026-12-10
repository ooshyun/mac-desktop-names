import AppKit
import DesktopNamesCore

// Mission Control routes every click to itself (measured at window levels up to the shielding
// level), so a chip cannot be edited in place there. This panel reopens the clicked chip as an
// editor at the same spot once Mission Control has closed.
final class NameEditor: NSPanel, NSTextFieldDelegate, NSWindowDelegate {
    private static let inset: CGFloat = 5
    private let field = NSTextField()
    private var onFinish: ((String?) -> Void)?

    init(chip: Chip, chipFrame: NSRect, onFinish: @escaping (String?) -> Void) {
        self.onFinish = onFinish
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        delegate = self

        field.stringValue = chip.name ?? ""
        field.placeholderString = "Desktop \(chip.number)"
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 13, weight: .medium)
        field.textColor = .white
        field.delegate = self
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.widthAnchor.constraint(equalToConstant: 190).isActive = true

        let chipView = RailPanel.chipView(chip, nameView: field)
        chipView.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.2).cgColor
        let content = RailPanel.container(chipView, solid: true)
        contentView = content
        let size = content.fittingSize
        setContentSize(NSSize(width: ceil(size.width), height: ceil(size.height)))
        let center = NSPoint(x: chipFrame.midX, y: chipFrame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? NSScreen.main
        setFrameOrigin(editorOrigin(chipFrame: chipFrame, inset: Self.inset, size: frame.size,
                                    visible: screen?.visibleFrame ?? chipFrame))
    }

    override var canBecomeKey: Bool { true }

    func begin() {
        makeKeyAndOrderFront(nil)
        makeFirstResponder(field)
        field.currentEditor()?.selectAll(nil)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            finish(save: true)
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            finish(save: false)
            return true
        default:
            return false
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        finish(save: true)
    }

    private func finish(save: Bool) {
        guard let onFinish else { return }
        self.onFinish = nil
        // Clicking away while an input method is still composing (Korean, Japanese) must keep
        // the composed syllable rather than drop it.
        if let editor = field.currentEditor() as? NSTextView, editor.hasMarkedText() {
            editor.unmarkText()
        }
        let text = field.stringValue
        orderOut(nil)
        onFinish(save ? text : nil)
    }
}
