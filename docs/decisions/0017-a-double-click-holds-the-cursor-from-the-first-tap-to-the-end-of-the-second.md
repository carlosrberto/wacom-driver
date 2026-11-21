# 0017. A double-click holds the cursor from the first tap to the end of the second

- Status: accepted
- Date: 2026-11-21

## Context

Double-clicking one spot sometimes failed, and the cursor could be seen
moving at the second tap. A second tap near the first already counts as a
double-click and is posted at the first tap's position
([0006](0006-a-click-is-told-from-a-drag-by-time-as-well-as-distance.md)),
but two things around it moved the cursor:

- Between the taps the cursor followed the hovering pen. A hovering pen
  drifts, and across two displays one millimetre of drift is about 34
  points, so the cursor left the target and the second tap snapped it back.
- Once down, the second tap was held to the same limits as any press: 1.5
  mm for the first 0.15 s, then 0.75 mm. It lands harder and stays down
  longer than the first, and when it slid past those limits the cursor
  jumped to the pen and a drag began: a double-click drag, which moves an
  icon or selects text by word instead of opening anything.

## Decision

A second tap continues a click, as its double-click, in two cases:

- **A quick double-tap**: within the *double-tap time* of the first press
  (0.3 s by default), anywhere inside the *double-click distance* (2.5 mm
  by default).
- **An unhurried one**: later than that but inside the system's
  double-click time, only back on the same spot, within the *drag
  threshold* (0.75 mm).

Anything else is a click of its own, where the pen is. Distance alone
cannot tell the cases apart: rows of a table 20 points apart are 1.3 mm
apart on the tablet, less than a careless double-tap covers, so a quick
click on the next row was taken for a double-click on the first.

A click holds the cursor for as long as a tap would still continue it:

- **Between taps.** After a press that ended as a click, not a drag, the
  cursor stays on the click while a tap at the pen's position would
  continue it, by the two cases above. Otherwise it follows the pen.
- **During the second tap.** While a repeat click (click count two or
  more) is down, the cursor stays held until the pen has moved the
  double-click distance from where that tap landed, with no time limit.

First clicks, and the hold while one is down, are unchanged.

## Alternatives

- **Raising the drag threshold for every press**: all drags would start
  later, the problem [0006](0006-a-click-is-told-from-a-drag-by-time-as-well-as-distance.md)
  set out to avoid.
- **Never dragging from a repeat click**: double-click and drag, to select
  text word by word, would be gone.
- **Holding only during the second tap**: built first. The drag was gone,
  but the cursor still wandered between the taps and jumped back.

## Consequences

- For the double-tap time after a click, a pen movement smaller than the double-click
  distance does not move the cursor; after that, one smaller than the drag
  threshold. A larger one releases it at once.
- A click on a target closer than the double-click distance, made within
  the double-tap time of the last, still counts as a double-click on the
  first. Lowering either setting narrows that.
- A double-click and drag needs a stroke longer than the double-click
  distance to start.
- *Double-click distance* in the settings governs three things: how far
  apart two quick taps may be, how far the pen may hover between them, and
  how far the second may slide.
