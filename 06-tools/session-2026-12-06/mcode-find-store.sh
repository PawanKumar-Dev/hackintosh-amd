#!/bin/bash
W="/Library/Application Support/WLAN"
AUX="$W/com.realtek.utility.wifi"
echo "=== the aux dir the app writes into ==="
sudo ls -la "$AUX" | sed 's/^/  /'
echo
echo "=== every file it contains (masked) ==="
for f in "$AUX"/*; do
  [ -f "$f" ] || continue
  echo "--- $f"
  sudo plutil -p "$f" 2>/dev/null | sed -E 's/("?[Pp]assword"?[^\n]{0,12}=> *")[^"]*/\1<masked>/' | sed 's/^/    /' | head -30
  [ -f "$f" ] && sudo file -b "$f" | sed 's/^/    type: /'
done
echo
echo "=== the whole support dir, recursive, newest first ==="
sudo find "$W" -type f -exec ls -lt {} \; 2>/dev/null | head -25 | sed 's/^/  /'
echo
echo "=== the profile table the app just wrote (if any) ==="
sudo find "$W" -name '*.plist' -mmin -15 2>/dev/null | sed 's/^/  changed: /'
echo
echo "=== helper log (new) ==="
sudo tail -12 /var/log/Wlan.SoftwareDaemon.log | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
echo "FIND-DONE"
