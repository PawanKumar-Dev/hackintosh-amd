#!/bin/bash
W="/Library/Application Support/WLAN"
LOG=/Users/pk/Library/Logs/WlanAC.err.log
LOG2=/Users/pk/Library/Logs/WlanAC.log

echo "=== the app's trail around the join/save attempt ==="
sudo grep -n -i -e 'saveWifiProfile' -e 'storeWiFiProfile' -e 'lock file' -e 'initWifiProfile' \
     -e 'ApplyTheProfile' -e 'setApplyProfileInfo' -e 'ProfilesList' -e 'defaultProfile' \
     -e 'Profile()' -e 'connection item' -e 'mismatch' -e 'supplicant' -e 'Password' \
     "$LOG" 2>/dev/null | tail -45 | sed 's/^/  /'
echo
echo "=== the last 25 raw lines ==="
sudo tail -25 "$LOG" 2>/dev/null | sed 's/^/  /'
echo
echo "=== stdout log ==="
sudo tail -20 "$LOG2" 2>/dev/null | sed 's/^/  [out] /'
echo
echo "=== the store: did the app write it? ==="
sudo ls -l "$W" | sed 's/^/  /'
echo "--- content ---"
sudo plutil -p "$W/ProfilesList.plist" 2>&1 | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/  /'
echo
echo "=== the aux file ==="
sudo plutil -p "$W/com.realtek.utility.wifi/wifiUtility.plist" 2>&1 \
  | sed -E 's/("?[Pp]assword"?[^\n]{0,12}=> *")[^"]*/\1<masked>/' | sed 's/^/  /'
echo
echo "=== /tmp app files ==="
ls -l /tmp/555.plist /tmp/1.plist 2>&1 | sed 's/^/  /'
echo
echo "=== the helper log ==="
sudo tail -12 /var/log/Wlan.SoftwareDaemon.log | sed 's/^/  /'
echo
echo "=== link + processes ==="
ifconfig en1 | grep -E 'inet |status'
ps aux | grep -i -e StatusBarApp -e RtWlanHelper -e wpa_supplicant | grep -v grep | sed 's/^/  /'
echo "TRAIL-DONE"
