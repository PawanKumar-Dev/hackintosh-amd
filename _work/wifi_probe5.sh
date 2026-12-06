echo "=== 1. how the binaries spell the RealtekProfiles reference ==="
for b in /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp /Users/pk/StatusBarApp/RtWlanHelper; do
  echo "--- $(basename $b)"
  tr -c '[:print:]' '\n' < "$b" 2>/dev/null | grep -n -i -B3 -A3 'RealtekProfiles' | head -40
done
echo
echo "=== 2. is there a keychain item with service RealtekProfiles? ==="
security find-generic-password -s RealtekProfiles 2>&1 | head -12
echo
echo "=== 3. any keychain item mentioning realtek / the SSID ==="
security dump-keychain 2>/dev/null | grep -i -E 'realtek|Pro 5G|mcode|wpa' | sort -u | head -12
echo
echo "=== 4. any RealtekProfiles file on disk? ==="
find /Users/pk /Library /var/root -iname '*realtek*' -maxdepth 6 2>/dev/null | head -20
echo
echo "=== 5. the wifiUtility.plist the helper references ==="
find /Users/pk /Library -name 'wifiUtility.plist' -maxdepth 6 2>/dev/null -exec ls -la {} \; -exec cat {} \; 2>/dev/null | head -40
echo
echo "=== 6. the user's own kit: what does menu.sh do about wifi? ==="
grep -n -i -E 'wifi|network|keychain|profile|preferred' /Users/pk/mcode-kit/menu.sh 2>/dev/null | head -25
