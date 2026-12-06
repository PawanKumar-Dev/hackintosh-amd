SSID="Pro 5G"
echo "=== 1. every user-readable file that mentions the SSID ==="
grep -rl "$SSID" /Users/pk 2>/dev/null | head -20
echo
echo "=== 2. the app's own keychain-related literals ==="
for b in /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp /Users/pk/StatusBarApp/RtWlanHelper; do
  echo "--- $(basename $b)"
  tr -c '[:print:]' '\n' < "$b" 2>/dev/null | grep -i -E '\.keychain|Keychains/|realtek|wifi[a-z]*\.(plist|json)|preferred' | sort -u | head -20
done
echo
echo "=== 3. which keychains does the user search? ==="
security list-keychains -d user 2>&1
echo
echo "=== 4. the login keychain companion dir ==="
ls -la /Users/pk/Library/Keychains/91F6693E-E91D-5940-A367-D048E9D0CE89/ 2>&1
echo
echo "=== 5. is there a keychain item for the SSID? (no -g, so the secret is never printed) ==="
security find-generic-password -s "$SSID" 2>&1 | head -12
echo "--- by account ="
security find-generic-password -a "$SSID" 2>&1 | head -6
echo
echo "=== 6. Apple's remembered-networks list ==="
cat /Library/Preferences/SystemConfiguration/com.apple.airport.preferences.plist 2>&1 | head -30
echo
echo "=== 7. the network service and its state ==="
networksetup -listallnetworkservices 2>&1
networksetup -getinfo "802.11n NIC" 2>&1 | head -8
echo
echo "=== 8. the daemon's own log (does it reconnect each boot?) ==="
tail -20 /var/log/mcode-wifi.log 2>&1
