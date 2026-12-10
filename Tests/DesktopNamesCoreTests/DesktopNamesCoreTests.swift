import XCTest
import CoreGraphics
@testable import DesktopNamesCore

final class DesktopNamesCoreTests: XCTestCase {
    private let displays: [(id: String, bounds: CGRect)] = [
        ("main", CGRect(x: 0, y: 0, width: 1800, height: 1169)),
        ("external", CGRect(x: 1800, y: 0, width: 1920, height: 1080))
    ]

    func testParsingNumbersDesktopsAcrossDisplaysAndUsesIDForEmptyUUID() {
        let raw: [[String: Any]] = [
            ["Display Identifier": "main", "Current Space": ["ManagedSpaceID": 3], "Spaces": [
                ["ManagedSpaceID": 1, "uuid": "", "type": 0],
                ["ManagedSpaceID": 2, "uuid": "fullscreen", "type": 4],
                ["ManagedSpaceID": 3, "uuid": "work", "type": 0]
            ]],
            ["Display Identifier": "external", "Current Space": ["ManagedSpaceID": 4], "Spaces": [
                ["ManagedSpaceID": 4, "uuid": "mail", "type": 0]
            ]]
        ]
        XCTAssertEqual(parseDisplaySpaces(raw), [
            DisplaySpaces(displayID: "main", desktops: [
                Desktop(key: SpaceKey(raw: "id:1"), number: 1, isCurrent: false),
                Desktop(key: SpaceKey(raw: "work"), number: 2, isCurrent: true)
            ], spaceIDs: [1, 2, 3]),
            DisplaySpaces(displayID: "external", desktops: [
                Desktop(key: SpaceKey(raw: "mail"), number: 3, isCurrent: true)
            ], spaceIDs: [4])
        ])
    }

    func testMalformedSpacesAreSkippedAndFullscreenCurrentDoesNotSelectDesktop() {
        XCTAssertEqual(parseDisplaySpaces([
            [:],
            ["Display Identifier": "main", "Current Space": ["ManagedSpaceID": 2], "Spaces": [
                ["ManagedSpaceID": 1, "uuid": "work", "type": 0],
                ["ManagedSpaceID": 2, "uuid": "full", "type": 4],
                ["uuid": "bad", "type": 0]
            ]]
        ]), [DisplaySpaces(displayID: "main", desktops: [
            Desktop(key: SpaceKey(raw: "work"), number: 1, isCurrent: false)
        ], spaceIDs: [1, 2])])
    }

    func testMeasuredClosedCollapsedAndHoveringBars() {
        XCTAssertEqual(spacesBars(windows: [], displays: displays), [])
        let collapsed = [
            window("Dock", 20, 0, 0, 1800, 1169),
            window("WindowManager", 19, 1800, 0, 1920, 1080),
            window("WindowManager", 19, 0, 0, 1800, 1169),
            window("WindowManager", 14, 0, 0, 1800, 134),
            window("WindowManager", 14, 1800, 0, 1920, 96),
            window("WindowManager", 2, 1172, 670, 110, 90),
            window("WindowManager", 0, 607, 372, 1182, 748),
            window("WindowManager", 0, 2673, 555, 173, 30)
        ]
        XCTAssertEqual(spacesBars(windows: collapsed, displays: displays), [
            SpacesBar(displayID: "main", displayBounds: CGRect(x: 0, y: 0, width: 1800, height: 1169), bandBottom: 78),
            SpacesBar(displayID: "external", displayBounds: CGRect(x: 1800, y: 0, width: 1920, height: 1080), bandBottom: 40)
        ])
        let hovering = [
            window("Dock", 20, 0, 0, 1800, 1169),
            window("WindowManager", 19, 1800, 0, 1920, 1080),
            window("WindowManager", 19, 0, 0, 1800, 1169),
            window("WindowManager", 15, 473, 37, 170, 129),
            window("WindowManager", 15, 643, 37, 170, 129),
            window("WindowManager", 15, 983, 37, 170, 129),
            window("WindowManager", 15, 2665, 13, 190, 129),
            window("WindowManager", 15, 1153, 37, 170, 129),
            window("WindowManager", 15, 813, 37, 170, 129),
            window("WindowManager", 14, 0, 0, 1800, 226),
            window("WindowManager", 14, 1800, 0, 1920, 202),
            window("WindowManager", 0, 2673, 608, 173, 30)
        ]
        XCTAssertEqual(spacesBars(windows: hovering, displays: displays), [
            SpacesBar(displayID: "main", displayBounds: CGRect(x: 0, y: 0, width: 1800, height: 1169), bandBottom: 170),
            SpacesBar(displayID: "external", displayBounds: CGRect(x: 1800, y: 0, width: 1920, height: 1080), bandBottom: 146)
        ])
    }

