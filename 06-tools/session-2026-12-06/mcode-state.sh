#!/bin/bash
# read-only state dump over SSH
echo "=== when ==="
date
echo
echo "=== files changed in the last 60 min (prefs + app support) ==="
sudo find /Library/Preferences /Users/pk/Library/Preferences "/Library/Application Support" "/Users/pk/Library/Application Support" -mmin -60 -type f 2>/dev/null | head -30
echo
echo "=== realtek / statusbar / wlan preference files ==="
ls /Users/pk/Library/Preferences 2>/dev/null | grep -i -e realtek -e statusbar -e wlan
ls /Library/Preferences 2>/dev/null | grep -i -e realtek -e wlan
echo
echo "=== defaults domains matching realtek ==="
defaults domains | tr ',' '\n' | grep -i -e realtek -e statusbar
echo
echo "=== mcode-wifi dir ==="
ls -la "/Library/Application Support/mcode-wifi/" 2>&1
echo
echo "=== keychain: AirPort password item for our SSID? (no secret printed) ==="
security find-generic-password -a "Pro 5G" -s "AirPort network password" 2>&1 | head -4
echo
echo "=== SystemConfiguration: the 802.11n NIC service ==="
sudo plutil -p /Library/Preferences/SystemConfiguration/preferences.plist 2>&1 | grep -i -e 802.11 -e Realtek -e Pro -e SSID | head -20
echo
echo "=== processes ==="
pgrep -fl -e wpa_supplicant -e StatusBarApp -e mcode-wifi
echo
echo "=== daemon log tail ==="
sudo tail -20 /var/log/mcode-wifi.log
echo
echo "=== launchd service ==="
sudo launchctl print system/com.mcode.wifi 2>&1 | head -25
