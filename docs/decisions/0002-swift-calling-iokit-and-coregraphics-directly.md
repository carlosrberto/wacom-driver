# 0002. Swift, calling IOKit and CoreGraphics directly

- Status: accepted
- Date: 2026-11-17

## Context

Go, Rust and Swift were considered. Nearly all of the driver is calls into
Apple frameworks: IOKit for the device, CoreGraphics for events and the
display layout, AppKit and SwiftUI for the menu bar item and settings.

## Decision

The driver is written in Swift and has no third-party dependencies.

## Alternatives

- **Rust**: works through binding crates, with `unsafe` code around the
  callbacks. Its strengths, memory safety at scale and portability, matter
  little for a few hundred lines that only run on macOS.
- **Go**: every framework call goes through cgo, and callbacks from the
  system's run loop are awkward to wire up.

## Consequences

- The same language covers the driver, the settings window and the tests.
- Performance was not a factor: the tablet sends a few hundred small reports
  a second.
