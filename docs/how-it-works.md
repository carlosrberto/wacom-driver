# How it works

The driver is an ordinary app, not a kernel extension or a system extension. It does three things:

1. reads the tablet's reports over USB HID;
2. works out what the pen is doing (moving, clicking, dragging, scrolling);
3. posts the matching mouse and scroll events to macOS.

```
tablet ──HID reports──▶ PenReport ──▶ Pointer ──mouse / scroll events──▶ macOS
                                        ▲
                             Settings, Screens (display layout)
```

## Source layout

| File | Role |
|---|---|
| `main.swift` | Entry point. Finds the tablet through IOKit's HID manager and feeds each report to the pointer. |
| `Tablet.swift` | Everything specific to this tablet: USB IDs, coordinate range, and `PenReport`, which decodes one report. |
| `Screens.swift` | Maps a tablet position onto the connected displays. |
| `Pointer.swift` | The pen logic: turns a stream of pen reports into clicks, drags and scrolling. |
| `TabletButtons.swift` | Turns presses of the tablet's four buttons into the actions assigned in the settings. |
| `LoginItem.swift` | Writes and removes the launch agent that starts the driver at login. |
| `Settings.swift` | The settings and the store that saves them. |
| `AppDelegate.swift`, `SettingsView.swift` | The menu bar item, the settings window and the About window (`AboutView.swift`). |
| `TabletIcon.swift` | The artwork, drawn in code: the menu bar glyph, and the app icon that `make icon` renders into the asset catalog. |

`Pointer` does not post events itself. It calls a `PointerOutput`, which is the system in the app and a recorder in the tests, and it takes its clock, settings and screen mapping as parameters. That is what lets the unit tests replay pen movements and assert on the exact events that come out.

## Talking to the tablet

The tablet is a USB HID device, matched by vendor ID `0x056a` and product ID `0x0376`. All of its reports are on a vendor-defined usage page (`0xff0d`), so macOS does not treat it as a pointing device by itself: with no driver running, the pen does nothing. That also means the driver does not need to seize the device to stop macOS reacting to it.

When the tablet is attached, the driver writes feature report 2 with the value 2, which asks for full pen reports. Wacom's driver and the Linux kernel driver do the same.

The driver uses IOKit's `IOHIDManager` with matching and removal callbacks, so plugging the tablet in or out is noticed immediately, with no polling.

### The pen report

The report layout comes from the tablet's own HID report descriptor (`ioreg -r -c IOHIDDevice -l` shows it). The pen report has ID `0x10`:

| Byte | Content |
|---|---|
| 0 | Report ID, `0x10` |
| 1 | Flags: bit 0 tip touching, bit 1 lower pen button, bit 2 upper pen button, bit 5 pen in range |
| 2–4 | X, 24 bits little-endian, 0–15200 |
| 5–7 | Y, 24 bits little-endian, 0–9500 |
| 8–9 | Pressure, 16 bits little-endian, 0–4095 (unused) |

The coordinates are in hundredths of a millimetre, which matches the 152 × 95 mm active area. A real report with the tip pressed near the middle of the tablet:

```
10 61 cf 1f 00 46 11 00 19 00
   │  └──x───┘ └──y───┘ └pr─┘
   └ flags: in range + tip
```

The four buttons on the tablet arrive in a separate report (ID `0x11`): byte 1 has one bit per button, set while it is down. `PadReport` decodes it and `TabletButtons` runs the action assigned to each button. Which bit is which button, left to right, is taken from the descriptor and has not been checked against real presses; `make probe` prints the buttons that are down.

### The status report

About once a second the tablet also sends a status report (ID `0x13`), over USB too. Read from the descriptor, and not yet checked against a known battery level: the low seven bits of byte 1 are the battery level in percent, and the top bit is set while it is charging. `13 5a …` and `13 da …` are both 90%, the second while charging. The driver does not use this report.

### Bluetooth

Not supported. Over Bluetooth the tablet keeps the vendor ID `0x056a` and takes product ID `0x0377` (USB is `0x0376`), and macOS exposes it through the same `IOHIDManager`, so only the report decoding would differ: the pen report has another layout, said by the Linux kernel's Wacom driver to carry several pen samples per report together with the buttons and the battery level. None of that has been seen from this tablet. A plan for it was dropped in November 2026, when the owner's tablet would not run from its battery; `git log -- docs/plans/bluetooth-support.md` has it.

