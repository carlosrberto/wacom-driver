# Screenshots

The settings window, opened with **Settings…** from the menu bar icon. It has three tabs; the **Start at login** switch and **Restore Defaults** stay at the bottom of each. What every control does is described in the [README](../README.md#settings).

## Pen

The pen's two buttons, and how a tap is told from a drag and a double-click from two clicks.

![The Pen tab: pen buttons, double-clicking, and clicking and dragging](screenshots/settings-pen.png)

## Scrolling

Scroll speed in each direction, the direction itself, and the lock that keeps a scroll to one axis.

![The Scrolling tab: speed and direction](screenshots/settings-scrolling.png)

## Tablet

Which display the tablet maps onto, left-handed use, smoothing, and an action for each of the four buttons on the tablet.

![The Tablet tab: mapping and tablet buttons](screenshots/settings-tablet.png)

## Taking them again

The screenshots are taken by hand, in the light appearance, with the tablet plugged in so the header reads "Tablet connected":

1. Open the settings window and choose the tab.
2. Press ⌘⇧4, then Space, and hold Option while clicking the window. Holding Option leaves macOS's wide shadow out.
3. Frame the capture, which adds a hairline edge and a small shadow, and writes it into place:

   ```sh
   swift scripts/frame-screenshot.swift ~/Desktop/capture.png docs/screenshots/settings-pen.png
   ```

   The files are `settings-pen.png`, `settings-scrolling.png` and `settings-tablet.png`. Run the script on the raw capture, never on an image it has already framed.

Without the edge, a light window on a light page has no visible outline. The values shown are the owner's own; a fresh install starts from the defaults listed in the README.
