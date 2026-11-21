# 0018. The tablet's buttons run actions chosen in the settings

- Status: accepted
- Date: 2026-11-21

## Context

[0003](0003-one-tablet-used-as-a-mouse.md) left the four buttons on the
tablet unused. The owner asked for them to do something, shortcuts above
all. The tablet sends them in a report of their own (ID `0x11`), one bit
per button, and posting key events needs no permission beyond the
Accessibility grant the driver already has.

## Decision

Each button has an action in the settings (`Settings.tabletButtons`):
nothing, a recorded keyboard shortcut, a modifier key held while the button
is down, a mouse click where the cursor is (middle, right, double), or one
of two things the app does itself (open the settings, switch the mapped
display). The default is nothing.

`TabletButtons` turns the report into actions and, like `Pointer`, reaches
the system only through `PointerOutput`, so it is tested without a tablet.
It shares one output with `Pointer`: a modifier held with a tablet button
also applies to the pen's clicks. A release undoes the action the button
was pressed with, even if the settings changed in between.

This changes the part of 0003 about the buttons; the rest of it stands.

## Alternatives

- **Shortcuts only**: a held Shift or Command with the pen is the most
  useful thing a button under the other hand can do, and it is not a
  shortcut.
- **A list of named actions (Undo, Copy, Mission Control)**: they are all
  shortcuts, and the owner's own bindings may differ.
- **A key-recording library**: the recorder is forty lines.

## Consequences

- The button layout comes from the tablet's report descriptor and has not
  been checked against real presses: which bit is which button, left to
  right, is assumed. `make probe` now prints the buttons that are down.
- Holding the two outer buttons for a few seconds still switches the
  tablet to Android mode. That is in the tablet and cannot be turned off.
- A shortcut is sent as its key code, so it follows the key's position,
  not its letter, on another keyboard layout.
- Over Bluetooth the buttons arrive in a different report
  ([how it works](../how-it-works.md#bluetooth)).
