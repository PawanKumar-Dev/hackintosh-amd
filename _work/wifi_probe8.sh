for b in /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp /Users/pk/StatusBarApp/RtWlanHelper; do
  echo "############ $(basename $b) ############"
  tr -c '[:print:]' '\n' < "$b" 2>/dev/null | grep -n -i -E 'psk|passphrase|passwd|password|ssid|ProfilesList|RealtekProfiles|wpa_|key_index|security|wifiUtility|profilesState|initWifiProfile|CurrentDefaultProfile' | head -45
done
echo
echo "############ plist key names used by the app ############"
for b in /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp /Users/pk/StatusBarApp/RtWlanHelper; do
  echo "--- $(basename $b): short lowercase tokens that look like plist keys"
  tr -c '[:print:]' '\n' < "$b" 2>/dev/null | grep -E '^[a-z][a-zA-Z_]{2,20}$' | sort -u | grep -i -E 'ssid|psk|pass|key|profile|secur|auth|enc|wifi|net|sig' | head -25
done
