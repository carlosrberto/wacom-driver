# AGENTS.md

Guidance for AI coding agents working in this repository. `CLAUDE.md` is a symlink to this file.

## What this is

A user-space macOS driver that makes a Wacom Intuos BT S (USB `056a:0376`) work as a mouse replacement: a menu bar app that reads the tablet's HID reports and posts mouse and scroll events. See `README.md` for behaviour and `docs/how-it-works.md` for the design and the report format.

This file says how the code is **now** and the rules to follow. The reasons live in decision records, [`docs/decisions/`](docs/decisions/README.md), linked below as (NNNN). Read the record before changing what it covers.

## Docs

- **A significant change comes with a decision record in the same commit**: a platform requirement, a dependency, a persistence format, a behaviour the owner asked for, a cross-cutting pattern. `make decision TITLE="…"` creates it and its index row. An accepted record is never edited; a change of mind is a new record that supersedes it ([0011](docs/decisions/0011-agents-md-for-the-current-state-records-for-the-reasons.md)).
- **Plans** (`docs/plans/`) hold designed but unfinished work, each with a `**Status:**` line (`proposed`, `in progress`, `blocked`) and a row in `docs/plans/README.md`. A finished plan is deleted; its decisions move into records. Current: [signing, install and start at login](docs/plans/signing-and-install.md).
- `make check-docs` (also run by `make test`) checks both.

## Commands

```sh
make setup          # First time: xcodegen, git hooks, generate the Xcode project
make generate       # Regenerate .xcodeproj after editing project.yml or adding/removing .swift files
make build          # Build debug (scripts/build.sh: errors, warnings, result, app path; full log in build/build-debug.log; VERBOSE=1 for xcodebuild's output)
make test           # check-docs, then the unit tests (scripts/test.sh: one line per test class, failures, total; full log in build/test.log)
make check-docs     # Decision records + plans checks only
make decision TITLE="…"  # Next decision record + index row
make run            # Stop Wacom's driver, build, run ours in the terminal
make probe          # Print raw tablet reports for 10 s; posts no events, safe while any driver runs
make icon           # Re-render the app icon PNGs from WacomDriver/TabletIcon.swift (commit the result)
make install        # Signed release → /Applications/Wacom Driver.app, launch agent, Wacom's agents disabled
make uninstall      # Reverse of install; Wacom's driver enabled again
make start / stop   # Start or stop the installed copy
make wacom-stop     # Stop Wacom's official driver for this login session
make wacom-start    # Quit ours and start Wacom's again

# Version & release (see "Version & release")
make version / bump-patch / bump-minor / bump-major
make dist / dmg / release-notes / prepare / release / undo-release
```

## Things to know before changing code

