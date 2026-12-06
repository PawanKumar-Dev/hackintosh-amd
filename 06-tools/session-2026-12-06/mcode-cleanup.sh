#!/bin/bash
W="/Library/Application Support/WLAN"
echo "== stop our own daemon (properly, with root) =="
sudo launchctl bootout system/com.mcode.wifi 2>&1 | head -2
sudo launchctl disable system/com.mcode.wifi 2>&1 | head -2
pgrep -fl mcode-wifi-daemon || echo "  our daemon is gone"

echo
echo "== kill the OLD app instance (from ~/StatusBarApp) =="
pkill -f "/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp" && echo "  killed" || echo "  none running"
sleep 2

echo
echo "== vendor sockets =="
ls -la /var/tmp/com.realtek.utility.* 2>&1

echo
echo "== WLAN support dir =="
sudo ls -la "$W"

echo
echo "== helper daemon log =="
sudo tail -20 /var/log/Wlan.SoftwareDaemon.log 2>&1

echo
echo "== processes =="
ps aux | grep -i -e StatusBarApp -e RtWlanHelper -e wpa_supplicant | grep -v grep

echo
echo "== the app's own prefs (it should start writing them) =="
ls -la /Users/pk/Library/Preferences | grep -i -e realtek -e StatusBar
sudo ls -la /Library/Preferences | grep -i -e realtek -e StatusBar

echo
echo "== the profile store =="
sudo ls -la "$W"/*.plist 2>&1
echo "--- our own daemon profile (unchanged) ---"
sudo ls -la "/Library/Application Support/mcode-wifi/"

echo
echo "CLEANUP-DONE"
