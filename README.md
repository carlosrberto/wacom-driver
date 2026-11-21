# Wacom Driver

A small macOS driver that makes a Wacom Intuos BT S (CTL-4100WL) work as a mouse replacement, in place of Wacom's official driver.

It is one lightweight menu bar app. It starts instantly, picks the tablet up the moment it is plugged in, and follows display changes on its own.

This is a personal project, built for one tablet and one way of using it. It is published in case it is useful to someone else. It is not affiliated with or endorsed by Wacom.

![The settings window, on its Pen tab](docs/screenshots/settings-pen.png)

More in [Screenshots](docs/screenshots.md).

## What it does

| Input | Result |
|---|---|
| Pen hovering or moving | Moves the cursor. The full tablet maps onto the combined area of all connected displays. |
| Pen tip | Left click, double-click and drag |
| Upper pen button | Right click (configurable) |
| Lower pen button + tip on the surface | Scrolls in any direction; lift the tip to reposition (configurable) |
| The four buttons on the tablet | Whatever you assign: a keyboard shortcut, a held modifier key, a click, or switching display. Nothing by default. |

Connecting or disconnecting a display is picked up within half a second, with no restart.

## What it does not do

- **Drawing features:** no pressure, tilt or eraser. Apps see an ordinary mouse.
- **Bluetooth:** USB only. What is known about the tablet over Bluetooth is in [how it works](docs/how-it-works.md#bluetooth).
- **Other tablets:** only the Intuos BT S (USB ID `056a:0376`) is matched. See [Other tablets](#other-tablets).
- **Mouse mode:** positioning is absolute; there is no relative mode.
- **A chosen tablet area:** the whole tablet always maps onto the display, or displays, you pick.

## Requirements

- macOS 13.3 or later, on Apple Silicon or Intel
- A Wacom Intuos BT S connected over USB
- Wacom's official driver not running: the two would both move the cursor. See [Wacom's own driver](#wacoms-own-driver).

Building from source also needs Xcode and [xcodegen](https://github.com/yonaskolb/XcodeGen), which `make setup` installs with Homebrew.

## Getting started

### Download

1. Get the DMG or the zip from [Releases](https://github.com/carlosrberto/wacom-driver/releases). Both are signed and notarized.
2. Drag the app to Applications and open it. A tablet-and-pen icon appears in the menu bar, dimmed while the tablet is unplugged.
3. Allow it under System Settings → Privacy & Security → **Accessibility** when macOS asks (the icon's menu has a shortcut there), and under **Input Monitoring** if it asks for that too. Without Accessibility the pen does nothing.
4. Open **Settings…** from the menu bar icon and turn on **Start at login**.
5. Stop or remove [Wacom's own driver](#wacoms-own-driver).

### Build from source

```sh
git clone https://github.com/carlosrberto/wacom-driver.git
cd wacom-driver
make setup    # once: xcodegen, git hooks, Xcode project
make run      # stop Wacom's driver, build, and run
```

`make run` is for trying the driver. It runs from your terminal, so the Accessibility permission goes to the terminal app; approve it and run `make run` again. Ctrl-C quits.

To keep it:

```sh
make install
```

This builds a release, copies it to `/Applications/Wacom Driver.app`, sets it to start at login and to restart if it ever crashes, and switches Wacom's driver off so it stays off after a reboot. The installed app needs its own Accessibility permission. If the pen still does not respond after you allow it, run `make stop` and then `make start`.

`make uninstall` reverses all of it and switches Wacom's driver back on, if it is still installed.

With a code signing identity in `Makefile.local` (see `Makefile.local.example`), macOS remembers the permission across reinstalls. Without one the app still works, but you approve it again after each `make install`.

### Wacom's own driver

Wacom's driver and this one cannot run together. There are three ways to deal with it:

| | How | Lasts |
|---|---|---|
| Stop it | `make wacom-stop`, or `scripts/wacom-stop.sh` | Until the next login. `make wacom-start` brings it back sooner. |
| Disable it | `make install` does this | Across reboots, until `make uninstall`. Nothing of Wacom's is removed. |
| Uninstall it | Open **Wacom Tablet Utility** (in Applications → Wacom Tablet) and click **Uninstall** | For good, until you install it again |

Wacom Center is the only way to update the tablet's firmware, so uninstalling means reinstalling Wacom's driver if you ever need a firmware update.

While Wacom's driver is stopped or disabled, **Wacom Center stops responding** when opened: it waits for services that are not running. Wacom Tablet Utility still works.

## Settings

Choose **Settings…** from the menu bar item. Changes apply immediately. The window has three tabs, shown in [Screenshots](docs/screenshots.md), and a **Start at login** switch that works in an installed copy.

**Pen**

| Setting | What it controls |
|---|---|
| Upper button, Lower button | Right click, middle click, scroll or nothing |
| Drag threshold | How far the pen must move during a press before a drag starts. Raise it if clicks turn into drags. |
| Quick-tap time | For this long after the tip touches, the quick-tap tolerance applies instead. Lower it if drags start late. |
| Quick-tap tolerance | How far the pen may slide during a quick tap and still count as a click |
| Double-click distance | How close two quick taps must be to count as a double-click. Lower it if quick clicks on nearby items stick. |
| Double-tap time | How soon the second tap must follow the first to use that distance. Later than this, it has to land back on the same spot. |

**Scrolling**

| Setting | What it controls |
|---|---|
| Vertical, Horizontal speed | How far the content moves per millimetre of pen travel, in each direction |
| Reverse direction | Off: the content follows the pen. On: it moves the other way, like a scroll bar. |
| Lock to one direction | Each scroll goes only up and down or only sideways, whichever way the pen starts moving. Lift the tip to change direction. On by default. |
| Lock after | How far the pen travels before that direction is picked |

**Tablet**

| Setting | What it controls |
|---|---|
| Display | All displays, or a single one |
| Left-handed | For the tablet turned half a turn, with its buttons on the other side |
| Smoothing | Steadies the cursor against a shaky hand; higher values make it trail the pen. Off by default. |
| Button 1 to 4 | What each button on the tablet does: nothing, a keyboard shortcut you record, Shift, Command, Option or Control held while the button is down, a middle, right or double click, opening the settings, or switching the display the tablet maps onto |

To record a shortcut, choose *Keyboard shortcut*, click the button beside it and press the keys. Escape cancels; Delete clears. A modifier held with a tablet button also applies to the pen, so Shift-click and Command-click work.

Holding the two outer tablet buttons together for a few seconds switches the tablet to Android mode (see Troubleshooting). That is built into the tablet.

Settings are stored in `~/Library/Application Support/WacomDriver/settings.json`.

## Troubleshooting

**The pen covers only one screen, or only part of the tablet responds.** The tablet has probably switched to Android mode, where it shows up with USB vendor ID `2d1f` instead of `056a` and no driver recognises it. Hold the two outer buttons on the tablet for 3–4 seconds to switch back. This is easy to trigger by accident.

**The cursor does not move.** Check that the app has Accessibility permission under System Settings → Privacy & Security (the terminal app, if you started it with `make run`), and that Wacom's driver is not running.

**Every click happens twice, or the cursor fights you.** Wacom's driver is running alongside this one; see [Wacom's own driver](#wacoms-own-driver). After a Wacom update, `make install` again switches it back off. Two copies of this driver cannot run together: a second one exits at once.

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

More detail: [Screenshots](docs/screenshots.md), [How it works](docs/how-it-works.md) for the design, [decision records](docs/decisions/README.md) for the reasons behind it, and [plans](docs/plans/README.md) for work that is designed but not finished.

## License

[MIT](LICENSE). Wacom and Intuos are trademarks of Wacom Co., Ltd.; this project is not affiliated with or endorsed by Wacom.
