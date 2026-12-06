G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== 1. the app's saved-profile storage (must now exist) ==="
for p in "/Users/pk/Library/Keychains/RealtekProfiles/ProfilesList.plist" "/Library/Keychains/RealtekProfiles/ProfilesList.plist" "/Users/pk/Library/Application Support/RealtekProfiles/ProfilesList.plist" "/Library/Application Support/RealtekProfiles/ProfilesList.plist"; do
  [ -f "$p" ] && { echo "  FOUND: $p"; ls -l "$p"; }
done
find / -name 'ProfilesList.plist' -maxdepth 8 2>/dev/null | head -5 | sed 's/^/  found: /'
echo
echo "=== 2. keychain items for the SSID / RealtekProfiles ==="
security find-generic-password -s "Pro 5G" 2>&1 | head -10
security find-generic-password -s "RealtekProfiles" 2>&1 | head -10
echo
echo "=== 3. the wpa_supplicant profile the daemon uses ==="
stat -f '  %Sm %Sp %Su:%Sg %N' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
echo
echo "=== 4. link state ==="
ifconfig en1 2>/dev/null | grep -E 'inet |status' | sed 's/^/  /'
networksetup -getinfo "802.11n NIC" 2>&1 | head -3 | sed 's/^/  /'
echo
echo "=== 5. the daemon's recent log ==="
tail -8 /var/log/mcode-wifi.log 2>&1 | sed 's/^/  /'
echo
echo "=== 6. is the app running? ==="
pgrep -fl StatusBarApp 2>&1 | sed 's/^/  /'
pgrep -fl wpa_supplicant 2>&1 | sed 's/^/  /'
