G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== 1. the app's profile storage (did it appear?) ==="
for p in "/Users/pk/Library/Keychains/RealtekProfiles/ProfilesList.plist" \
         "/Library/Keychains/RealtekProfiles/ProfilesList.plist" \
         "/Users/pk/Library/Application Support/RealtekProfiles/ProfilesList.plist" \
         "/Library/Application Support/RealtekProfiles/ProfilesList.plist" \
         "/Users/pk/Library/Application Support/RealtekProfiles/wifiUtility.plist" \
         "/Library/Application Support/RealtekProfiles/wifiUtility.plist" \
         "/Users/pk/Library/Preferences/RealtekProfiles.plist"; do
  [ -f "$p" ] && { echo "  FOUND: $p"; stat -f '    %Sp %Su:%Sg %z bytes  %Sm' "$p"; }
done
echo
echo "=== 2. a bounded search for ProfilesList.plist / wifiUtility.plist ==="
for d in /Users/pk /Library /Users/Shared /var/db /private/var/db; do
  find "$d" -maxdepth 5 \( -name 'ProfilesList.plist' -o -name 'wifiUtility.plist' -o -name '*RealtekProfiles*' \) 2>/dev/null | head -5
done
echo
echo "=== 3. keychain items for the SSID ==="
security find-generic-password -s "Pro 5G" 2>&1 | head -8
security find-generic-password -s "RealtekProfiles" 2>&1 | head -8
echo
echo "=== 4. is the helper being installed right now? ==="
ls -la /Library/LaunchDaemons/ 2>/dev/null | grep -i -E 'realtek|mcode'
ls -la /Library/PrivilegedHelperTools/ 2>/dev/null | head -5
ls -la /var/tmp/com.realtek.utility.* 2>/dev/null
echo
echo "=== 5. link state right now ==="
ifconfig en1 2>/dev/null | grep -E 'inet |status' | sed 's/^/  /'
echo
echo "=== 6. the wpa profile (mtime tells us if the app rewrote it) ==="
stat -f '  %Sm %Sp %Su:%Sg %N' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
echo "DONE"
