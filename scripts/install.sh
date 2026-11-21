#!/bin/bash
# Installs a built WacomDriver.app as "/Applications/Wacom Driver.app", sets it
# to start at login through a launch agent, and switches Wacom's official
# driver off for good. Run by `make install`; undone by `make uninstall`.
#
# Usage: scripts/install.sh <path to the built WacomDriver.app>

set -euo pipefail
cd "$(dirname "$0")/.."

source_app=${1:?usage: scripts/install.sh <path to the built WacomDriver.app>}
[ -d "$source_app" ] || { echo "install: no app at $source_app" >&2; exit 1; }

app="/Applications/Wacom Driver.app"
label=com.carlosroberto.wacom-driver
agent="$HOME/Library/LaunchAgents/$label.plist"
log="$HOME/Library/Logs/WacomDriver.log"
domain="gui/$(id -u)"

# Stop whatever is running: an installed copy and one started by `make run`.
launchctl bootout "$domain/$label" 2>/dev/null || true
pkill -x WacomDriver 2>/dev/null || true
sleep 0.5

rm -rf "$app"
ditto "$source_app" "$app"
echo "Installed $app"

# Wacom's driver would fight ours over the cursor. `disable` survives logins
# and reboots; nothing of Wacom's is uninstalled.
for wacom in com.wacom.wacomtablet Wacom_IOManager com.wacom.DataStoreMgr; do
    launchctl disable "$domain/$wacom"
done
scripts/wacom-stop.sh

# Start at login, and again if it crashes. Quitting from the menu exits
# cleanly, which launchd leaves alone until the next login.
mkdir -p "$(dirname "$agent")" "$(dirname "$log")"
cat > "$agent" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>$label</string>
    <key>ProgramArguments</key>
    <array>
        <string>$app/Contents/MacOS/WacomDriver</string>
    </array>
    <key>AssociatedBundleIdentifiers</key>
    <string>$label</string>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <dict>
        <key>SuccessfulExit</key>
        <false/>
    </dict>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>LimitLoadToSessionType</key>
    <string>Aqua</string>
    <key>StandardErrorPath</key>
    <string>$log</string>
</dict>
</plist>
EOF

# launchd can still be tearing the old job down; give it a moment.
for _ in 1 2 3 4 5; do
    if launchctl bootstrap "$domain" "$agent" 2>/dev/null; then
        started=1
        break
    fi
    sleep 1
done
[ "${started:-0}" = 1 ] || { echo "install: could not start the launch agent ($agent)" >&2; exit 1; }
echo "Started; it will start again at each login. Log: $log"

if codesign -dv "$app" 2>&1 | grep -q 'Signature=adhoc'; then
    echo
    echo "Note: this build is signed ad hoc, so macOS forgets its Accessibility"
    echo "permission at every reinstall. Set SIGN_IDENTITY in Makefile.local"
    echo "(see Makefile.local.example) to keep it."
fi
echo
echo "If the pen does not move the cursor, allow \"Wacom Driver\" under"
echo "System Settings > Privacy & Security > Accessibility (its menu bar icon"
echo "has a shortcut). If it still does not, run: make stop && make start"
