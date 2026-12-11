import AppKit
import DesktopNamesCore
import os

private let log = Logger(subsystem: "local.desktopnames", category: "overlay")

final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    struct ChipTarget: Equatable {
        let chip: Chip
        let frame: NSRect
    }

    enum Phase: Equatable {
        case off, waiting, showing
        case dismissed(at: Date, target: ChipTarget?)
        case editing(ChipTarget)

        var name: String {
            switch self {
            case .off: "off"
            case .waiting: "waiting"
            case .showing: "showing"
            case .dismissed(_, let target): target == nil ? "dismissed" : "dismissed on chip"
            case .editing: "editing"
            }
        }
    }

    // A click in Mission Control usually closes it, but the Spaces bar window outlives the
    // click by 0.5-1 s (measured). Clicks that keep it open (drag, "+") restore the rail.
    private static let dismissRecovery: TimeInterval = 1.5

    private let store = LabelStore(defaults: .standard)
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private var clickMonitor: Any?
    private var panels: [String: RailPanel] = [:]
    private var editor: NameEditor?
    private var clickTap: ClickTap?
    private var desktopButtons: [Int: AXUIElement] = [:]
    private(set) var phase: Phase = .off

    /// The app icon's three named chips as dots and lines. A template image, so the menu bar
    /// tints it for light and dark appearances.
    private static func railMenuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.setFill()
            let rows: [(centerY: CGFloat, barWidth: CGFloat)] = [(4.5, 8.5), (9, 6), (13.5, 7.5)]
            for row in rows {
                NSBezierPath(ovalIn: NSRect(x: 2.1, y: row.centerY - 1.5, width: 3, height: 3)).fill()
                let bar = NSRect(x: 7, y: row.centerY - 0.9, width: row.barWidth, height: 1.8)
                NSBezierPath(roundedRect: bar, xRadius: 0.9, yRadius: 0.9).fill()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Desktop Names"
        return image
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Self.railMenuBarImage()
        item.button?.toolTip = "Desktop Names"
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard let self, self.phase == .showing else { return }
            // The monitor fires 0.2-0.5 s after the click (measured), so the pointer may have
            // moved on; a window-less event carries the click's own screen location.
            let point = event.locationInWindow
            let hit = self.store.renameOnClick ? self.panels.values.lazy.compactMap { $0.chip(at: point) }.first : nil
            self.transition(to: .dismissed(at: Date(), target: hit.map { ChipTarget(chip: $0.chip, frame: $0.frame) }))
        }
        transition(to: store.enabled ? .waiting : .off)
    }

    func applicationWillTerminate(_ notification: Notification) {
        transition(to: .off)
    }

    private func transition(to next: Phase) {
        timer?.invalidate()
        timer = nil
        log.info("phase \(self.phase.name, privacy: .public) -> \(next.name, privacy: .public)")
        phase = next
        if next != .showing {
            panels.values.forEach { $0.orderOut(nil) }
            desktopButtons = [:]
        } else if clickTap == nil, AXIsProcessTrusted() {
            clickTap = ClickTap { [weak self] point in self?.switchToClickedDesktop(at: point) ?? false }
        }
        switch next {
        case .showing, .dismissed:
            clickTap?.setEnabled(true)
        case .off, .waiting, .editing:
            clickTap?.setEnabled(false)
        }
        let interval: TimeInterval
        switch next {
        case .off:
            return
        case .editing(let target):
            beginEditing(target)
            return
        case .waiting:
            interval = 0.12
        case .showing, .dismissed:
            interval = 1.0 / 30.0
        }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func switchToClickedDesktop(at point: NSPoint) -> Bool {
        guard phase == .showing,
              let hit = panels.values.lazy.compactMap({ $0.chip(at: point) }).first,
              let button = desktopButtons[hit.chip.number] else { return false }
        transition(to: .dismissed(at: Date(), target: store.renameOnClick ? ChipTarget(chip: hit.chip, frame: hit.frame) : nil))
        DispatchQueue.main.async { pressDesktopButton(button) }
        return true
    }

    private func beginEditing(_ target: ChipTarget) {
        let editor = NameEditor(chip: target.chip, chipFrame: target.frame) { [weak self] text in
            guard let self else { return }
            if let text { self.store.setName(text, for: target.chip.key) }
            self.editor = nil
            self.transition(to: self.store.enabled ? .waiting : .off)
        }
        self.editor = editor
        editor.begin()
    }

    private func tick() {
        let bars = currentSpacesBars()
        switch (phase, bars.isEmpty) {
        case (.off, _), (.editing, _), (.waiting, true):
            return
        case (.showing, true):
            transition(to: .waiting)
            return
        case (.dismissed(_, let target), true):
            transition(to: target.map(Phase.editing) ?? .waiting)
            return
        case (.dismissed(let at, _), false) where Date().timeIntervalSince(at) < Self.dismissRecovery:
            return
        case (.waiting, false), (.dismissed, false):
            transition(to: .showing)
        case (.showing, false):
            break
        }
        if clickTap != nil, desktopButtons.isEmpty {
            desktopButtons = missionControlDesktopButtons()
        }
        let spaces = readDisplaySpaces()
        let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
        let mouse = NSEvent.mouseLocation
        let editable = store.renameOnClick
        var visibleDisplays = Set<String>()
        for bar in bars {
            guard let display = spaces.first(where: { $0.displayID == bar.displayID }),
                  !display.desktops.isEmpty else { continue }
            visibleDisplays.insert(bar.displayID)
            let panel = panels[bar.displayID] ?? RailPanel()
            panels[bar.displayID] = panel
            panel.render(railModel(desktops: display.desktops, labels: store.labels))
            // The rail follows the Spaces bar as it expands and collapses; holding it still under
            // the pointer keeps it from moving away just before a click.
            if !panel.isVisible || !editable || !panel.frame.insetBy(dx: -6, dy: -6).contains(mouse) {
                panel.setFrame(railFrame(display: bar.displayBounds, bandBottom: bar.bandBottom,
                                         size: panel.frame.size, primaryHeight: primaryHeight), display: true)
            }
            if !panel.isVisible {
                addWindow(panel.windowNumber, toSpaces: display.spaceIDs)
            }
            panel.show()
            panel.setHovered(editable ? panel.chip(at: mouse)?.chip.key : nil)
        }
        for (id, panel) in panels where !visibleDisplays.contains(id) {
            panel.orderOut(nil)
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let toggle = NSMenuItem(title: "Show Names in Mission Control", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.target = self
        toggle.state = store.enabled ? .on : .off
        menu.addItem(toggle)
        let rename = NSMenuItem(title: "Rename by Clicking Names", action: #selector(toggleRenameOnClick), keyEquivalent: "")
        rename.target = self
        rename.state = store.renameOnClick ? .on : .off
        menu.addItem(rename)
        if !AXIsProcessTrusted() {
            let allow = NSMenuItem(title: "Allow Switching Desktops by Clicking Names…", action: #selector(requestAccessibility), keyEquivalent: "")
            allow.target = self
            menu.addItem(allow)
        }
        menu.addItem(.separator())

        let displays = readDisplaySpaces()
        let screenNames = NSScreen.screens.reduce(into: [String: String]()) { names, screen in
            guard let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID else { return }
            names[displayUUID(id)] = screen.localizedName
        }
        for display in displays {
            if displays.count > 1 {
                let header = NSMenuItem(title: screenNames[display.displayID] ?? display.displayID, action: nil, keyEquivalent: "")
                header.isEnabled = false
                menu.addItem(header)
            }
            for desktop in display.desktops {
                var title = "Desktop \(desktop.number)"
                if let label = store.labels[desktop.key.raw] { title += ": \(label.name)" }
                if desktop.isCurrent { title += " (current)" }
                title += "…"
                let item = NSMenuItem(title: title, action: #selector(renameDesktop(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = desktop
                menu.addItem(item)
            }
        }
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit Desktop Names", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
    }

    @objc private func toggleEnabled() {
        store.enabled.toggle()
        transition(to: store.enabled ? .waiting : .off)
    }

    @objc private func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        guard !AXIsProcessTrustedWithOptions(options),
              let pane = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(pane)
    }

    @objc private func toggleRenameOnClick() {
        store.renameOnClick.toggle()
    }

    @objc private func renameDesktop(_ sender: NSMenuItem) {
        guard let desktop = sender.representedObject as? Desktop else { return }
        NSApp.activate()
        let details = DesktopDetails(number: desktop.number, name: store.labels[desktop.key.raw]?.name ?? "",
                                     color: store.color(for: desktop.key))
        if let result = details.run() {
            store.setLabel(name: result.name, color: result.color, for: desktop.key)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
