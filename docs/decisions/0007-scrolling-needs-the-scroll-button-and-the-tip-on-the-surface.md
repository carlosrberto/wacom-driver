# 0007. Scrolling needs the scroll button and the tip on the surface

- Status: accepted
- Date: 2026-11-18

## Context

The driver first scrolled whenever the scroll button was held and the pen
was in range. Lifting the pen to reposition it, as one lifts a mouse, kept
scrolling, because the pen is still in range a centimetre above the surface.

## Decision

Scrolling happens only while a pen button assigned to scrolling is held and
the tip is touching. The content follows the pen, the cursor stays where it
was, and lifting the tip pauses scrolling. Touching the tip down for a
scroll never clicks, including when the button is released before the tip.

## Alternatives

- **Scrolling while hovering**: the behaviour that was replaced.

## Consequences

- Scrolling is a two-part gesture: button, then drag on the surface.
- The cursor does not move while the scroll button is held.
