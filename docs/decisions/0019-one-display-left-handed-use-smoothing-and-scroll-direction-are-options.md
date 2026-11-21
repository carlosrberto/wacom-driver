# 0019. One display, left-handed use, smoothing and scroll direction are options

- Status: accepted
- Date: 2026-11-21

## Context

Several behaviours were fixed in the code, and the owner asked for them as
settings: the scroll direction, which display the tablet maps onto, the
tablet's orientation, how far a scroll travels before it locks to an axis,
and smoothing of the cursor.
[0004](0004-the-tablet-maps-absolutely-onto-all-connected-displays.md)
turned a single-display mapping down as the default; as an option it costs
little.

## Decision

All five are settings, with defaults that leave the behaviour as it was:

- **Display**: all displays, or one, saved by the display's UUID. A saved
  display that is not connected falls back to all. A tablet button can
  cycle through them ([0018](0018-the-tablet-s-buttons-run-actions-chosen-in-the-settings.md)).
- **Left-handed**: the pen position is turned half a turn before anything
  else uses it, so mapping, clicks and scrolling all follow.
- **Smoothing**: each report moves the position only part of the way to
  the new one. Off by default.
- **Reverse direction** and **Lock after**, for scrolling
  ([0012](0012-scrolling-locks-to-one-axis-as-an-option.md)).

The settings window is split into three tabs, Pen, Scrolling and Tablet,
of one height, since one page no longer held everything.

## Alternatives

- **A chosen area of the tablet, or forced proportions**: no request for
  it; the mapping stays the whole tablet onto whatever is selected.
- **Smoothing by time instead of by report**: independent of the report
  rate, which matters once Bluetooth sends fewer reports. More code for a
  setting that is off by default; revisit with Bluetooth.
- **The display saved by its number**: it changes across reboots.

## Consequences

- Mapped to one display, the tablet's 16:10 fits most displays better than
  it fits two side by side, and the cursor moves less per millimetre.
- Smoothing delays taps as well as movement, and its strength depends on
  how many reports a second arrive.
- Left-handed use reverses which tablet button is "1", since they are
  numbered by their position in the report.