`make probe` listens to any Wacom device and prints each report in full, with the product ID and transport, so a capture over Bluetooth is the place to start.

### Android mode

Holding the two outer tablet buttons for a few seconds switches the tablet to Android mode. It then re-enumerates with vendor ID `0x2d1f` and presents itself as a generic HID pen, which macOS handles by itself on a single display with a reduced active area. Neither this driver nor Wacom's matches that ID. The same hold switches it back.

## Mapping to the displays

The full tablet surface is stretched over the bounding box of all active displays, or over one display if the settings name one, in the global coordinate space macOS uses for mouse events. The display list is re-read at most twice a second while the pen is in use, so display changes need no notification handling.

When displays differ in size, the bounding box has areas that belong to no display. A position that lands there is snapped to the nearest point on a display.

## Clicks, drags and scrolling

All distances in the pen logic are measured on the tablet, in millimetres, not on screen. On a wide multi-display setup a single screen point can be a tenth of a millimetre of pen travel, far less than a pen tip slides when it is pressed down, so screen-based thresholds do not work.

### Telling a click from a drag

A click and a drag begin identically: the tip touches the surface. The driver separates them by delaying the decision.

- When the tip touches, the left button goes down and the cursor is held at that point.
- For the first *quick-tap time* (0.15 s), the pen may slide up to the *quick-tap tolerance* (1.5 mm) and the cursor stays held. If the tip lifts in that time, the result is a clean click at the point of first contact.
- After that time, only the *drag threshold* (0.75 mm) applies.
- Once the pen has moved past the tolerance in force, the hold is released and the cursor follows the pen: a drag.

So a quick tap is forgiving, a fast long stroke starts dragging at once, and a deliberate press-and-hold drags on a small movement.

A second tap that lands within the *double-click distance* and the system's double-click time is posted at the first tap's position with a click count of two, so double-clicks register even when the two taps are a millimetre apart.

A double-click holds the cursor from the first tap to the end of the second. A second tap continues a click when it is a quick double-tap (within the *double-tap time* of the first press, 0.3 s by default, anywhere inside the double-click distance) or an unhurried one back on the same spot (inside the system's double-click time and the drag threshold). Anything else is a click of its own, so a quick click on the next row of a table is not mistaken for a double-click on the first. After a click the cursor stays on it for as long as a tap would still continue it, because a hovering pen drifts and would carry the cursor off the target. While the second tap is down it may slide up to the double-click distance, for any length of time, before it turns into a drag: a second tap lands harder than a first.

### Scrolling

While a pen button assigned to scrolling is held and the tip is on the surface, pen movement becomes pixel-precise scroll events and the cursor stays where it was. Lifting the tip pauses scrolling, so the pen can be repositioned like lifting a mouse. Touching the tip down for a scroll never clicks, including when the button is released before the tip.

With *Lock to one direction* on, the default, each scroll keeps to one axis. The driver holds the first millimetre of pen travel back, picks the axis the pen moved further along, sends the held-back travel on that axis and ignores the other one until the tip lifts.

## Modifier keys

A click with Command or Shift held on the keyboard is a Command-click or a Shift-click. The driver follows those keys from the keyboard's own events, with a listen-only event tap, and sets them on every event it posts. It does not ask macOS which keys are held: an event the driver posts writes its modifier flags into that answer, so a click that carried Command just as the key was released would keep Command held for every click after it.

## Permissions

Posting mouse events requires the **Accessibility** permission, and reading a HID device can require **Input Monitoring**. macOS ties both to the code signature of the app that asks. Started from a terminal, as `make run` does, the driver runs under the terminal's permission.

An installed copy that starts at login needs its own grant, and therefore a stable signing identity: with ad hoc signing the grant is lost on every rebuild. That is why start-at-login is not set up yet.

The app is not sandboxed. A sandboxed app cannot post events to other apps.

## Why not a system extension?

A DriverKit extension could present the tablet to macOS as a real pointing device, with no Accessibility permission. It also needs entitlements that Apple grants on request, a paid developer account and notarization. For a mouse replacement on one machine, a user-space app does the same job with far less machinery.
