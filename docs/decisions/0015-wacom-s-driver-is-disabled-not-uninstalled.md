# 0015. Wacom's driver is disabled, not uninstalled

- Status: accepted
- Date: 2026-11-20

## Context

Wacom's driver and this one cannot run together: both would move the
cursor. `scripts/wacom-stop.sh` stops Wacom's three launch agents, but only
for the login session; they return at the next login.

## Decision

`make install` runs `launchctl disable` for `com.wacom.wacomtablet`,
`Wacom_IOManager` and `com.wacom.DataStoreMgr` in the user's session, which
survives logins and reboots, and then stops them. `make uninstall` enables
and starts them again. Wacom's software is left installed.

## Alternatives

- **Uninstalling Wacom's driver**: Wacom Center is the only way to update
  the tablet's firmware, and going back would mean a download and a
  reinstall.
- **Stopping it at each login from our launch agent**: a race at every
  login, with Wacom's driver running for a moment each time.
- **Also stopping `com.wacom.UpdateHelper`**: a system daemon that does not
  touch the tablet and needs an admin password to stop.

## Consequences

- Going back to Wacom's driver is one command, `make uninstall`.
- `make wacom-start` cannot start Wacom's driver while it is disabled.
- A Wacom update, or opening Wacom Center, may enable the agents again;
  this has not been observed yet. Running `make install` again disables
  them.
