# Decisions

Decision records: why Wacom Driver is built the way it is, and what was
turned down. [`AGENTS.md`](../../AGENTS.md) says how the code works now and
links here for the reasons; [plans](../plans/README.md) hold work that isn't
done yet.

A record is never edited once accepted (a typo or a broken link aside). A
later decision that changes one is a new record: its status says
`accepted, supersedes [NNNN](…)`, and the old one's becomes
`superseded by [NNNN](…)`, the only edit an accepted record gets.

Records 0001–0010 were written after the fact (on 2026-11-18, dated by the
day each decision was made). Their alternatives are the ones that were
discussed, not always all that exist.

## Writing one

Write a record when a change sets something a later contributor could
reasonably undo without knowing why: a platform requirement, a dependency,
a persistence format, a behaviour the owner asked for, a cross-cutting
pattern.

`make decision TITLE="Scrolling uses line units"` creates the next number
from the template below and adds it to the index. Commit it with the change
it records. `scripts/check-docs.sh` (run by `make test`) checks the
numbering, headings, status and date lines, and this index.

```markdown
# NNNN. Title

- Status: accepted
- Date: YYYY-MM-DD

## Context

What made a decision necessary: the problem, the forces, the constraints.

## Decision

What the driver does, in the present tense.

## Alternatives

- **Another way**: why not.

## Consequences

What follows, good and bad.
```

Status is `accepted`, `superseded by [NNNN](NNNN-….md)` or, on the newer
record, `accepted, supersedes [NNNN](NNNN-….md)`.

## Index

| | Decision |
|---|---|
| [0001](0001-a-user-space-app-not-a-driverkit-extension.md) | A user-space app, not a DriverKit extension |
| [0002](0002-swift-calling-iokit-and-coregraphics-directly.md) | Swift, calling IOKit and CoreGraphics directly |
| [0003](0003-one-tablet-used-as-a-mouse.md) | One tablet, used as a mouse |
| [0004](0004-the-tablet-maps-absolutely-onto-all-connected-displays.md) | The tablet maps absolutely onto all connected displays |
| [0005](0005-pen-distances-are-measured-in-millimetres-on-the-tablet.md) | Pen distances are measured in millimetres on the tablet |
| [0006](0006-a-click-is-told-from-a-drag-by-time-as-well-as-distance.md) | A click is told from a drag by time as well as distance |
| [0007](0007-scrolling-needs-the-scroll-button-and-the-tip-on-the-surface.md) | Scrolling needs the scroll button and the tip on the surface |
| [0008](0008-a-menu-bar-app-with-settings-in-a-json-file.md) | A menu bar app, with settings in a JSON file |
| [0009](0009-built-with-xcodegen-the-tests-are-not-hosted-in-the-app.md) | Built with xcodegen; the tests are not hosted in the app |
| [0010](0010-the-artwork-is-drawn-in-code.md) | The artwork is drawn in code |
| [0011](0011-agents-md-for-the-current-state-records-for-the-reasons.md) | AGENTS.md for the current state, records for the reasons |
| [0012](0012-scrolling-locks-to-one-axis-as-an-option.md) | Scrolling locks to one axis, as an option |
| [0013](0013-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md) | Releases are signed with a Developer ID that stays out of the repository |
| [0014](0014-a-launch-agent-starts-the-installed-copy-at-login.md) | A launch agent starts the installed copy at login |
| [0015](0015-wacom-s-driver-is-disabled-not-uninstalled.md) | Wacom's driver is disabled, not uninstalled |
| [0016](0016-releases-are-notarized.md) | Releases are notarized |
| [0017](0017-a-double-click-holds-the-cursor-from-the-first-tap-to-the-end-of-the-second.md) | A double-click holds the cursor from the first tap to the end of the second |
| [0018](0018-the-tablet-s-buttons-run-actions-chosen-in-the-settings.md) | The tablet's buttons run actions chosen in the settings |
| [0019](0019-one-display-left-handed-use-smoothing-and-scroll-direction-are-options.md) | One display, left-handed use, smoothing and scroll direction are options |
| [0020](0020-the-app-writes-its-own-launch-agent.md) | The app writes its own launch agent |
| [0021](0021-modifier-keys-on-posted-events-are-followed-from-the-keyboard.md) | Modifier keys on posted events are followed from the keyboard |
| [0022](0022-modifier-keys-are-followed-with-an-event-tap.md) | Modifier keys are followed with an event tap |
