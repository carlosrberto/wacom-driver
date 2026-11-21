# 0016. Releases are notarized

- Status: accepted
- Date: 2026-11-20

## Context

A release signed with a Developer ID
([0013](0013-releases-are-signed-with-a-developer-id-that-stays-out-of-the-repository.md))
but not notarized is still blocked on first launch: Gatekeeper's verdict on
the 0.1.0 build was "rejected, Unnotarized Developer ID", and since macOS 15
the only way past it is System Settings → Privacy & Security → Open Anyway.

## Decision

`make dist`, `make dmg` and `make prepare` notarize what they ship when
`NOTARY_PROFILE` is set in `Makefile.local`. `scripts/notarize.sh` submits
the Release build with `xcrun notarytool`, waits for the verdict and
staples the ticket to the app, so the zip and the disk image both carry a
notarized app. The disk image is then signed, notarized and stapled as
well. The profile holds an app-specific password in the keychain and is
made once with `notarytool store-credentials`.

Signed releases are built with `CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO`.

Without `NOTARY_PROFILE` the step is skipped with a note, and a fresh clone
still builds a release.

## Alternatives

- **Shipping signed but not notarized**, with *Open Anyway* instructions:
  what the README said before; a poor first run for a tool that also asks
  for Accessibility.
- **Notarizing only the disk image**: the zip's app would have no ticket.
- **`xcodebuild archive` and `-exportArchive`**: the route Xcode's
  Organizer uses. It leaves `get-task-allow` out by itself, but needs an
  export options file and a second build path beside `scripts/build.sh`.

## Consequences

- A release needs the network and takes a few minutes longer; the first
  submissions from a new account take longer still.
- A plain `xcodebuild build` adds the `get-task-allow` debugging
  entitlement, and the notary service rejects any executable that has it.
  That is what the build setting above turns off. Debug builds keep the
  entitlement.
- `make install` does not notarize: a locally built app is not quarantined.
