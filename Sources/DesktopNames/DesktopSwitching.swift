import AppKit
import ApplicationServices
import DesktopNamesCore

// Mission Control takes every click for itself, so a click on a name would land on whatever
// sits under the rail. With Accessibility access, this tap claims clicks on names before
// Mission Control sees them; without it, tapCreate fails and clicks behave as before.
final class ClickTap {
    private var port: CFMachPort?
    private var swallowingClick = false
    private var enabled = true
    private let shouldSwallow: (NSPoint) -> Bool

    init?(shouldSwallow: @escaping (NSPoint) -> Bool) {
        self.shouldSwallow = shouldSwallow
        let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue) | CGEventMask(1 << CGEventType.leftMouseUp.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, refcon in
                Unmanaged<ClickTap>.fromOpaque(refcon!).takeUnretainedValue().handle(type, event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()) else { return nil }
        self.port = port
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CGEvent.tapEnable(tap: port, enable: true)
    }

    func setEnabled(_ on: Bool) {
        guard on != enabled, let port else { return }
        enabled = on
        swallowingClick = false
        CGEvent.tapEnable(tap: port, enable: on)
    }

    private func handle(_ type: CGEventType, _ event: CGEvent) -> Unmanaged<CGEvent>? {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if enabled, let port { CGEvent.tapEnable(tap: port, enable: true) }
        case .leftMouseDown:
            let location = event.location
            let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
            swallowingClick = shouldSwallow(NSPoint(x: location.x, y: primaryHeight - location.y))
            if swallowingClick { return nil }
        case .leftMouseUp where swallowingClick:
            swallowingClick = false
            return nil
        default:
            break
        }
        return Unmanaged.passUnretained(event)
    }
}

// The Spaces bar's desktop buttons have no identifier on macOS 27.2.1 (measured), only a title
// such as "Desktop 4" whose number matches Mission Control's cross-display numbering.
func missionControlDesktopButtons() -> [Int: AXUIElement] {
    guard let pid = NSWorkspace.shared.runningApplications
        .first(where: { $0.bundleIdentifier == "com.apple.WindowManager" })?.processIdentifier else { return [:] }
    var buttons: [Int: AXUIElement] = [:]
    func walk(_ element: AXUIElement, depth: Int) {
        guard depth < 6 else { return }
        if attribute(element, kAXIdentifierAttribute) as? String == "mc.spaces.list" {
            for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
                if let title = attribute(child, kAXTitleAttribute) as? String, let number = desktopNumber(fromTitle: title) {
                    buttons[number] = child
                }
            }
            return
        }
        for child in attribute(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
            walk(child, depth: depth + 1)
        }
    }
    walk(AXUIElementCreateApplication(pid), depth: 0)
    return buttons
}

func pressDesktopButton(_ button: AXUIElement) {
    AXUIElementPerformAction(button, kAXPressAction as CFString)
}

private func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
    var value: CFTypeRef?
    return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
}
