#!/bin/bash
W="/Library/Application Support/WLAN"
AG=/Users/pk/Library/LaunchAgents/WlanAC.plist
LOGD=/Users/pk/Library/Logs

echo "== 1. user-writable log dir + rewritten agent =="
mkdir -p "$LOGD"
sudo tee "$AG" > /dev/null <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>WlanAC</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Library/Application Support/WLAN/StatusBarApp.app/Contents/MacOS/StatusBarApp</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>StandardOutPath</key>
    <string>/Users/pk/Library/Logs/WlanAC.log</string>
    <key>StandardErrorPath</key>
    <string>/Users/pk/Library/Logs/WlanAC.err.log</string>
</dict>
</plist>
PLIST
sudo chown pk:staff "$AG"; sudo chmod 644 "$AG"
plutil -lint "$AG"

echo
echo "== 2. run the app directly for 20 s (aux dir now exists, signature fixed) =="
pkill -f 'Library/Application Support/WLAN/StatusBarApp.app' 2>/dev/null; sleep 2
: > /tmp/app2.log
( "/Library/Application Support/WLAN/StatusBarApp.app/Contents/MacOS/StatusBarApp" > /tmp/app2.log 2>&1 & )
sleep 20
echo "--- direct run output ---"
tail -45 /tmp/app2.log | sed 's/^/  /'
echo
echo "--- did it create its aux file? ---"
sudo ls -la "$W/com.realtek.utility.wifi/" | sed 's/^/  /'
if sudo test -f "$W/com.realtek.utility.wifi/wifiUtility.plist"; then
  echo "--- aux file content (masked) ---"
  sudo plutil -p "$W/com.realtek.utility.wifi/wifiUtility.plist" 2>&1 | sed -E 's/("?[Pp]assword"?[^\n]{0,10}=> *")[^"]*/\1<masked>/' | head -40 | sed 's/^/  /'
fi
echo
echo "== 3. now through launchd =="
pkill -f 'Library/Application Support/WLAN/StatusBarApp.app' 2>/dev/null; sleep 2
launchctl bootout gui/501/WlanAC 2>&1 | head -2
launchctl bootstrap gui/501 "$AG" 2>&1 | head -3
sleep 15
launchctl print gui/501/WlanAC 2>&1 | grep -E 'state =|runs =|last exit code|pid =' | head -6 | sed 's/^/  /'
echo "--- launchd stdout ---"
tail -45 "$LOGD/WlanAC.log" 2>&1 | sed 's/^/  /'
echo "--- launchd stderr ---"
tail -15 "$LOGD/WlanAC.err.log" 2>&1 | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
