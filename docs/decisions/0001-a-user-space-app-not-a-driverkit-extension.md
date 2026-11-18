# 0001. A user-space app, not a DriverKit extension

- Status: accepted
- Date: 2026-11-16

## Context

Wacom's official driver was slow to start after a reboot, slow to recover
after the tablet was unplugged and plugged back in, and at times treated two
displays as one. It runs as seven processes started by four launch items.

The tablet is a USB HID device. All of its reports are on a vendor-defined
usage page, so macOS does nothing with them by itself, and a replacement
only has to read the reports and produce pointer events.

## Decision

The driver is an ordinary app. It reads the tablet through IOKit's
`IOHIDManager` and posts mouse and scroll events with `CGEvent`. There is no
kernel extension and no system extension.

## Alternatives

- **A DriverKit extension** that presents the tablet to macOS as a real
  pointing device: no Accessibility permission, but it needs entitlements
  Apple grants on request, a paid developer account and notarization.
- **OpenTabletDriver or MockTab**: both exist and are maintained. This
  tablet is listed as supported by the first and as experimental by the
  second. Neither was tried; the owner wanted a driver of their own,
  limited to one tablet.
- **Staying with Wacom's driver**: the problems above.

## Consequences

- Posting events needs the Accessibility permission, and reading the device
  can need Input Monitoring. Both are tied to the app's code signature.
- The app cannot be sandboxed: a sandboxed app cannot post events to others.
- Wacom's driver must not run at the same time; both would move the cursor.
- Apps see a mouse, never a tablet.
