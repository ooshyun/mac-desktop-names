import AppKit
import DesktopNamesCore
import os

private let log = Logger(subsystem: "local.desktopnames", category: "overlay")

final class AppController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    enum Phase: Equatable { case off, waiting, showing, dismissed(at: Date) }

    // A click in Mission Control usually closes it, but the Spaces bar window outlives the
    // click by 0.5-1 s (measured). Clicks that keep it open (drag, "+") restore the rail.
    private static let dismissRecovery: TimeInterval = 0.8

    private let store = LabelStore(defaults: .standard)
    private var statusItem: NSStatusItem?
    private var timer: Timer?
    private var clickMonitor: Any?
    private var panels: [String: RailPanel] = [:]
    private(set) var phase: Phase = .off

    func applicationDidFinishLaunching(_ notification: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(systemSymbolName: "rectangle.3.group", accessibilityDescription: "Desktop Names")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "Desktop Names"
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
        clickMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] _ in
            guard let self, self.phase == .showing else { return }
            self.transition(to: .dismissed(at: Date()))
        }
        transition(to: store.enabled ? .waiting : .off)
    }

    func applicationWillTerminate(_ notification: Notification) {
        transition(to: .off)
    }

    private func transition(to next: Phase) {
        timer?.invalidate()
        timer = nil
        log.info("phase \(String(describing: self.phase), privacy: .public) -> \(String(describing: next), privacy: .public)")
        phase = next
        if next != .showing {
            panels.values.forEach { $0.orderOut(nil) }
        }
        guard next != .off else { return }
        let timer = Timer(timeInterval: next == .waiting ? 0.12 : 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    private func tick() {
        guard phase != .off else { return }
        let bars = currentSpacesBars()
        switch (phase, bars.isEmpty) {
        case (.off, _), (.waiting, true):
            return
        case (.showing, true), (.dismissed, true):
            transition(to: .waiting)
            return
        case (.dismissed(let at), false) where Date().timeIntervalSince(at) < Self.dismissRecovery:
            return
        case (.waiting, false), (.dismissed, false):
            transition(to: .showing)
        case (.showing, false):
            break
        }
        let spaces = readDisplaySpaces()
        let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
        var visibleDisplays = Set<String>()
        for bar in bars {
            guard let display = spaces.first(where: { $0.displayID == bar.displayID }),
                  !display.desktops.isEmpty else { continue }
            visibleDisplays.insert(bar.displayID)
            let panel = panels[bar.displayID] ?? RailPanel()
            panels[bar.displayID] = panel
            panel.render(railModel(desktops: display.desktops, labels: store.labels))
            panel.setFrame(railFrame(display: bar.displayBounds, bandBottom: bar.bandBottom,
                                     size: panel.frame.size, primaryHeight: primaryHeight), display: true)
            panel.show()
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

    @objc private func renameDesktop(_ sender: NSMenuItem) {
        guard let desktop = sender.representedObject as? Desktop else { return }
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.messageText = "Rename Desktop \(desktop.number)"
        alert.informativeText = "Leave empty to use the default name."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = store.labels[desktop.key.raw]?.name ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        alert.window.initialFirstResponder = field
        if alert.runModal() == .alertFirstButtonReturn {
            store.setName(field.stringValue, for: desktop.key)
        }
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
