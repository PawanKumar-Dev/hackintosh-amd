#!/bin/bash
set -u
AG=/Users/pk/Library/LaunchAgents/WlanAC.plist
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
    <string>/var/log/WlanAC.log</string>
    <key>StandardErrorPath</key>
    <string>/var/log/WlanAC.err.log</string>
</dict>
</plist>
PLIST
sudo chown pk:staff "$AG"
sudo chmod 644 "$AG"
plutil -lint "$AG"
plutil -p "$AG" | sed 's/^/  /'
echo
echo "the running job still uses the old plist; the new log paths apply at the next login"
launchctl print gui/501/WlanAC 2>&1 | grep -E 'state|pid' | head -3 | sed 's/^/  /'
