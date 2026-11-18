# Plan: signing, install and start at login

Turn the driver from something started by hand in a terminal into an installed app that starts at login, replaces Wacom's driver for good, and can be handed to someone else as a download that opens without warnings.

**Status:** blocked: Apple Developer enrollment. The owner is enrolling in the paid Apple Developer Program; nothing below is built yet.

## Why it waits for a certificate

Posting mouse events needs the Accessibility permission, and macOS ties that grant to the app's code signature ([0001](../decisions/0001-a-user-space-app-not-a-driverkit-extension.md)). The app is signed ad hoc (`CODE_SIGN_IDENTITY: "-"` in `project.yml`), and an ad hoc signature changes with every build, so an installed copy would lose its grant on each reinstall. `make run` avoids this by starting the driver as a child of the terminal, which holds the permission instead.

A certificate gives the app a stable identity. The account will be a paid Apple Developer Program membership, so the app is signed with a **Developer ID Application** certificate throughout: the same identity for the owner's installed copy and for the downloads, which can then be notarized (step 6). A free account's Apple Development certificate would have covered the owner's Mac only.

## Steps

1. **Certificate.** In Xcode → Settings → Accounts, sign in and create a Developer ID Application certificate (Manage Certificates). `security find-identity -v -p codesigning` then lists it.
2. **Signing settings that stay out of the repository.** The identity and team ID belong to one person, and the repository is public. Read them from the gitignored `Makefile.local` (`SIGN_IDENTITY`, `TEAM_ID`), pass them to `xcodebuild` from `scripts/build.sh`, and keep ad hoc signing as the default so a fresh clone still builds. Document both in `Makefile.local.example`.
3. **`make install` and `make uninstall`.** Install builds a release, quits a running copy, and copies it to `/Applications/Wacom Driver.app`. Uninstall removes it, re-enables Wacom's agents (step 5) and leaves the settings file alone. The first launch of the installed copy asks for Accessibility; the menu's *Allow Accessibility Access…* item already leads there.
4. **Start at login.** Either `SMAppService.mainApp`, with a *Start at login* switch in the settings window, or a launch agent in `~/Library/LaunchAgents`. See *Open questions*.
5. **Wacom's driver, permanently.** `scripts/wacom-stop.sh` only lasts for the login session. Add `launchctl disable gui/<uid>/<label>` for `com.wacom.wacomtablet`, `Wacom_IOManager` and `com.wacom.DataStoreMgr`, undone with `launchctl enable`. Wacom's software stays installed: Wacom Center is the only way to update the tablet's firmware. `com.wacom.UpdateHelper` is a system daemon that does not touch the tablet and needs an admin password to stop; leave it.
6. **Notarized releases.** Enable the hardened runtime, notarize and staple the zip and DMG in `make prepare` (`xcrun notarytool`, with its credentials in the keychain, not in the repository), and replace the *Open Anyway* instructions in the README. Check that the hardened runtime leaves reading the tablet and posting events working; neither should need an entitlement.
7. **One copy at a time.** Two running copies post every click twice. On launch, quit if another instance with the same bundle identifier is already running. This matters once a login item and `make run` can both start it.
8. **Docs.** README (*Getting started*, *What it does not do* loses its start-at-login line), `AGENTS.md`, and decision records for the choices in steps 2, 4 and 5.

## Open questions

- **`SMAppService` or a launch agent?** `SMAppService` needs no file of its own and shows up under System Settings → General → Login Items, where it can be switched off. A launch agent can restart the driver if it crashes (`KeepAlive`), which matters for something that replaces the mouse. Leaning towards the launch agent for that reason, installed by `make install`; decide when building step 4.
- **Does a Wacom driver update, or opening Wacom Center, re-enable its agents?** If so, the driver should notice Wacom's processes and say so in its menu, instead of fighting over the cursor.

## Decide later

- The app icon in Apple's layered format (Icon Composer), so macOS 26 stops framing it ([0010](../decisions/0010-the-artwork-is-drawn-in-code.md)).
- Automatic updates for downloaded copies.
- A Homebrew cask.

Delete this plan when all eight steps are done.
