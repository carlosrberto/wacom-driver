# 0006. A click is told from a drag by time as well as distance

- Status: accepted
- Date: 2026-11-18

## Context

A click and a drag begin identically: the tip touches the surface. A single
distance threshold large enough to stop taps from dragging made window drags
start late.

## Decision

When the tip touches, the left button goes down and the cursor is held at
that point. For the first *quick-tap time* (0.15 s) the pen may slide up to
the *quick-tap tolerance* (1.5 mm) and stay held; after that only the *drag
threshold* (0.75 mm) applies. Past the tolerance in force, the cursor
follows the pen. A second tap within the *double-click distance* (2.5 mm)
and the system's double-click time is posted at the first tap's position.
All four values are settings.

## Alternatives

- **One distance threshold**: either taps drag or drags start late.
- **Sending the button press only once the gesture is known**: no stray
  drags at all, but every click would be delayed.

## Consequences

- A very short, very quick drag (under the quick-tap tolerance and time)
  registers as a click.
- When a drag starts, the cursor moves from the press point to the pen in
  one step.
- The right values differ between people, hence the settings.
