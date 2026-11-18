# 0005. Pen distances are measured in millimetres on the tablet

- Status: accepted
- Date: 2026-11-18

## Context

The first version held the cursor still during a press until the pen had
moved 4 screen points, so that taps did not become drags. Clicks on web page
buttons still dragged them. Across both displays the tablet's 152 mm cover
5168 points, so 4 points were about 0.1 mm of pen travel, less than a tip
slides when it is pressed down.

Scroll speed had the same fault: it was scaled by the cursor distance, so it
changed with the display layout and differed between the two axes.

## Decision

Every distance in the pen logic (`Pointer.swift`) is measured on the tablet
in millimetres: the drag threshold, the quick-tap tolerance, the
double-click distance and the scroll speed (points per millimetre of pen
travel). The tablet reports hundredths of a millimetre, so the conversion is
exact.

## Alternatives

- **Larger thresholds in screen points**: right for one display layout and
  wrong for the next.

## Consequences

- Behaviour is the same on any display layout.
- The settings window shows millimetres.
- A test of click or scroll behaviour states pen positions in millimetres.
