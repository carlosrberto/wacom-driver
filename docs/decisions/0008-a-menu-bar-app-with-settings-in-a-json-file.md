# 0008. A menu bar app, with settings in a JSON file

- Status: accepted
- Date: 2026-11-18

## Context

Tuning the click and scroll values meant editing constants, rebuilding and
restarting the driver. The driver also had no visible state: nothing showed
whether it was running or had found the tablet.

## Decision

The driver is a menu bar app with no Dock icon (`LSUIElement`). Its menu
shows whether the tablet is connected and opens a settings window and an
About window. Settings apply at once and are saved to
`~/Library/Application Support/WacomDriver/settings.json`; a key missing
from the file keeps its default.

The HID manager is scheduled in the common run loop modes. In the default
mode alone the pen stops while a menu is open or a slider is dragged, and
the pen is what operates them.

## Alternatives

- **A config file only, reloaded on save**: less code, but every adjustment
  is an edit in a text editor.
- **A background agent plus a separate settings app**: two processes and a
  channel between them.
- **`UserDefaults`**: fine, but a JSON file is easy to read, copy and
  delete.

## Consequences

- One process does everything; the settings window is built only when it is
  opened.
- Running from a terminal still works, which is how it is started until it
  is signed.
