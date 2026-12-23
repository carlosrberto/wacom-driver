# 0021. Modifier keys on posted events are followed from the keyboard

- Status: accepted
- Date: 2026-12-23

## Context

The owner reported clicks that behaved as Command-clicks with no key held:
links opening in a new tab, Dock icons revealing the app in Finder, often
several times in a row. A listen-only event tap, run for a day, showed
every such click carrying Command after the keyboard had reported the key
released.

The driver created each event from a `.hidSystemState` event source, so
the event took the modifier keys the system reported as held, and posted
it at the HID event tap. A test showed that an event posted there writes
its own flags back into that state: one mouse-moved event carrying Command
made the system report Command, and key 55, as down. An event created just
before Command was released and posted just after therefore put Command
back, every later event read it and wrote it again, and it stayed until
the key was really pressed and released once more.

## Decision

The driver never reads the system's modifier state. `SystemPointerOutput`
follows the keyboard's modifier keys itself, from `flagsChanged` events
(a global and a local `NSEvent` monitor), counting only events with no
posting process, which are real key presses. Each mouse and scroll event
has its modifier flags replaced by those keys together with the ones held
by a tablet button ([0018](0018-the-tablet-s-buttons-run-actions-chosen-in-the-settings.md)).

## Alternatives

- **Posting at the session event tap**, which in the same test did not
  write the system's state: it changes how every event of the driver is
  delivered, and that delivery was tuned and checked at the HID tap.
- **Posting no modifier flags at all**: a click with Command or Shift held
  on the keyboard would stop being a Command-click or a Shift-click.

## Consequences

- A modifier key held on the keyboard still applies to the pen's clicks
  and scrolling.
- An event the driver posts now also corrects the system's state, since it
  carries the keys really held.
- A modifier key pressed by another program (a macro that holds Command)
  does not apply to the pen.
- The monitors need the Accessibility permission, which the driver needs
  anyway. A key pressed or released while the driver is not told of it is
  missed until the next modifier key press; whether macOS withholds these
  events while a password field has the keyboard has not been checked.
- The driver starts with no modifier key held, so one held while it starts
  is not seen until it is pressed again.
