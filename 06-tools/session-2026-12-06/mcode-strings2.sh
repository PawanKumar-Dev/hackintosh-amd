#!/bin/bash
H=/Users/pk/StatusBarApp/RtWlanHelper
A=/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp
echo "=== helper: every string with a path or a profile keyword (numbered) ==="
strings -a "$H" 2>/dev/null | grep -n -i -e 'Application Support' -e 'profile1x' -e 'ProfilesList' -e 'wifiUtility' -e 'WLAN/' -e '/WLAN' | head -40
echo
echo "=== helper: strings around the base-dir variable ==="
strings -a "$H" 2>/dev/null | grep -n -i -e '^%s' -e 'dirname' -e 'Bundle' -e 'Contents' | head -30
echo
echo "=== app: how it finds the helper ==="
strings -a "$A" 2>/dev/null | grep -n -i -e 'RtWlanHelper' -e 'Application Support/WLAN' -e 'kextload' -e 'CmdTask' | head -30
echo
echo "=== what is in /Library/Application Support/WLAN right now ==="
sudo ls -la "/Library/Application Support/WLAN" 2>&1
echo
echo "=== any ProfilesList.plist / wifiUtility.plist on the system ==="
sudo find /Library /Users/pk -name 'ProfilesList.plist' -o -name 'wifiUtility.plist' -o -name 'profile1x.rtl' 2>/dev/null
echo
echo "=== the vendor archive on the Lenovo expects this layout; check the app bundle id + helper mode ==="
plutil -p /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Info.plist 2>/dev/null | grep -i -e CFBundleIdentifier -e CFBundleExecutable -e LSUIElement
echo
echo "=== does the helper need the app at that path? test: what it prints with no args ==="
sudo /Users/pk/StatusBarApp/RtWlanHelper 2>&1 | head -10
echo
echo "=== the app's own idea of the install path (Resources) ==="
ls /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/
ls /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Resources/ | grep -i -e uninstall -e command -e readme
