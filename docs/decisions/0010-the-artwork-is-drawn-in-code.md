# 0010. The artwork is drawn in code

- Status: accepted
- Date: 2026-11-18

## Context

The menu bar item, the app icon and the logo in the windows need the same
picture at very different sizes. The first menu bar icon was a system
symbol that said little about a tablet.

## Decision

`TabletIcon.swift` draws a tablet with a pen across its corner. The app
icon version adds the tablet's side buttons and the active-area corner
marks; `make icon` renders it into the asset catalog. The menu bar version
leaves those out and sits on whole points with a 1.5 pt line. The settings
and About windows draw the logo themselves instead of showing the app icon.

## Alternatives

- **A system symbol**: none shows a tablet with a pen.
- **Image files from a design tool**: none was at hand, and two versions
  would have to be kept alike by hand.
- **The app icon inside the windows**: macOS 26 re-frames an icon that is
  not in its layered format with a border of its own.

## Consequences

- Changing the artwork is a code change followed by `make icon`.
- At 18 pixels on a non-Retina display the three button dots turn into a
  grey smudge, which is why the small version has none.
- In Finder and in Privacy & Security the app icon still gets the system
  frame until it is supplied in the layered format.