    func testMeasuredClosingStateHidesBarsOnceShieldsAreGone() {
        let closing = [
            window("Dock", 20, 0, 0, 1800, 1169),
            window("WindowManager", 14, 0, 0, 1800, 134),
            window("WindowManager", 14, 1800, 0, 1920, 96)
        ]
        XCTAssertEqual(spacesBars(windows: closing, displays: displays), [])
        let mainShieldGoneFirst = closing + [window("WindowManager", 19, 1800, 0, 1920, 1080)]
        XCTAssertEqual(spacesBars(windows: mainShieldGoneFirst, displays: displays), [
            SpacesBar(displayID: "external", displayBounds: CGRect(x: 1800, y: 0, width: 1920, height: 1080), bandBottom: 40)
        ])
    }

    func testBarMatchingRejectsWrongOwnerLayerOriginAndWidth() {
        let windows = [
            window("WindowManager", 19, 0, 0, 1800, 1169),
            window("Dock", 14, 0, 0, 1800, 134),
            window("WindowManager", 15, 0, 0, 1800, 134),
            window("WindowManager", 14, 2, 0, 1800, 134),
            window("WindowManager", 14, 0, 2, 1800, 134),
            window("WindowManager", 14, 0, 0, 1798, 134),
            window("WindowManager", 14, 0.5, 0.5, 1799.5, 134)
        ]
        XCTAssertEqual(spacesBars(windows: windows, displays: displays), [
            SpacesBar(displayID: "main", displayBounds: CGRect(x: 0, y: 0, width: 1800, height: 1169), bandBottom: 78.5)
        ])
    }

    func testRailModelPreservesOrderAndUnnamedDefaults() {
        XCTAssertEqual(railModel(desktops: [
            Desktop(key: SpaceKey(raw: "work"), number: 1, isCurrent: true),
            Desktop(key: SpaceKey(raw: "id:2"), number: 2, isCurrent: false)
        ], labels: ["work": Label(name: "Research", color: labelPalette[3])]), RailModel(chips: [
            Chip(key: SpaceKey(raw: "work"), number: 1, name: "Research", color: labelPalette[3], isCurrent: true),
            Chip(key: SpaceKey(raw: "id:2"), number: 2, name: nil, color: nil, isCurrent: false)
        ]))
    }

    func testEditorOriginCoversChipAndStaysOnScreen() {
        let main = CGRect(x: 0, y: 0, width: 1800, height: 1131)
        let external = CGRect(x: 1800, y: 89, width: 1920, height: 1056)
        let size = CGSize(width: 260, height: 36)
        XCTAssertEqual(editorOrigin(chipFrame: CGRect(x: 1000, y: 1043, width: 120, height: 26), inset: 5, size: size, visible: main),
                       CGPoint(x: 995, y: 1038))
        XCTAssertEqual(editorOrigin(chipFrame: CGRect(x: 1700, y: 1043, width: 90, height: 26), inset: 5, size: size, visible: main),
                       CGPoint(x: 1540, y: 1038))
        XCTAssertEqual(editorOrigin(chipFrame: CGRect(x: 1802, y: 1120, width: 120, height: 26), inset: 5, size: size, visible: external),
                       CGPoint(x: 1800, y: 1109))
    }

    func testNextColorUsesFirstUnusedPaletteColorThenCycles() {
        let p = labelPalette
        XCTAssertEqual(nextColor(used: []), RGB(hex: 0x4C9BFF))
        XCTAssertEqual(nextColor(used: [p[0], p[2], p[3]]), RGB(hex: 0xFF9F43))
        XCTAssertEqual(nextColor(used: [p[0], RGB(hex: 0x123456)]), RGB(hex: 0xFF9F43))
        XCTAssertEqual(nextColor(used: p), RGB(hex: 0x4C9BFF))
        XCTAssertEqual(nextColor(used: p + [p[0]]), RGB(hex: 0xFF9F43))
    }

    func testRGBParsesHexAndComponentsAndFormatsHex() {
        XCTAssertEqual(RGB(parsing: "#4C9BFF"), RGB(red: 76, green: 155, blue: 255))
        XCTAssertEqual(RGB(parsing: " 4c9bff "), RGB(red: 76, green: 155, blue: 255))
        XCTAssertEqual(RGB(parsing: "76, 155, 255"), RGB(red: 76, green: 155, blue: 255))
        XCTAssertEqual(RGB(parsing: "255 0 10"), RGB(red: 255, green: 0, blue: 10))
        XCTAssertNil(RGB(parsing: "256, 0, 0"))
        XCTAssertNil(RGB(parsing: "#4C9BF"))
        XCTAssertNil(RGB(parsing: "blue"))
        XCTAssertEqual(RGB(red: 255, green: 0, blue: 10).hexString, "#FF000A")
    }

