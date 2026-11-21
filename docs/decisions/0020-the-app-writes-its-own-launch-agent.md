# 0020. The app writes its own launch agent

- Status: accepted
- Date: 2026-11-21

## Context

`make install` wrote the launch agent from a shell script
([0014](0014-a-launch-agent-starts-the-installed-copy-at-login.md)), so
start at login could only be set up from a source checkout: a copy dragged
out of the release disk image did not start at login, and nothing in the
app said whether it would. The owner asked for a switch in the settings.

## Decision

The app writes and removes its own launch agent (`LoginItem.swift`): the
same file as before, `~/Library/LaunchAgents/com.carlosroberto.wacom-driver.plist`,
with the same contents, pointing at the copy that is running. The settings
window has a **Start at login** switch, and `scripts/install.sh` calls the
installed copy with `start-at-login on` instead of writing the file itself.

Only an installed copy may turn it on: one running from a build folder
refuses, since the next build would replace or delete it.

Turning the switch off removes the file. A copy launchd is already running
stays up until the next login.

## Alternatives

- **`SMAppService`**, with the agent's property list inside the app
  bundle: the system's own switch and a row under Login Items. It is a
  second mechanism beside one that works and was checked on the owner's
  Mac, and its behaviour for an app started by hand is less plain.
- **Booting the job out when the switch goes off**: launchd would stop the
  very copy whose switch was clicked.

## Consequences

- A downloaded copy can start at login without the source checkout. It
  still has to stop Wacom's driver some other way
  ([0015](0015-wacom-s-driver-is-disabled-not-uninstalled.md)).
- Turning the switch on in a copy started by hand takes effect at the next
  login; until then that copy is not restarted after a crash.
- macOS shows its "background item added" notice when the file is written.
