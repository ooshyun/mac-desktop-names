<div align="center">
  <img src="docs/icon.png" width="128" height="128" alt="Desktop Names app icon">
  <h1>Desktop Names</h1>
  <p>Name your Mission Control desktops, and see those names every time you open Mission Control.</p>

  <a href="#install"><img src="https://img.shields.io/badge/platform-macOS-blue?style=flat-square" alt="Platform: macOS"></a>
  <a href="#known-limits"><img src="https://img.shields.io/badge/tested%20on-macOS%2027.2.1-fa4e49?style=flat-square" alt="Tested on macOS 27.2.1"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green?style=flat-square" alt="License: MIT"></a>
</div>

<p align="center">
  <img src="docs/banner.svg" width="760" alt="Mission Control with five desktops in the Spaces bar and a row of names under it: Inbox, Code, Research, Design and Music.">
</p>

Desktop Names is a menu bar app. While Mission Control is open, it shows a rail of your own desktop names under Apple's Spaces bar. It does not rename Apple's desktops, and it never touches the network.

## Install

There is no packaged release yet. Build it from source with Xcode's Swift toolchain:

```sh
git clone https://github.com/ooshyun/desktop-names.git
cd desktop-names
scripts/build-app.sh
open build/DesktopNames.app
```

The build script creates `build/DesktopNames.app`. Repeated builds overwrite the same paths without deleting files.

## Features

- Names appear under the Spaces bar whenever Mission Control is open, on every desktop.
- Each display keeps its own desktop list and its own names.
- Each desktop gets a colored dot. Pick the color with a color well or type it as RGB.
- Rename mode: click a name in Mission Control to rename it in place.
- Click a name to switch to that desktop (needs Accessibility).
- No Screen Recording permission. It reads window owner, layer, and bounds, never window titles or pixels.

## Usage

Click the menu bar icon to open the menu.

- **Show Names in Mission Control** turns the rail on or off. Turning it off stops polling and hides all panels.
- Select a desktop to open its details. Set the name, and pick the dot color with the color well or type it as `#4C9BFF` or `76, 155, 255`. Choose **Save** to store the trimmed name, or leave the field empty to restore **Desktop N**. New names get the first unused color from a six-color palette.
- **Rename by Clicking Names** turns on rename mode. It is off by default, so clicks in Mission Control behave as usual. With it on, point at a name in Mission Control and click it. The name under the pointer gets an outline, and the rail holds still while the pointer is on it. Mission Control closes and an editor opens where the name was. Press Return to save, press Escape to cancel, or click elsewhere to save. Input methods such as Korean keep the syllable that is still being composed.
- **Allow Switching Desktops by Clicking Names…** appears until Accessibility access is granted. Turn on Desktop Names in System Settings, and a click on a name switches to that desktop. With rename mode on, the editor opens after the switch.
- **Quit Desktop Names** exits.

Desktops are numbered across displays the way Mission Control numbers them, so a second display's first desktop can be **Desktop 6**. The current desktop is marked in the menu and highlighted in the rail. Fullscreen apps are excluded.

## FAQ

**Why does it ask for Accessibility?**
Only to switch desktops when you click a name. Mission Control receives every click itself, so the app claims clicks on names before Mission Control sees them and presses Mission Control's own button for that desktop. Names show without any permission. Without access, a click on a name behaves like any Mission Control click.

**Why isn't it on the Mac App Store?**
It uses private macOS APIs to read the desktop list and to keep the rail on every desktop. App Store apps may use public APIs only, and must be sandboxed.

**Does it work on older macOS?**
The package targets macOS 14, but the app has only been tested on macOS 27.2.1.

**Where are my names stored?**
Names, colors, and settings are stored in the `local.desktopnames` preferences domain on your Mac. Names follow Space UUIDs. A space with an empty UUID uses its managed numeric ID instead. Labels saved by earlier versions, which stored a palette index, load as that palette color and are saved as RGB from then on.

## Known limits

- The app uses private CGS APIs and WindowManager window geometry. macOS updates may break it.
- The rail sits 56pt above the Spaces bar window's bottom edge. That inset was measured on macOS 27.2.1.
- Without a click, for example when leaving with Escape or a swipe, the rail hides when Mission Control removes its full-screen shield, about 0.4 s after the exit starts (measured).
- A name cannot be edited while Mission Control stays open, because Mission Control receives every click. The click also reaches whatever Mission Control shows under the rail, so a window thumbnail under the name can come forward as Mission Control closes.
- Names truncate at 190pt. A large desktop list can make the rail wider than its display.
- Names for deleted desktops remain saved. An empty-UUID space's numeric fallback may change after the space is recreated.
- With separate Spaces disabled, CGS's `Main` display maps to the primary display, and the rail appears there.
- A menu bar manager or the camera notch can hide the menu bar icon. Move it to the visible section to reach the menu.

## Development

```sh
swift build
swift test
```

The core XCTest suite checks parsing, measured Mission Control fixtures, labels, colors, rail models, and coordinate conversion.

The app icon is drawn in code. After changing it, run `swift scripts/make-icon.swift` to regenerate `Resources/AppIcon.icns` and `docs/icon.png`. The menu bar icon is a template image drawn in `AppController`.

The build script signs with the first Apple Development identity it finds, or with `SIGN_IDENTITY`, so the Accessibility grant survives rebuilds. Without an identity it signs ad hoc, and the grant must be renewed after each build.

Overlay phase transitions are logged:

```sh
log show --last 5m --info --predicate 'subsystem == "local.desktopnames"'
```

## License

[MIT](LICENSE)
