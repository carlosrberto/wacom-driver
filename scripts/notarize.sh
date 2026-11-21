#!/bin/bash
# Sends a signed app or disk image to Apple's notary service, waits for the
# verdict and staples the ticket to it, so it opens on another Mac without a
# warning, also when that Mac is offline. Run by `make dist`, `make dmg` and
# `make prepare` when NOTARY_PROFILE is set in Makefile.local.
#
# Usage: scripts/notarize.sh <WacomDriver.app | file.dmg> <notarytool keychain profile>
#
# The profile is made once with:
#   xcrun notarytool store-credentials <profile> --apple-id <email> --team-id <team>

set -euo pipefail

target=${1:?usage: scripts/notarize.sh <app or dmg> <notarytool keychain profile>}
profile=${2:?usage: scripts/notarize.sh <app or dmg> <notarytool keychain profile>}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

case "$target" in
    *.app)
        # The service takes archives, not folders. The ticket is stapled to
        # the app itself afterwards.
        upload="$work/$(basename "${target%.app}").zip"
        ditto -c -k --keepParent "$target" "$upload"
        ;;
    *.dmg) upload=$target ;;
    *) echo "notarize: expected an .app or a .dmg, got $target" >&2; exit 1 ;;
esac

echo "Notarizing $(basename "$target") (this takes a few minutes; longer for a new account)…"
if ! xcrun notarytool submit "$upload" --keychain-profile "$profile" --wait > "$work/result" 2>&1; then
    cat "$work/result" >&2
    exit 1
fi
id=$(sed -n 's/^ *id: //p' "$work/result" | head -n 1)
status=$(sed -n 's/^ *status: //p' "$work/result" | tail -n 1)
if [ "$status" != "Accepted" ]; then
    echo "notarize: Apple's verdict is \"${status:-unknown}\", not Accepted. Its findings:" >&2
    xcrun notarytool log "$id" --keychain-profile "$profile" >&2 || cat "$work/result" >&2
    exit 1
fi

xcrun stapler staple -q "$target"
echo "Notarized and stapled: $(basename "$target") (submission $id)"
