import AppKit
import DesktopNamesCore

final class DesktopDetails: NSObject, NSTextFieldDelegate {
    private let alert = NSAlert()
    private let nameField = NSTextField()
    private let colorWell = NSColorWell(style: .default)
    private let rgbField = NSTextField()

    init(number: Int, name: String, color: RGB) {
        super.init()
        alert.messageText = "Desktop \(number)"
        alert.informativeText = "Leave the name empty to use the default name."

        nameField.stringValue = name
        nameField.placeholderString = "Desktop \(number)"
        colorWell.color = color.nsColor
        colorWell.target = self
        colorWell.action = #selector(colorWellChanged)
        rgbField.stringValue = color.hexString
        rgbField.placeholderString = "#4C9BFF or 76, 155, 255"
        rgbField.delegate = self

        NSLayoutConstraint.activate([
            nameField.widthAnchor.constraint(equalToConstant: 240),
            colorWell.widthAnchor.constraint(equalToConstant: 44),
            colorWell.heightAnchor.constraint(equalToConstant: 24),
            rgbField.widthAnchor.constraint(equalToConstant: 188)
        ])
        let colorRow = NSStackView(views: [colorWell, rgbField])
        colorRow.spacing = 8
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: "Name"), nameField],
            [NSTextField(labelWithString: "Color"), colorRow]
        ])
        grid.rowSpacing = 10
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.layoutSubtreeIfNeeded()
        grid.setFrameSize(grid.fittingSize)
        alert.accessoryView = grid
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = nameField
    }

    func run() -> (name: String, color: RGB)? {
        let response = alert.runModal()
        colorWell.deactivate()
        NSColorPanel.shared.orderOut(nil)
        guard response == .alertFirstButtonReturn else { return nil }
        // An input method may still be composing the last syllable of the name.
        if let editor = nameField.currentEditor() as? NSTextView, editor.hasMarkedText() {
            editor.unmarkText()
        }
        return (nameField.stringValue, RGB(parsing: rgbField.stringValue) ?? RGB(colorWell.color))
    }

    @objc private func colorWellChanged() {
        rgbField.stringValue = RGB(colorWell.color).hexString
    }

    func controlTextDidChange(_ notification: Notification) {
        if let rgb = RGB(parsing: rgbField.stringValue) {
            colorWell.color = rgb.nsColor
        }
    }
}

extension RGB {
    var nsColor: NSColor {
        NSColor(srgbRed: CGFloat(red) / 255, green: CGFloat(green) / 255, blue: CGFloat(blue) / 255, alpha: 1)
    }

    init(_ color: NSColor) {
        let srgb = color.usingColorSpace(.sRGB) ?? .white
        func channel(_ value: CGFloat) -> UInt8 { UInt8(max(0, min(255, (value * 255).rounded()))) }
        self.init(red: channel(srgb.redComponent), green: channel(srgb.greenComponent), blue: channel(srgb.blueComponent))
    }
}
