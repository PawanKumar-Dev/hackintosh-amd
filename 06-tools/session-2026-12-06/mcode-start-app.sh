#!/bin/bash
W="/Library/Application Support/WLAN"
echo "== stop the ad-hoc instance =="
pkill -f 'Library/Application Support/WLAN/StatusBarApp.app' 2>/dev/null; sleep 2

echo
echo "== start the app through launchd (signature fixed, aux dir present) =="
launchctl bootout gui/501/WlanAC 2>&1 | head -2
launchctl bootstrap gui/501 /Users/pk/Library/LaunchAgents/WlanAC.plist 2>&1 | head -3
sleep 18

echo
echo "=== job state ==="
launchctl print gui/501/WlanAC 2>&1 | grep -E 'state =|runs =|last exit code|pid =' | head -6 | sed 's/^/  /'
ps aux | grep -i StatusBarApp | grep -v grep | sed 's/^/  /'

echo
echo "=== app stdout (the decision trail) ==="
sudo tail -70 /var/log/WlanAC.log 2>&1 | sed 's/^/  /'
echo
echo "=== app stderr ==="
sudo tail -20 /var/log/WlanAC.err.log 2>&1 | sed 's/^/  /'

echo
echo "=== the aux directory now ==="
sudo ls -la "$W/com.realtek.utility.wifi/" 2>&1 | sed 's/^/  /'
sudo ls -la "$W" | sed 's/^/  /'
echo
echo "=== the aux file content (masked) ==="
sudo plutil -p "$W/com.realtek.utility.wifi/wifiUtility.plist" 2>&1 | sed -E 's/("?[Pp]assword"?[^\n]{0,10}=> *")[^"]*/\1<masked>/' | head -50
echo
echo "=== the profile store ==="
sudo plutil -p "$W/ProfilesList.plist" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
