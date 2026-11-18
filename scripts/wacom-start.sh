#!/bin/sh
# Starts Wacom's official driver again after wacom-stop.sh.
domain="gui/$(id -u)"
for name in DataStoreMgr IOManager wacomtablet; do
    launchctl bootstrap "$domain" "/Library/LaunchAgents/com.wacom.$name.plist" && echo "started $name"
done
