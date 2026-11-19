# Wacom Driver

A small macOS driver that makes a Wacom Intuos BT S (CTL-4100WL) work as a mouse replacement, in place of Wacom's official driver.

It is one lightweight menu bar app. It starts instantly, picks the tablet up the moment it is plugged in, and follows display changes on its own.

This is a personal project, built for one tablet and one way of using it. It is published in case it is useful to someone else. It is not affiliated with or endorsed by Wacom.

## What it does

| Input | Result |
|---|---|
| Pen hovering or moving | Moves the cursor. The full tablet maps onto the combined area of all connected displays. |
| Pen tip | Left click, double-click and drag |
| Upper pen button | Right click (configurable) |
| Lower pen button + tip on the surface | Scrolls in any direction; lift the tip to reposition (configurable) |

Connecting or disconnecting a display is picked up within half a second, with no restart.

## What it does not do

- **Drawing features:** no pressure, tilt or eraser. Apps see an ordinary mouse.
- **Tablet buttons:** the four buttons on the tablet itself are ignored.
- **Bluetooth:** USB only.
- **Other tablets:** only the Intuos BT S (USB ID `056a:0376`) is matched. See [Other tablets](#other-tablets).
- **Mouse mode:** positioning is absolute; there is no relative mode.
- **Start at login:** not yet. For now you start it by hand.

## Requirements

- macOS 13.3 or later
- Xcode, and [xcodegen](https://github.com/yonaskolb/XcodeGen) (`make setup` installs it with Homebrew)
- Wacom's official driver stopped. The two cannot run at the same time; `make run` stops it for you.

## Getting started

The dependable way is to build it from source:

```sh
git clone https://github.com/carlosrberto/wacom-driver.git
cd wacom-driver
make setup    # once: xcodegen, git hooks, Xcode project
make run      # stop Wacom's driver, build, and run
```

On the first run macOS asks for **Accessibility** permission, and possibly **Input Monitoring**. Because `make run` starts the driver from your terminal, the permission goes to the terminal app. Approve it and run `make run` again.

A tablet-and-pen icon appears in the menu bar, dimmed while the tablet is unplugged. Its menu has **Settings…**, **About** and **Quit**; Ctrl-C in the terminal also quits.

### Prebuilt downloads

[Releases](https://github.com/carlosrberto/wacom-driver/releases) carry a zip and a DMG of the app. They are not notarized by Apple yet, so macOS blocks the first launch: open the app once, then allow it under System Settings → Privacy & Security → **Open Anyway**. The app then needs Accessibility permission of its own, and you still have to stop Wacom's driver yourself (`scripts/wacom-stop.sh` from this repository).

### Going back

To go back to Wacom's driver, run `make wacom-start`. Nothing of Wacom's is uninstalled or changed; its driver also returns by itself at the next login.

## Settings

Choose **Settings…** from the menu bar item. Changes apply immediately.

| Setting | What it controls |
|---|---|
| Upper button, Lower button | Right click, middle click, scroll or nothing |
| Double-click distance | How close two taps must be to count as a double-click |
| Vertical speed, Horizontal speed | How far the content moves per millimetre of pen travel, in each direction |
| Lock to one direction | Each scroll goes only up and down or only sideways, whichever way the pen starts moving. Lift the tip to change direction. On by default. |
| Drag threshold | How far the pen must move during a press before a drag starts. Raise it if clicks turn into drags. |
| Quick-tap time | For this long after the tip touches, the quick-tap tolerance applies instead. Lower it if drags start late. |
| Quick-tap tolerance | How far the pen may slide during a quick tap and still count as a click |

Settings are stored in `~/Library/Application Support/WacomDriver/settings.json`.

## Troubleshooting

**The pen covers only one screen, or only part of the tablet responds.** The tablet has probably switched to Android mode, where it shows up with USB vendor ID `2d1f` instead of `056a` and no driver recognises it. Hold the two outer buttons on the tablet for 3–4 seconds to switch back. This is easy to trigger by accident.

**The cursor does not move.** Check that the terminal has Accessibility permission (System Settings → Privacy & Security), and that Wacom's driver is not running (`make wacom-stop`).

**Every click happens twice.** Two copies of the driver are running. Quit one from its menu bar icon.

**Is the tablet sending anything?** `make probe` prints the raw reports and the parsed pen state for 10 seconds without posting any events. It works even while Wacom's driver is running.

## Other tablets

The tablet-specific parts are small and live in `WacomDriver/Tablet.swift`: the USB IDs, the coordinate range, and the layout of the pen report. Other recent Wacom tablets use a similar report, so adapting it may only take new values there.

`make probe` shows what your tablet sends. [How it works](docs/how-it-works.md) explains the report format and how it was worked out.

## Development

```sh
make help     # every command
make build    # build without running
make test     # unit tests
make open     # open in Xcode
make icon     # regenerate the app icon after editing TabletIcon.swift
make dist     # build a release zip; make dmg for a disk image
```

The pen logic (clicks, drags, scrolling, screen mapping, report parsing) is covered by unit tests that need no tablet. After adding or removing a Swift file, or editing `project.yml`, run `make generate`.

Commits follow [Conventional Commits](https://www.conventionalcommits.org); `make hooks` installs a hook that checks the message, and one that runs the tests before a push.

More detail: [How it works](docs/how-it-works.md) for the design, [decision records](docs/decisions/README.md) for the reasons behind it, and [plans](docs/plans/README.md) for work that is designed but not built, such as Bluetooth support.

## License

[MIT](LICENSE). Wacom and Intuos are trademarks of Wacom Co., Ltd.; this project is not affiliated with or endorsed by Wacom.
