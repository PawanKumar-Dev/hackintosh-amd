#!/bin/bash
W="/Library/Application Support/WLAN"
echo "=== the nested WLAN dir ==="
sudo ls -laR "$W/WLAN" 2>&1 | head -60
echo
echo "=== everything under the support dir, recursive ==="
sudo find "$W" -maxdepth 4 -exec ls -ld {} \; 2>/dev/null | head -40
echo
echo "=== files changed in the last 25 min anywhere under the support dir ==="
sudo find "$W" -mmin -25 -type f 2>/dev/null | head -30
echo
echo "=== the same under /Library/Application Support (top level) ==="
sudo find "/Library/Application Support" -maxdepth 2 -mmin -25 2>/dev/null | head -20
echo
echo "=== the app's own NSUserDefaults-ish files for the user ==="
sudo find /Users/pk -maxdepth 4 -name '*.plist' -mmin -60 2>/dev/null | head -20
echo
echo "=== is the helper talking to the app right now? (socket peers) ==="
sudo lsof -U 2>/dev/null | grep -i realtek | head -10
echo
echo "=== the helper log since the reboot ==="
sudo tail -25 /var/log/Wlan.SoftwareDaemon.log