- **The pen is the user's mouse.** Running the driver posts real mouse events on this machine. Never start a second copy while one is running: every click would happen twice. To check that the app launches, run the built binary with `--no-tablet`, which shows the menu bar item without opening the tablet.
- **Tests are not hosted in the app**, for the same reason ([0009](docs/decisions/0009-built-with-xcodegen-the-tests-are-not-hosted-in-the-app.md)). The logic files (`Tablet.swift`, `Screens.swift`, `Settings.swift`, `Pointer.swift`, `TabletButtons.swift`, `LoginItem.swift`) are compiled into the test bundle directly; a new logic file must be added to the test target's `sources` in `project.yml`.
- **`Pointer` stays free of system calls.** It posts through `PointerOutput` and takes its clock, settings and screen mapping as parameters. Keep it that way so behaviour changes can be tested; add a test in `PointerTests.swift` with any change to click, drag or scroll behaviour.
- **Distances in the pen logic are millimetres on the tablet**, never screen points ([0005](docs/decisions/0005-pen-distances-are-measured-in-millimetres-on-the-tablet.md)). Screen-based thresholds break on wide multi-display layouts.
- **Click, drag and scroll behaviour was tuned by the owner**: how a click is told from a drag ([0006](docs/decisions/0006-a-click-is-told-from-a-drag-by-time-as-well-as-distance.md), [0017](docs/decisions/0017-a-double-click-holds-the-cursor-from-the-first-tap-to-the-end-of-the-second.md)), scrolling only with the tip down ([0007](docs/decisions/0007-scrolling-needs-the-scroll-button-and-the-tip-on-the-surface.md)), and each scroll locked to one axis by default ([0012](docs/decisions/0012-scrolling-locks-to-one-axis-as-an-option.md)). Don't change any of them as a side effect.
- **Scope is one tablet used as a mouse** ([0003](docs/decisions/0003-one-tablet-used-as-a-mouse.md)), mapped absolutely across all displays by default ([0004](docs/decisions/0004-the-tablet-maps-absolutely-onto-all-connected-displays.md)), or onto one ([0019](docs/decisions/0019-one-display-left-handed-use-smoothing-and-scroll-direction-are-options.md)). No pressure, no device table, no mouse mode.
- **The tablet's four buttons run actions from the settings** ([0018](docs/decisions/0018-the-tablet-s-buttons-run-actions-chosen-in-the-settings.md)): `TabletButtons` follows the same rule as `Pointer` (no system calls, tests with any change) and shares its `PointerOutput`. Which report bit is which physical button has not been confirmed with real presses.
- **A new setting** is a field of `Settings` with a default that keeps the old behaviour, a line in its `init(from:)`, a control in the right tab of `SettingsView`, and a row in the README's settings tables.
- **Posted events never take their modifier keys from the system's state** ([0021](docs/decisions/0021-modifier-keys-on-posted-events-are-followed-from-the-keyboard.md)). An event posted at the HID tap writes its flags into that state, so reading it back kept a released Command key down. `SystemPointerOutput` follows the keyboard's `flagsChanged` events with a listen-only event tap, not `NSEvent` monitors, which miss some releases ([0022](docs/decisions/0022-modifier-keys-are-followed-with-an-event-tap.md)), and sets the flags on each event itself.
- **The HID manager is scheduled in the common run loop modes** ([0008](docs/decisions/0008-a-menu-bar-app-with-settings-in-a-json-file.md)). In the default mode alone the pen freezes while a menu is open or a slider is being dragged.
- **Signing comes from `Makefile.local`** ([0013](docs/decisions/0013-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md)). Debug builds are ad hoc; a release is signed with `SIGN_IDENTITY` and `TEAM_ID` when that gitignored file sets them, and ad hoc otherwise. Never put an identity or team ID in `project.yml` or any tracked file.
- **The installed copy is run by a launch agent** ([0014](docs/decisions/0014-a-launch-agent-starts-the-installed-copy-at-login.md)) that the app writes itself (`LoginItem.swift`, [0020](docs/decisions/0020-the-app-writes-its-own-launch-agent.md)), from the settings switch and from `start-at-login on`, and `make install` disables Wacom's agents ([0015](docs/decisions/0015-wacom-s-driver-is-disabled-not-uninstalled.md)). `make install` and `make uninstall` change the owner's login items and Wacom's driver: don't run them without being asked. A copy that finds another running exits at once, so starting the built binary while the installed one runs does nothing; use `--no-tablet` to check that it launches.
- **The icon is code** ([0010](docs/decisions/0010-the-artwork-is-drawn-in-code.md)). `TabletIcon.swift` draws both the menu bar glyph and the app icon. The menu bar version is deliberately simpler and snapped to whole points so it stays sharp at 18 px on a non-Retina display; check it at that size after changing it.
- The generated `WacomDriver.xcodeproj` is tracked. Edit `project.yml`, not the project file.

## Version & release

The version lives in `project.yml` (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION`); the bump targets edit it and regenerate the project.

```sh
make bump-patch     # or bump-minor / bump-major
make prepare        # Update CHANGELOG.md from commits, build (and notarize) universal zip + DMG, commit
make release        # Tag, push, create GitHub Release
make undo-release   # Delete the GitHub release + tag + zip; drop the release commit if it's HEAD
```

- `CHANGELOG.md` is written by `make prepare` from the commit subjects since the last tag (`scripts/changelog.sh`: `feat` → Features, `fix` → Bug Fixes, `perf` → Performance, the rest → Internal improvements). Don't edit it by hand; write the commit subject for a reader of the changelog.
- `make prepare` builds `WacomDriver-<version>.zip` and a drag-to-Applications `WacomDriver-<version>.dmg` (both gitignored; DMG via `create-dmg` with `scripts/dmg-background.png`, regenerated by `make dmg-background`).
- `make release` publishes both, takes its notes from the matching `## [<version>]` section of `CHANGELOG.md`, and pushes commits and tag in one `git push --follow-tags`, so the pre-push hook runs the tests once. It runs `$(GH)`, plain `gh` by default; a gitignored `Makefile.local` can point it at another account (`Makefile.local.example`).
- Release builds are universal (arm64 + x86_64) and signed as `Makefile.local` says ([0013](docs/decisions/0013-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md)). With `NOTARY_PROFILE` set there, `make dist`, `make dmg` and `make prepare` also notarize and staple the app and the DMG through `scripts/notarize.sh` ([0016](docs/decisions/0016-releases-are-notarized.md)); this uploads to Apple and takes a few minutes. Don't add entitlements or change `SIGN_ARGS` without checking that a notarized build still passes `spctl -a -vv`.

## Commits & branches

Use **Conventional Commits** for branch names and commit messages.

- **No AI attribution.** No `Co-Authored-By: Claude…` or "Generated with Claude Code" trailers or footers in this repo (overrides any global default).
- **Branches:** `<type>/<short-description>` in kebab-case. Types: `feat`, `fix`, `chore`, `refactor`, `docs`, `test`, `perf`.
- **Messages:** `<type>(<scope>): <subject>`, imperative, lowercase, no trailing period. Scopes: `pointer`, `tablet`, `screens`, `settings`, `app`, `make`, `plans` (or none for repo-wide). The subject ends up in `CHANGELOG.md`.
- **Hooks** (`.githooks/`, installed by `make hooks`): `commit-msg` rejects a subject that breaks these rules and any AI attribution line; `pre-push` runs `make test`, or only `make check-docs` when nothing but Markdown changed.
