#!/bin/bash
# Put the profile store in every plausible location the helper could use,
# restart the helper, and see which one it picks up ("initWifiProfile:[VALID]").
W="/Library/Application Support/WLAN"
STORE="$W/ProfilesList.plist"
LOG=/var/log/Wlan.SoftwareDaemon.log

echo "== place the store in every candidate path =="
for d in \
  "/Library/Application Support" \
  "/Library/Application Support/WLAN" \
  "/Library/Application Support/WLAN/com.realtek.utility.wifi" \
  "/Library/Application Support/WLAN/StatusBarApp.app/Contents/MacOS" \
  "/Library/Application Support/WLAN/StatusBarApp.app/Contents/Resources" \
  "/Library/Application Support/WLAN/StatusBarApp.app/Contents" \
  "/var/tmp" \
  "/Library/Preferences" ; do
  if sudo cp "$STORE" "$d/ProfilesList.plist" 2>/dev/null; then
    sudo chown root:wheel "$d/ProfilesList.plist" 2>/dev/null
    sudo chmod 644 "$d/ProfilesList.plist" 2>/dev/null
    echo "  placed: $d/ProfilesList.plist"
  else
    echo "  skipped: $d"
  fi
done

echo
echo "== restart the helper and watch for initWifiProfile =="
before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
sudo launchctl kickstart -k system/Wlan.SoftwareDaemon >/dev/null 2>&1
sleep 14
tail -n +$((before + 1)) "$LOG" | sed 's/^/  /'

echo
echo "== restart the app too and watch ITS log =="
before2=$(wc -l < /Users/pk/Library/Logs/WlanAC.err.log 2>/dev/null || echo 0)
launchctl kickstart -k gui/501/WlanAC >/dev/null 2>&1
sleep 12
tail -n +$((before2 + 1)) /Users/pk/Library/Logs/WlanAC.err.log 2>/dev/null \
  | grep -i -e 'mismatch' -e 'initWifiProfile' -e 'ApplyTheProfile' -e 'EnableClientUtility' -e 'connection item' -e 'DoDefault' -e 'WatchDog' | sed 's/^/  /'

echo
echo "== sockets =="
ls -la /var/tmp/com.realtek.utility.* 2>&1 | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
echo "LOCATE-DONE"
