#!/bin/bash
W="/Library/Application Support/WLAN"
echo "=== the app's own defaults (domain com.realtek.utility.statusbar) ==="
defaults read com.realtek.utility.statusbar 2>&1 | sed -E 's/("(password|Password|psk|PSK|Key)"[^=]*=> *")[^"]*(")/\1<masked>\3/g' | head -40
echo
echo "=== the defaults file on disk ==="
ls -la /Users/pk/Library/Preferences/ | grep -i -e realtek -e StatusBar
for f in /Users/pk/Library/Preferences/com.realtek.utility.statusbar.plist; do
  [ -f "$f" ] && plutil -p "$f" | sed -E 's/("(password|Password|psk|PSK|Key)"[^=]*=> *")[^"]*(")/\1<masked>\3/g' | head -40
done
echo
echo "=== the store: did the app rewrite ProfilesList.plist? ==="
sudo ls -la "$W"
echo
echo "=== app log trail in the unified log (last 15 min) ==="
log show --last 15m --style compact 2>/dev/null | grep -i -e statusbar -e ApplyProfile -e CYC -e Profiles -e WifiProfile -e wpa | tail -45
echo
echo "=== helper daemon log (last 40) ==="
sudo tail -40 /var/log/Wlan.SoftwareDaemon.log 2>&1
