echo "=== 1. the privileged wifi daemon ==="
cat /Library/LaunchDaemons/com.mcode.wifi.plist 2>&1
echo
echo "=== 2. is it running / loaded? ==="
launchctl list 2>/dev/null | grep -i -E 'mcode|wifi' || echo "(not in launchctl list)"
echo
echo "=== 3. the credentials file on the stick (password redacted) ==="
sed -E 's/^([ \t]*(pass|pwd|key|secret|psk)[ \t]*[=:]).*/\1 <REDACTED>/I' "/Volumes/MACOS-SETUP/wifi-connect.txt" 2>&1
echo
echo "=== 4. the SSID, and whether the keychain has it ==="
SSID=$(grep -m1 -i -E '^(ssid|network|name)[ \t]*[=:]' "/Volumes/MACOS-SETUP/wifi-connect.txt" 2>/dev/null | sed -E 's/^[ \t]*(ssid|network|name)[ \t]*[=:][ \t]*//')
echo "  SSID = [$SSID]"
echo "  --- keychain item for that SSID ---"
security find-generic-password -s "$SSID" 2>&1 | head -14
echo "  --- any wifi-ish keychain items (names only) ---"
security dump-keychain 2>/dev/null | grep -A2 '"svce"' | grep -i -E 'airport|wifi|network' | head -10
echo
echo "=== 5. macOS preferred networks / airport prefs ==="
ls -la /Library/Preferences/SystemConfiguration/ 2>&1 | head -8
defaults read /Library/Preferences/SystemConfiguration/preferences.plist 2>/dev/null | grep -i -A6 -E 'PreferredNetworks|80211n NIC' | head -30
echo
echo "=== 6. strings in the app and the helper (password handling) ==="
for b in ~/StatusBarApp/RtWlanHelper ~/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp; do
  echo "--- $b"
  tr -c '[:print:]' '\n' < "$b" 2>/dev/null | grep -i -E 'keychain|mcode-wifi|profile1x|preferred|forget|remember|SecItem|GenericPassword|authorization|security ' | sort -u | head -18
done
