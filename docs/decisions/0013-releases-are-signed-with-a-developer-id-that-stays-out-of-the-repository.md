# 0013. Releases are signed with a Developer ID that stays out of the repository

- Status: accepted
- Date: 2026-11-20

## Context

Posting mouse events needs the Accessibility permission, which macOS ties
to the app's code signature
([0001](0001-a-user-space-app-not-a-driverkit-extension.md)). An ad hoc
signature changes with every build, so an installed copy would lose its
grant at each reinstall. The owner joined the Apple Developer Program and
has a Developer ID Application certificate. The repository is public, and
the identity and team ID belong to one person.

## Decision

Release builds take their signing from the gitignored `Makefile.local`:
`SIGN_IDENTITY` and `TEAM_ID`. When they are set, `make build-release`
passes them to `xcodebuild` with manual signing, a secure timestamp and the
hardened runtime. When they are not, a release is signed ad hoc and
`make install` says what that costs. `project.yml` keeps
`CODE_SIGN_IDENTITY: "-"`.

Debug builds are always ad hoc. `make run` starts the driver as a child of
the terminal, which holds the permission.

## Alternatives

- **The identity in `project.yml`**: a clone would fail to build without
  the owner's private key.
- **An Apple Development certificate**: enough for one Mac, but it cannot
  be notarized, so downloads would still be blocked.
- **A self-signed certificate**: a stable identity for free, considered
  before the membership existed; of no use to anyone downloading the app.

## Consequences

- The Accessibility grant survives reinstalls of a signed build.
- The first signed build on a Mac asks to use the key; *Always Allow*
  stops it asking again.
- A signing attempt that is interrupted can leave a `.cstemp` file in the
  built app, after which signing fails with "invalid or unsupported format
  for signature". Deleting the Release product, or `make clean`, clears it.
- The hardened runtime is on because notarization requires it. Reading the
  tablet and posting events are not expected to need an entitlement under
  it; the plan has that check.
- Releases are not notarized yet; see the
  [plan](../plans/signing-and-install.md).
