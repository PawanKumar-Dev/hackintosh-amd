#!/bin/bash
APP=$(pgrep -f 'Library/Application Support/WLAN/StatusBarApp.app' | head -1)
echo "app pid: $APP"
echo
echo "=== files the app has open (looking for its plist / aux data) ==="
sudo lsof -p "$APP" 2>/dev/null | grep -i -e plist -e wlan -e wifi -e rtl -e socket | head -30
echo
echo "=== every path the app binary mentions ==="
strings -a "/Library/Application Support/WLAN/StatusBarApp.app/Contents/MacOS/StatusBarApp" 2>/dev/null \
  | grep -E '^/|Application Support|/tmp/' | sort -u | head -40
echo
echo "=== helper: same ==="
sudo strings -a "/Library/Application Support/WLAN/RtWlanHelper" 2>/dev/null \
  | grep -E '^/|Application Support' | sort -u | head -40
echo
echo "=== what is in the WLAN dir right now (and the aux candidates) ==="
sudo ls -la "/Library/Application Support/WLAN/"
sudo ls -la "/Library/Application Support/" | grep -i -e wlan -e realtek -e wifi
echo
echo "=== the app's file descriptors that are regular files ==="
sudo lsof -p "$APP" 2>/dev/null | awk '$5=="REG"{print $NF}' | sort -u | head -30
