# Desktop Names

Desktop Names adds a separate rail of custom desktop names below Apple's Spaces bar while Mission Control is open. It runs in the menu bar and does not rename Apple's desktops. The rail ignores mouse input and follows the Spaces bar when it expands. It hides on the first click inside Mission Control and comes back if Mission Control stays open, for example after dragging a window.

## Build and run

Requires macOS 14 or later and Xcode's Swift toolchain.

```sh
swift build
swift test
scripts/build-app.sh
open build/DesktopNames.app
```

The build script creates an ad-hoc-signed app at `build/DesktopNames.app`. Repeated builds overwrite the same paths without deleting files.

## Toggle and rename

Click the menu bar icon and select **Show Names in Mission Control** to enable or disable the rail. Disabling it stops polling and hides all panels.

Select **Rename by Clicking Names** in the menu to turn on rename mode. It is off by default, so clicks in Mission Control behave as usual. With it on, point at a name in the rail in Mission Control and click it. The name under the pointer gets an outline, and the rail holds still while the pointer is on it. Mission Control closes and an editor opens where the name was. Press Return to save, press Escape to cancel, or click elsewhere to save. Typing in an input method such as Korean keeps the syllable that is still being composed.

You can also select a desktop in the menu to open its details. Set the name, and pick the dot color with the color well or type it as `#4C9BFF` or `76, 155, 255`. New names get the first unused color from a six-color palette. Labels saved by earlier versions, which stored a palette index, load as that palette color and are saved as RGB from then on. Choose **Save** to store the trimmed name, or leave the field empty to restore **Desktop N**. Each display has its own desktop list and its own rail. Desktops are numbered across displays the way Mission Control numbers them, so a second display's first desktop can be **Desktop 6**. The current desktop is marked in the menu and highlighted in the rail. Fullscreen apps are excluded.

Names, colors, and the enabled setting persist in the `local.desktopnames` preferences domain. Names follow Space UUIDs. A space with an empty UUID uses its managed numeric ID instead.

Choose **Quit Desktop Names** to exit.

## Limits

- The app uses private CGS APIs and WindowManager window geometry. macOS updates may break it.
- It cannot be sandboxed or shipped on the App Store.
- The 56pt inset from the Spaces bar window's bottom edge was measured on macOS 27.2.1.
- Showing names needs no permissions. Clicking a name to switch to its desktop needs Accessibility access: choose **Allow Switching Desktops by Clicking Names…** in the menu and turn on Desktop Names in System Settings. The app then claims clicks on names before Mission Control sees them and presses Mission Control's own button for that desktop. With rename mode on, the editor opens after the switch. Without access, a click on a name behaves like any Mission Control click.
- The build script signs with the first Apple Development identity it finds, or with `SIGN_IDENTITY`, so the Accessibility grant survives rebuilds. Without an identity it signs ad hoc and the grant must be renewed after each build.
- Detection of Mission Control needs no Screen Recording permission. Detection reads window owner, layer, and bounds, never window titles or captured pixels.
- With separate Spaces disabled, CGS's `Main` display maps to the primary display. The rail appears there.
- A menu bar manager or the camera notch can hide the menu bar icon. Move it to the visible section to reach the toggle.
- Without a click, for example when leaving with Escape or a swipe, the rail hides when Mission Control removes its full-screen shield, about 0.4 s after the exit starts (measured).
- Mission Control receives every click itself, at any window level, so a name cannot be edited while Mission Control stays open. The click also reaches whatever Mission Control shows under the rail, so a window thumbnail under the name can come forward as Mission Control closes.
- Names truncate at 190pt. A sufficiently large desktop list can make the rail wider than its display.
- Names for deleted Spaces remain saved. An empty-UUID space's numeric fallback may change after the space is recreated.

The core XCTest suite checks parsing, measured Mission Control fixtures, labels, colors, rail models, and coordinate conversion. Overlay phase transitions are logged. Read them with `log show --last 5m --info --predicate 'subsystem == "local.desktopnames"'`.
