#!/bin/bash
set -u
W="/Library/Application Support/WLAN"
AG=/Users/pk/Library/LaunchAgents/WlanAC.plist

echo "== 1. rewrite the LaunchAgent so the app's own output is captured =="
cat > /Users/pk/Library/LaunchAgents/WlanAC.plist <<'PLIST'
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
    <string>/var/log/WlanAC.log</string>
    <key>StandardErrorPath</key>
    <string>/var/log/WlanAC.err.log</string>
</dict>
</plist>
PLIST
chown pk:staff /Users/pk/Library/LaunchAgents/WlanAC.plist
chmod 644 /Users/pk/Library/LaunchAgents/WlanAC.plist
plutil -lint /Users/pk/Library/LaunchAgents/WlanAC.plist
plutil -p /Users/pk/Library/LaunchAgents/WlanAC.plist | sed 's/^/  /'

echo
echo "== 2. move my hand-made wifiUtility.plist aside so the vendor can create its own =="
if [ -f "$W/wifiUtility.plist" ]; then
  sudo mv "$W/wifiUtility.plist" "$W/wifiUtility.plist.mcode-seed"
  echo "  parked as wifiUtility.plist.mcode-seed (the app will write its own)"
fi

echo
echo "== 3. the profile store stays (it is the app's own /tmp/555.plist format) =="
sudo plutil -p "$W/ProfilesList.plist" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/  /'

echo
echo "== 4. state =="
sudo ls -la "$W"
echo
echo "== 5. the app's sudo is passwordless (our sudoers rule) so Apply can not prompt =="
sudo -n true && echo "  sudo -n works for pk"
sudo -n -l 2>&1 | tail -3 | sed 's/^/  /'

echo
echo "SETUP-DONE"
