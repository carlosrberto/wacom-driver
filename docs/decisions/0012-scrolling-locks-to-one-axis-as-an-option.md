# 0012. Scrolling locks to one axis, as an option

- Status: accepted
- Date: 2026-11-19

## Context

Scrolling follows the pen in both directions at once
([0007](0007-scrolling-needs-the-scroll-button-and-the-tip-on-the-surface.md)).
A hand never moves a pen in a perfectly straight line, so scrolling down a
page also slid it sideways wherever the content was wider than its window.

## Decision

With **Lock to one direction** on (`scrollAxisLock`, the default), each
scroll keeps to one axis. Pen travel is held back until the pen has moved
1 mm from where the tip touched; the larger of the two components then
picks the axis, the held-back travel is sent along it, and the other axis
is ignored until the tip lifts. The next touch picks again. With the
setting off, scrolling is free in both directions as before.

## Alternatives

- **Always locked, with no setting**: panning around an image or a canvas
  needs both directions.
- **Re-deciding the axis during the scroll**, as trackpads do when the
  movement turns: the pen's drift would trip it. Lifting the tip is already
  the way to start over.
- **Deciding from the first report**: one report is a few hundredths of a
  millimetre, mostly noise.

## Consequences

- The first millimetre of a locked scroll arrives in one step.
- Changing direction means lifting the tip and touching again.
- The 1 mm is a constant in `Pointer.swift`, not a setting.
