#!/bin/sh
# Stops Wacom's official driver for the current login session.
# Nothing is uninstalled: it comes back on the next login, or with wacom-start.sh.
domain="gui/$(id -u)"
for label in com.wacom.wacomtablet Wacom_IOManager com.wacom.DataStoreMgr; do
    launchctl bootout "$domain/$label" 2>/dev/null && echo "stopped $label"
done
# Helper apps the driver spawned outside launchd's control.
pkill -x 'WacomTabletDriver|WacomTouchDriver|UpgradeHelper' 2>/dev/null
sleep 1
if pgrep -fl 'TabletDriver|WacomTouchDriver|Wacom_IOManager'; then
    echo "some Wacom processes are still running (listed above)"
else
    echo "Wacom driver is stopped"
fi
