# 0022. Modifier keys are followed with an event tap

- Status: accepted
- Date: 2026-12-29

## Context

After [0021](0021-modifier-keys-on-posted-events-are-followed-from-the-keyboard.md)
the owner still saw clicks behave as Command-clicks with no key held, less
often than before. A logger that recorded each click next to the
keyboard's physical keys, read through IOKit, showed the cause: the
keyboard reported Command released, a `flagsChanged` event with no
modifier reached a session event tap, and the driver's next click still
carried Command. The driver had not been told of the release.

A second program followed the keys both ways at once, with a global
`NSEvent` monitor as 0021 chose and with a listen-only event tap. In three
minutes of ordinary use the monitor missed three Command releases that the
tap saw, each after the key had been held for about a second with another
app in front. The tap missed none.

## Decision

`SystemPointerOutput` follows the keyboard's modifier keys with a
listen-only event tap on the session's `flagsChanged` events, in the
common run loop modes. This replaces the `NSEvent` monitors of 0021; the
rest of 0021 stands: the system's modifier state is never read, and only
events with no posting process count.

When macOS disables the tap, the driver turns it back on and assumes no
modifier key is held. When macOS refuses the tap at start, the driver asks
again at each click until it gets one.

## Alternatives

- **Reading the keyboards' keys through IOKit**, as the logger did: it is
  the physical truth, but it is the keys before macOS applies the
  modifier key remapping of the keyboard settings, so Caps Lock set to act
  as Control would not count as Control.
- **Keeping the monitors and adding the tap**: the tap sees every event
  the monitors see, so they add nothing.

## Consequences

- A release that no app is sent, which the monitors never heard of, is
  now followed.
- The tap does not depend on the application object, so the start-up
  order that left the menu bar item deaf to clicks in 0.1.1 no longer
  matters.
- A tap needs the Accessibility or the Input Monitoring permission; the
  driver needs the first anyway.
- Still not checked: whether macOS withholds these events from a tap
  while a password field has the keyboard. A key released then would stay
  held until the next modifier key press.
