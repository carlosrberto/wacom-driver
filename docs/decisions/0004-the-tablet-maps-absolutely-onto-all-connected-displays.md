# 0004. The tablet maps absolutely onto all connected displays

- Status: accepted
- Date: 2026-11-17

## Context

With two displays, the owner uses the tablet across both. The tablet is
16:10, and the two displays side by side are far wider.

## Decision

The full tablet surface is stretched over the bounding box of all active
displays (`Screens.swift`). The display list is read again at most twice a
second while the pen is in use, so connecting or disconnecting a display
needs no restart. A position in a gap of the bounding box snaps to the
nearest display.

## Alternatives

- **One display at a time, switched with a tablet button**: suggested first,
  for less horizontal stretch. Turned down: spanning both is how the tablet
  was already used.
- **Mouse mode (relative movement)**: the same cursor speed on any layout,
  and Wacom's settings on this machine contain a mouse-mode mapping. Left
  out: the tablet is only used with two displays.
- **Part of the tablet when one display is connected**, to keep the cursor
  speed constant: same reason.
- **Display reconfiguration callbacks instead of polling**: more code for
  half a second less delay.

## Consequences

- Horizontal movement is stretched more than vertical.
- With a single display the cursor covers less distance for the same pen
  movement, about a third horizontally on the owner's setup.
