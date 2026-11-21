#!/bin/bash
# Reverses scripts/install.sh: removes the installed app and its launch agent
# and switches Wacom's official driver back on. Settings and the log are kept.
# Run by `make uninstall`.

set -uo pipefail
cd "$(dirname "$0")/.." || exit 1

app="/Applications/Wacom Driver.app"
label=com.carlosroberto.wacom-driver
agent="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"

launchctl bootout "$domain/$label" 2>/dev/null || true
pkill -x WacomDriver 2>/dev/null || true
rm -f "$agent"
rm -rf "$app"
echo "Removed $app and its launch agent"

for wacom in com.wacom.wacomtablet Wacom_IOManager com.wacom.DataStoreMgr; do
    launchctl enable "$domain/$wacom"
done
if [ -e /Library/LaunchAgents/com.wacom.wacomtablet.plist ]; then
    scripts/wacom-start.sh
    echo "Wacom's driver is enabled again"
else
    echo "Wacom's driver is not installed; nothing to switch back on"
fi
echo "Kept: ~/Library/Application Support/WacomDriver (settings) and ~/Library/Logs/WacomDriver.log"
