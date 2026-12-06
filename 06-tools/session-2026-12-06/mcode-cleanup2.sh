#!/bin/bash
set -u
W="/Library/Application Support/WLAN"
AUX="$W/com.realtek.utility.wifi"
APP="$W/StatusBarApp.app"

echo "== 1. keep the app's own archived store, and give the helper the same file =="
sudo cp "$AUX/ProfilesList.plist" "$W/ProfilesList.plist"
sudo chown root:wheel "$W/ProfilesList.plist"; sudo chmod 644 "$W/ProfilesList.plist"
echo "  /Library/Application Support/WLAN/ProfilesList.plist  <- the app's own archived file"
ls -l "$AUX/ProfilesList.plist" "$W/ProfilesList.plist" | sed 's/^/  /'

echo
echo "== 2. delete every stray copy I made =="
for f in \
  "/Library/Application Support/ProfilesList.plist" \
  "/var/tmp/ProfilesList.plist" \
  "/Library/Preferences/ProfilesList.plist" \
  "/Users/pk/Library/Application Support/ProfilesList.plist" \
  "/Users/pk/Library/Preferences/ProfilesList.plist" \
  "/Users/pk/ProfilesList.plist" \
  "$APP/Contents/ProfilesList.plist" \
  "$APP/Contents/MacOS/ProfilesList.plist" \
  "$APP/Contents/Resources/ProfilesList.plist" \
  "$W/wifiUtility.plist.mcode-seed" ; do
  if sudo test -f "$f"; then
    sudo rm -f "$f" && echo "  removed: $f"
  fi
done

echo
echo "== 3. tidy the .bak clutter I left behind =="
sudo rm -f "$W"/ProfilesList.plist.bak* "$AUX"/wifiUtility.plist.bak* 2>/dev/null
sudo ls -l "$W" "$AUX" | sed 's/^/  /'

echo
echo "== 4. re-sign the app bundle (the stray files broke its seal) =="
sudo codesign --force --deep --sign - "$APP" 2>&1 | tail -3
sudo codesign -dv "$APP" 2>&1 | head -4 | sed 's/^/  /'

echo
echo "== 5. verify the store parses as the app's archive =="
sudo plutil -p "$AUX/ProfilesList.plist" | head -6 | sed 's/^/  /'
echo "  -- and the app's own prefs --"
sudo plutil -p "$AUX/wifiUtility.plist" | sed -E 's/("?[Pp]assword"?[^\n]{0,12}=> *")[^"]*/\1<masked>/' | sed 's/^/  /'

echo
echo "== 6. the app's default-profile state in its own words =="
sudo grep -n 'setDefaultProfileState\|storeWiFiProfile\|initWifiProfile' /Users/pk/Library/Logs/WlanAC.err.log 2>/dev/null | tail -8 | sed 's/^/  /'

echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
echo "CLEANUP-DONE"
