#!/bin/bash
# no-sudo state probe
echo "=== processes (app / supplicant / daemon) ==="
ps aux | grep -i -e statusbar -e wpa_supplicant -e mcode-wifi | grep -v grep
echo
echo "=== login items ==="
osascript -e 'tell application "System Events" to get the name of every login item' 2>&1
echo
echo "=== ~/Library/Preferences listing ==="
ls ~/Library/Preferences 2>/dev/null | head -40
echo
echo "=== files changed in the last 90 min under ~/Library ==="
find ~/Library -mmin -90 -type f 2>/dev/null | head -30
echo
echo "=== files changed in the last 90 min under /Library/Application Support ==="
find "/Library/Application Support" -mmin -90 -type f 2>/dev/null | head -20
echo
echo "=== defaults domains matching realtek/statusbar ==="
defaults domains 2>/dev/null | tr ',' '\n' | grep -i -e realtek -e statusbar
echo
echo "=== the app's own preference domain ==="
defaults read com.realtek.utility.statusbar 2>&1 | head -50
echo
echo "=== system-wide realtek / wlan prefs ==="
ls /Library/Preferences 2>/dev/null | grep -i -e realtek -e wlan
echo
echo "=== the profile the daemon uses (masked) ==="
sed 's/\(psk=.*\)/psk=<masked>/' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
echo
echo "=== the StatusBarApp bundle contents ==="
ls /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Resources 2>/dev/null | head -20
ls /Users/pk/StatusBarApp 2>/dev/null
echo
echo "=== helper ==="
ls -la /Users/pk/StatusBarApp/RtWlanHelper 2>/dev/null
file /Users/pk/StatusBarApp/RtWlanHelper 2>/dev/null