    func testLabelsSavedWithPaletteIndexLoadAsThatColorAndSaveAsRGB() throws {
        let legacy = Data(#"{"a":{"name":"Mail","color":2},"b":{"name":"Docs","color":8}}"#.utf8)
        let labels = try JSONDecoder().decode([String: Label].self, from: legacy)
        XCTAssertEqual(labels, ["a": Label(name: "Mail", color: RGB(hex: 0x2EC4B6)), "b": Label(name: "Docs", color: RGB(hex: 0x2EC4B6))])
        let saved = try JSONSerialization.jsonObject(with: JSONEncoder().encode(["a": Label(name: "Mail", color: RGB(hex: 0xFF0000))])) as? [String: [String: Any]]
        XCTAssertEqual(saved?["a"]?["rgb"] as? Int, 0xFF0000)
        XCTAssertNil(saved?["a"]?["color"])
    }

    func testRailFramesUsePrimaryHeightForBothDisplays() {
        let size = CGSize(width: 600, height: 40)
        XCTAssertEqual(railFrame(display: displays[0].bounds, bandBottom: 78, size: size, primaryHeight: 1169),
                       CGRect(x: 600, y: 1041, width: 600, height: 40))
        XCTAssertEqual(railFrame(display: displays[1].bounds, bandBottom: 40, size: size, primaryHeight: 1169),
                       CGRect(x: 2460, y: 1079, width: 600, height: 40))
        XCTAssertEqual(railFrame(display: displays[0].bounds, bandBottom: 170, size: size, primaryHeight: 1169),
                       CGRect(x: 600, y: 949, width: 600, height: 40))
        XCTAssertEqual(railFrame(display: displays[1].bounds, bandBottom: 146, size: size, primaryHeight: 1169),
                       CGRect(x: 2460, y: 973, width: 600, height: 40))
        XCTAssertEqual(railFrame(display: CGRect(x: 0, y: -1080, width: 1920, height: 1080), bandBottom: -1040, size: size, primaryHeight: 1169),
                       CGRect(x: 660, y: 2159, width: 600, height: 40))
    }

    func testLabelStoreRoundTripTrimsRenamesAndClears() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "local.desktopnames.tests"))
        defaults.set(true, forKey: "enabled")
        defaults.set(Data("{}".utf8), forKey: "labels")
        defer {
            defaults.set(true, forKey: "enabled")
            defaults.set(Data("{}".utf8), forKey: "labels")
        }
        let store = LabelStore(defaults: defaults)
        XCTAssertTrue(store.enabled)
        store.setName("  Research\n", for: SpaceKey(raw: "work"))
        store.setName("Mail", for: SpaceKey(raw: "mail"))
        store.setName("Papers", for: SpaceKey(raw: "work"))
        store.enabled = false
        let restored = LabelStore(defaults: defaults)
        XCTAssertFalse(restored.enabled)
        XCTAssertEqual(restored.labels, ["work": Label(name: "Papers", color: labelPalette[0]), "mail": Label(name: "Mail", color: labelPalette[1])])
        restored.setLabel(name: "Mail", color: RGB(hex: 0xFF0000), for: SpaceKey(raw: "mail"))
        XCTAssertEqual(LabelStore(defaults: defaults).labels["mail"], Label(name: "Mail", color: RGB(hex: 0xFF0000)))
        restored.setLabel(name: "Mail", color: labelPalette[1], for: SpaceKey(raw: "mail"))
        restored.setName(" \n ", for: SpaceKey(raw: "work"))
        restored.setName("Scratch", for: SpaceKey(raw: "scratch"))
        XCTAssertEqual(LabelStore(defaults: defaults).labels, [
            "mail": Label(name: "Mail", color: labelPalette[1]), "scratch": Label(name: "Scratch", color: labelPalette[0])
        ])
    }

    func testDesktopNumberComesFromTheTitlesTrailingNumber() {
        XCTAssertEqual(desktopNumber(fromTitle: "Desktop 6"), 6)
        XCTAssertEqual(desktopNumber(fromTitle: "데스크탑 12"), 12)
        XCTAssertNil(desktopNumber(fromTitle: "Safari"))
    }

    func testRenameOnClickDefaultsOffAndPersists() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "local.desktopnames.tests"))
        defaults.removeObject(forKey: "renameOnClick")
        XCTAssertFalse(LabelStore(defaults: defaults).renameOnClick)
        LabelStore(defaults: defaults).renameOnClick = true
        XCTAssertTrue(LabelStore(defaults: defaults).renameOnClick)
    }

    func testInvalidStoredJSONFallsBackToEmptyLabels() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "local.desktopnames.tests"))
        defaults.set(Data("invalid".utf8), forKey: "labels")
        defer { defaults.set(Data("{}".utf8), forKey: "labels") }
        let store = LabelStore(defaults: defaults)
        XCTAssertEqual(store.labels, [:])
        store.setName("Work", for: SpaceKey(raw: "work"))
        XCTAssertEqual(store.labels, ["work": Label(name: "Work", color: labelPalette[0])])
    }

    private func window(_ owner: String, _ layer: Int, _ x: Double, _ y: Double, _ width: Double, _ height: Double) -> [String: Any] {
        [kCGWindowOwnerName as String: owner, kCGWindowLayer as String: layer,
         kCGWindowBounds as String: ["X": x, "Y": y, "Width": width, "Height": height]]
    }
}
