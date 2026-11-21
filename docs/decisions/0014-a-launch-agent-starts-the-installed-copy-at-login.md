# 0014. A launch agent starts the installed copy at login

- Status: accepted
- Date: 2026-11-20

## Context

The driver replaces the mouse, so it has to be running after every login
without anyone starting it, and it has to come back if it crashes. Until
now it was started by hand with `make run`.

## Decision

`make install` copies the release build to `/Applications/Wacom Driver.app`
and writes a launch agent,
`~/Library/LaunchAgents/com.carlosroberto.wacom-driver.plist`, that runs
the app's executable at login (`RunAtLoad`) and again whenever it exits
with an error (`KeepAlive` with `SuccessfulExit` false). Its log goes to
`~/Library/Logs/WacomDriver.log`. `make uninstall` removes both.

Quitting from the menu is a clean exit, which launchd leaves alone until
the next login or `make start`.

A copy that finds another one running exits cleanly at once, so two never
post events together. `make run` stops the installed copy first and starts
it again when the development copy exits.

## Alternatives

- **`SMAppService.mainApp`**, with a switch in the settings window: no file
  to install and a row under Login Items, but nothing restarts the driver
  after a crash.
- **A login item added by hand in System Settings**: the same gap.

## Consequences

- The app shows under System Settings → General → Login Items as a
  background item, where it can be switched off.
- Start at login is set up by `make install`, not from inside the app, so
  a copy dragged out of the DMG does not start at login by itself.
- A crash loop is limited by launchd's own throttle, one start every ten
  seconds.
