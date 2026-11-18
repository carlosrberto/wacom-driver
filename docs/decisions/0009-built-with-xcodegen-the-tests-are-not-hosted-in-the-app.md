# 0009. Built with xcodegen; the tests are not hosted in the app

- Status: accepted
- Date: 2026-11-18

## Context

The driver began as a Swift package. A menu bar app needs a bundle with an
Info.plist, a bundle identifier and a code signature, and the owner's other
Mac app, Markraw, already has a build set-up for that.

## Decision

`project.yml` and xcodegen generate the Xcode project; the Makefile,
`scripts/build.sh`, `scripts/test.sh` and the git hooks are adapted from
Markraw. The generated project is tracked.

The unit tests are not hosted in the app. The logic files are compiled into
the test bundle, and `Pointer` reaches the system only through
`PointerOutput` and injected closures for its clock, settings and screen
mapping.

## Alternatives

- **Staying with Swift Package Manager and a script that assembles the
  bundle**: signing with an Apple certificate is Xcode's job.
- **Tests hosted in the app**, as in Markraw: launching the app starts the
  driver, which would post real mouse events during a test run.

## Consequences

- `make generate` is needed after adding or removing a Swift file.
- A new logic file must be listed in the test target's `sources`.
- A change to click, drag or scroll behaviour can be tested without a
  tablet.
