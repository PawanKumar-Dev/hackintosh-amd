echo "=== 1. does ProfilesList.plist exist anywhere? ==="
find / -name 'ProfilesList.plist' -maxdepth 8 2>/dev/null | head -5
echo "(end of search)"
echo
echo "=== 2. the daemon's history: has the link ever been flaky? ==="
echo "--- connect attempts ---"
grep -c 'connecting on' /var/log/mcode-wifi.log 2>/dev/null | sed 's/^/  total connects: /'
grep -n 'connecting on\|dhcp requested' /var/log/mcode-wifi.log 2>/dev/null | tail -12
echo
echo "=== 3. any errors in the daemon log? ==="
grep -n -i -E 'fail|error|denied|timeout|no such|wrong|invalid' /var/log/mcode-wifi.log 2>/dev/null | tail -12
echo
echo "=== 4. did the profile ever get rewritten (mtime)? ==="
stat -f '%Sm %Sp %Su:%Sg %N' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
echo
echo "=== 5. does the log show the association succeeding? ==="
grep -n -E 'CTRL-EVENT-EAP-SUCCESS|wpa_supplicant: CTRL-EVENT-CONNECTED|associated|SSID' /var/log/mcode-wifi.log 2>/dev/null | tail -8
