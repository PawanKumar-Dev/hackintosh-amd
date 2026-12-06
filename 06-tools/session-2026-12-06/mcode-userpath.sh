#!/bin/bash
LOG=/Users/pk/Library/Logs/WlanAC.err.log
echo "=== every ProfilesList.plist on the system, with timestamps ==="
sudo find /Users/pk /Library /var/tmp /tmp -name 'ProfilesList.plist' -exec ls -l {} \; 2>/dev/null | sed 's/^/  /'
echo
echo "=== any file the helper/app wrote since 11:00 (realtek-ish) ==="
sudo find /Library /Users/pk /var/tmp -mmin -120 -type f \( -iname '*profile*' -o -iname '*wlan*' -o -iname '*wifi*' -o -iname '*.rtl' \) 2>/dev/null | sed 's/^/  /'
echo
echo "== place the store in the USER paths too =="
STORE="/Library/Application Support/WLAN/ProfilesList.plist"
for d in \
  "/Users/pk/Library/Application Support" \
  "/Users/pk/Library/Application Support/WLAN" \
  "/Users/pk/Library/Application Support/com.realtek.utility.wifi" \
  "/Users/pk/Library/Preferences" \
  "/Users/pk" ; do
  if sudo cp "$STORE" "$d/ProfilesList.plist" 2>/dev/null; then
    sudo chown pk:staff "$d/ProfilesList.plist" 2>/dev/null
    sudo chmod 644 "$d/ProfilesList.plist" 2>/dev/null
    echo "  placed: $d/ProfilesList.plist"
  else
    echo "  skipped: $d"
  fi
done
echo
echo "== restart the app and look for initWifiProfile =="
before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
launchctl kickstart -k gui/501/WlanAC >/dev/null 2>&1
sleep 13
tail -n +$((before + 1)) "$LOG" 2>/dev/null | grep -i -e 'initWifiProfile' -e 'mismatch' -e 'EnableClientUtility' -e 'connection item' -e 'ProfilesList' | sed 's/^/  /'
echo
echo "== and the helper =="
sudo tail -6 /var/log/Wlan.SoftwareDaemon.log | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
echo "USERPATH-TEST-DONE"
