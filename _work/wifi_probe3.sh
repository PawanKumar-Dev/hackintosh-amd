echo "=== 1. the daemon script (secrets redacted) ==="
sed -E 's/^([ \t]*(psk|pre-shared-key|password|passphrase)[ \t]*[=:][ \t]*).*/\1<REDACTED>/I' /Users/pk/mcode-wifi-daemon.sh 2>&1 | head -60
echo
echo "=== 2. the daemon's error log ==="
ls -l /var/log/mcode-wifi.err 2>&1
tail -40 /var/log/mcode-wifi.err 2>&1
echo
echo "=== 3. keychains present ==="
ls -la /Users/pk/Library/Keychains/ 2>&1
ls -la /Library/Keychains/ 2>&1
echo
echo "=== 4. what the app's keychain holds (names only, no secrets) ==="
for kc in /Users/pk/Library/Keychains/*.keychain* /Library/Keychains/*.keychain*; do
  [ -f "$kc" ] || continue
  n=$(security list-keychains -d user 2>/dev/null | grep -c "$(basename "$kc")")
  echo "--- $kc (in the user search list: $n)"
  security dump-keychain "$kc" 2>/dev/null | grep -E '"svce"|"acct"|"labl"' | sort -u | head -12
done
echo
echo "=== 5. the app's preferred networks / settings ==="
defaults read com.mcode.wifi 2>&1 | head -20
defaults read StatusBarApp 2>&1 | head -20
defaults read com.StatusBarApp 2>&1 | head -20
echo
echo "=== 6. the StatusBarApp log (if any) ==="
ls -la ~/Library/Logs/ 2>/dev/null | head -12
log show --last 3h --style compact --predicate 'process CONTAINS[c] "StatusBar" OR eventMessage CONTAINS[c] "wpa_supplicant" OR eventMessage CONTAINS[c] "profile1x"' 2>/dev/null | head -25
