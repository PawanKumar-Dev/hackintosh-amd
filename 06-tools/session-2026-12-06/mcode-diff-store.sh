#!/bin/bash
W="/Library/Application Support/WLAN"
echo "=== the app's fresh /tmp/555.plist (12:05) ==="
plutil -p /tmp/555.plist | sed -E 's/("Password" => ")[^"]*/\1<masked>/'
echo
echo "=== our seeded store (11:51) ==="
sudo plutil -p "$W/ProfilesList.plist" | sed -E 's/("Password" => ")[^"]*/\1<masked>/'
echo
echo "=== byte-for-byte comparison (password masked) ==="
a=$(plutil -convert xml1 -o - /tmp/555.plist | sed -E 's/(<string>)[^<]{6,}(<\/string>)/\1MASKED\2/')
b=$(sudo plutil -convert xml1 -o - "$W/ProfilesList.plist" | sed -E 's/(<string>)[^<]{6,}(<\/string>)/\1MASKED\2/')
if [ "$a" = "$b" ]; then
  echo "  IDENTICAL - the app writes exactly this structure"
else
  echo "  DIFFERENT - diff:"
  diff <(echo "$a") <(echo "$b") | sed 's/^/    /'
fi
echo
echo "=== the app's fresh scan cache /tmp/1.plist (12:05) ==="
plutil -p /tmp/1.plist | head -30
echo
echo "=== does the app know the helper path? (its view of the support dir) ==="
sudo strings -a "/Library/Application Support/WLAN/StatusBarApp.app/Contents/MacOS/StatusBarApp" | grep -i -e 'daemon.socket' -e 'statusbar.socket' -e 'Application Support' | sort -u | head -20
echo
echo "=== the helper's daemon-socket code path ==="
sudo strings -a "/Library/Application Support/WLAN/RtWlanHelper" | grep -i -e 'daemon.socket' -e 'DAEMON_SOCK' -e 'startSocketServer' -e 'bind' | sort -u | head -20
