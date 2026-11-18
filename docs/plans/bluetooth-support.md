# Plan: Bluetooth support

Make the driver work when the Intuos BT S is connected over Bluetooth, not only over USB. Wacom's driver never worked well for the owner over Bluetooth, which is the reason to try.

**Status:** blocked: needs a capture of the tablet's Bluetooth reports (step 1). Nothing below is built yet.

## What is known

- Over Bluetooth the tablet has the same vendor ID, `0x056a`, and product ID `0x0377` (USB is `0x0376`). The owner's Mac already has it paired; `system_profiler SPBluetoothDataType` lists it.
- macOS exposes a Bluetooth HID device through the same `IOHIDManager` the driver uses for USB, so attach and removal callbacks, `Screens`, `Pointer`, the settings and the windows need no change.
- The pen report differs from USB's ([how it works](../how-it-works.md#the-pen-report)). From memory of the Linux kernel's Wacom driver, not checked against this tablet: reports have ID `0x80` (and possibly `0x81`), each carries several pen samples, and the same report carries the battery level and the tablet's buttons. Treat this as a hint for reading the capture, nothing more.

## What is not known

- The byte layout of the Bluetooth pen report: where the samples are, how many per report, how an unused sample slot is marked.
- Whether the coordinate range is the same as USB's (0–15200 by 0–9500).
- Whether the tablet needs the mode switch the USB path sends (feature report 2, value 2), a different one, or none.
- How many reports a second arrive, and whether the cursor is smooth enough without interpolating between samples.
- What macOS reports when the tablet sleeps, wakes, goes out of range or is switched to USB while paired.
- Whether reading a Bluetooth HID device asks for the Input Monitoring permission where USB did not.

## Steps

1. **Capture.** With the USB cable unplugged and the tablet connected over Bluetooth, run `make probe` and move the pen for the 10 seconds: hover, press the tip, press each pen button, press a tablet button. A mouse or trackpad is needed, since the driver does not move the cursor in this mode yet. The probe already listens to any Wacom device and prints the product ID and transport. Also save the report descriptor: `ioreg -r -c IOHIDDevice -l -w 0` while connected.
2. **Decode.** Work out the layout from the capture and the descriptor, and write it into [how it works](../how-it-works.md) next to the USB table.
3. **Model.** `Tablet.swift` describes two transports instead of one: product ID, report ID and decoder for each. A decoder returns zero or more `PenReport` values per HID report, since a Bluetooth report may hold several samples; the USB decoder returns one. `main.swift` matches both product IDs and feeds every sample to `Pointer` in order.
4. **Test.** Unit tests for the Bluetooth decoder, built from captured bytes, as `PenReportTests` does for USB. `PointerTests` needs nothing new: it works on `PenReport`.
5. **Try it.** Cursor, clicks, drags, double-clicks and scrolling over Bluetooth, on both displays. Then the cases in *What is not known*: sleep and wake, out of range and back, USB plugged in while paired (the tablet should not be handled twice).
6. **Battery, if the report has it.** Show the level in the menu, and in the settings header next to the connection state.
7. **Docs.** README (*What it does not do* loses its Bluetooth line; *Troubleshooting* gains pairing notes), `AGENTS.md`, and a decision record for anything a later contributor could undo without knowing why, such as how multi-sample reports are handled.

## Limits to state up front

- Problems in the radio link itself, such as lag from interference or dropped connections, are below any driver. This plan can only fix what Wacom's software added on top.
- Bluetooth sends fewer reports a second than USB, so the cursor will be a little less smooth.

## Decide later

- Smoothing or interpolating between samples, if the report rate makes the cursor visibly step.
- A low-battery notification.
- The tablet's four buttons, which the Bluetooth report may carry alongside the pen: they are ignored over USB ([0003](../decisions/0003-one-tablet-used-as-a-mouse.md)), and should behave the same on both.

Delete this plan when steps 1 to 5 and 7 are done.
