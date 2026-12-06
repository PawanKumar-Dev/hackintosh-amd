#!/bin/bash
H=/Users/pk/StatusBarApp/RtWlanHelper
A=/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp
echo "=== helper: path-ish strings ==="
strings -a "$H" 2>/dev/null | grep -i -e 'Application Support' -e 'profile1x' -e 'ProfilesList' -e 'wifiUtility' -e 'WLAN' | head -30
echo
echo "=== helper: %s-relative strings ==="
strings -a "$H" 2>/dev/null | grep -n '%s' | head -25
echo
echo "=== app: helper invocation strings ==="
strings -a "$A" 2>/dev/null | grep -i -e 'RtWlanHelper' -e 'kextload' -e 'CmdTask' -e 'Application Support/WLAN' | head -25
echo
echo "=== /Library/Application Support/WLAN ==="
sudo ls -la "/Library/Application Support/WLAN" 2>&1 | head -10
echo
echo "=== the three store files, targeted search ==="
for n in ProfilesList.plist wifiUtility.plist profile1x.rtl; do
  echo "-- $n"
  sudo find /Library/Application\ Support /Library/Preferences /Users/pk/Library /Users/pk/StatusBarApp -maxdepth 4 -name "$n" 2>/dev/null
done
echo
echo "=== stray helper processes from the aborted run ==="
ps aux | grep -i rtWlanHelper | grep -v grep
pkill -f RtWlanHelper 2>/dev/null && echo "  (killed any stray helper)"
echo
echo "=== app bundle id / LSUIElement ==="
plutil -p /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Info.plist 2>/dev/null | grep -i -e CFBundleIdentifier -e LSUIElement -e CFBundleShortVersion
