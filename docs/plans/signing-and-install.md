# Plan: signing, install and start at login

Turn the driver from something started by hand in a terminal into an installed app that starts at login, replaces Wacom's driver for good, and can be handed to someone else as a download that opens without warnings.

**Status:** in progress. Signing, `make install`, the launch agent, disabling Wacom's driver and the one-copy guard are built ([0013](../decisions/0013-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md), [0014](../decisions/0014-a-launch-agent-starts-the-installed-copy-at-login.md), [0015](../decisions/0015-wacom-s-driver-is-disabled-not-uninstalled.md)). The items below are left.

## Left to do

- [x] **Run `make install` on the owner's Mac** (2026-11-20): the signed copy runs from `/Applications` under its launch agent, the pen works under the hardened runtime, the Accessibility grant took effect without a restart, and Wacom's three agents show as disabled with none of its processes running.
- [ ] **Live with it.** Still to see: the driver is back after a logout and after a reboot, with Wacom's processes absent; `kill -9` on it brings it back within about ten seconds; Quit from the menu does not; a reinstall keeps the Accessibility grant.
- [x] **Notarized releases** (2026-11-20): built into `make dist`, `make dmg` and `make prepare` ([0016](../decisions/0016-releases-are-notarized.md)).
- [ ] **Does a Wacom update, or opening Wacom Center, enable its agents again?** Not observed yet.

## Why it needed a certificate

Posting mouse events needs the Accessibility permission, and macOS ties that grant to the app's code signature ([0001](../decisions/0001-a-user-space-app-not-a-driverkit-extension.md)). The app is signed ad hoc (`CODE_SIGN_IDENTITY: "-"` in `project.yml`), and an ad hoc signature changes with every build, so an installed copy would lose its grant on each reinstall. `make run` avoids this by starting the driver as a child of the terminal, which holds the permission instead.

A certificate gives the app a stable identity. The account will be a paid Apple Developer Program membership, so the app is signed with a **Developer ID Application** certificate throughout: the same identity for the owner's installed copy and for the downloads, which can then be notarized (step 6). A free account's Apple Development certificate would have covered the owner's Mac only.

## Steps

All eight steps are done; they stay here as the description of what was built until the plan is deleted.

1. **Certificate.** In Xcode → Settings → Accounts, sign in and create a Developer ID Application certificate (Manage Certificates). `security find-identity -v -p codesigning` then lists it.
2. **Signing settings that stay out of the repository.** The identity and team ID belong to one person, and the repository is public. Read them from the gitignored `Makefile.local` (`SIGN_IDENTITY`, `TEAM_ID`), pass them to `xcodebuild` from `scripts/build.sh`, and keep ad hoc signing as the default so a fresh clone still builds. Document both in `Makefile.local.example`.
3. **`make install` and `make uninstall`.** Install builds a release, quits a running copy, and copies it to `/Applications/Wacom Driver.app`. Uninstall removes it, re-enables Wacom's agents (step 5) and leaves the settings file alone. The first launch of the installed copy asks for Accessibility; the menu's *Allow Accessibility Access…* item already leads there.
4. **Start at login.** A launch agent in `~/Library/LaunchAgents`, written by `make install` ([0014](../decisions/0014-a-launch-agent-starts-the-installed-copy-at-login.md)).
5. **Wacom's driver, permanently.** `scripts/wacom-stop.sh` only lasts for the login session. Add `launchctl disable gui/<uid>/<label>` for `com.wacom.wacomtablet`, `Wacom_IOManager` and `com.wacom.DataStoreMgr`, undone with `launchctl enable`. Wacom's software stays installed: Wacom Center is the only way to update the tablet's firmware. `com.wacom.UpdateHelper` is a system daemon that does not touch the tablet and needs an admin password to stop; leave it.
6. **Notarized releases.** Enable the hardened runtime, notarize and staple the zip and DMG in `make prepare` (`xcrun notarytool`, with its credentials in the keychain, not in the repository), and replace the *Open Anyway* instructions in the README. Check that the hardened runtime leaves reading the tablet and posting events working; neither should need an entitlement.
7. **One copy at a time.** Two running copies post every click twice. On launch, quit if another instance with the same bundle identifier is already running. This matters once a login item and `make run` can both start it.
8. **Docs.** README (*Getting started*, *What it does not do* loses its start-at-login line), `AGENTS.md`, and decision records for the choices in steps 2, 4 and 5.

## Decide later

- The app icon in Apple's layered format (Icon Composer), so macOS 26 stops framing it ([0010](../decisions/0010-the-artwork-is-drawn-in-code.md)).
- Automatic updates for downloaded copies.
- A Homebrew cask.

Delete this plan when the *Left to do* list is done.
