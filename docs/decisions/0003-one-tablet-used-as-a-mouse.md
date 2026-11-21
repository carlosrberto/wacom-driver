# 0003. One tablet, used as a mouse

- Status: accepted
- Date: 2026-11-17

## Context

The driver exists for one Intuos BT S (CTL-4100WL), used only as a mouse
replacement. Supporting drawing would mean posting tablet events with
pressure and tilt and testing them against each drawing app; supporting
other tablets would mean a table of devices and report formats.

## Decision

The driver matches one device, USB `056a:0376`, and turns its pen into mouse
and scroll events. Pressure, tilt, the eraser and the four buttons on the
tablet are ignored. Everything specific to the tablet is in `Tablet.swift`.

## Alternatives

- **A device table, as in the Linux driver or OpenTabletDriver**: nothing to
  test it against, and those projects already cover that ground.
- **Tablet events with pressure**: no use for them here.

## Consequences

- The code stays small, and each behaviour can be tuned for mouse use.
- Another tablet needs new values in `Tablet.swift` and possibly a new
  report decoder. The README says so.
- Bluetooth is a second product ID and report format for the same tablet;
  see *Bluetooth* in [how it works](../how-it-works.md#bluetooth).
