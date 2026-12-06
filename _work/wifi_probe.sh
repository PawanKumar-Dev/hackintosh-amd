echo "=== 1. the mcode-wifi profile (password redacted) ==="
ls -la "/Library/Application Support/mcode-wifi/" 2>&1
echo "--- profile content, secrets redacted ---"
sed -E 's/^([ \t]*(psk|pre-shared-key|password|passphrase)[ \t]*=).*/\1<REDACTED>/I' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
echo
echo "=== 2. who owns it / can macOS read it? ==="
stat -f '%Sp %Su:%Sg %N' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
stat -f '%Sp %Su:%Sg %N' "/Library/Application Support/mcode-wifi" 2>&1
echo
echo "=== 3. the SSID in use ==="
SSID=$(grep -m1 -E '^[[:space:]]*ssid=' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>/dev/null | sed -E 's/^[[:space:]]*ssid=//')
echo "SSID = [$SSID]"
echo
echo "=== 4. keychain: is the password stored there? ==="
networksetup -listpreferredwirelessnetworks en1 2>&1
echo "--- generic password items matching the SSID ---"
security find-generic-password -s "$SSID" 2>&1 | head -12
echo
echo "=== 5. the app's own state ==="
ls -la ~/Library/Preferences/ 2>/dev/null | grep -i -E 'statusbar|wifi|mcode|rtl' || echo "(no matching prefs)"
ls -la ~/Library/'Application Support'/ 2>/dev/null | grep -i -E 'statusbar|wifi|mcode' || echo "(no matching app support)"
ls -la ~/StatusBarApp/ 2>&1
echo
echo "=== 6. how is it started at login? ==="
ls -la ~/Library/LaunchAgents/ 2>&1
osascript -e 'tell application "System Events" to get the name of every login item' 2>&1
echo
echo "=== 7. the wpa_supplicant process and its arguments ==="
pgrep -fl wpa_supplicant 2>&1
echo
echo "=== 8. the interface state ==="
ifconfig en1 2>&1 | head -8
networksetup -getairportpower en1 2>&1
echo
echo "=== 9. does the profile hold a PSK at all? ==="
grep -c -i -E '^[[:space:]]*psk=' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1 | sed 's/^/  psk lines: /'
grep -o -E '^[[:space:]]*[a-z_]+=' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1 | tr -d ' =' | tr '\n' ' '
echo
