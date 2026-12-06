#!/bin/bash
# Install the Realtek Wireless Network Utility into the layout the vendor's
# own helper/app expects, so the app can save a profile and re-apply it at
# every login (no password prompt).
set -u
W="/Library/Application Support/WLAN"
SRC=/Users/pk/StatusBarApp

echo "== 1. stop our own daemon and its supplicant (they fight the vendor one) =="
launchctl bootout system/com.mcode.wifi 2>&1 | head -2
sudo pkill -x wpa_supplicant 2>/dev/null && echo "  killed the stale wpa_supplicant" || echo "  no supplicant running"
sudo launchctl disable system/com.mcode.wifi 2>&1 | head -2

echo
echo "== 2. create the WLAN support directory =="
sudo mkdir -p "$W"
sudo chown root:wheel "$W"

echo
echo "== 3. install the app bundle =="
sudo rm -rf "$W/StatusBarApp.app"
sudo cp -R "$SRC/StatusBarApp.app" "$W/StatusBarApp.app"
sudo chown -R root:wheel "$W/StatusBarApp.app"
sudo chmod -R a+rX "$W/StatusBarApp.app"
sudo chmod 755 "$W/StatusBarApp.app/Contents/MacOS/StatusBarApp" \
                "$W/StatusBarApp.app/Contents/MacOS/wpa_supplicant" \
                "$W/StatusBarApp.app/Contents/MacOS/UnPref"
ls -l "$W/StatusBarApp.app/Contents/MacOS/"

echo
echo "== 4. install the helper (root, setuid) =="
sudo cp "$SRC/RtWlanHelper" "$W/RtWlanHelper"
sudo chown root:wheel "$W/RtWlanHelper"
sudo chmod 4755 "$W/RtWlanHelper"
ls -l "$W/RtWlanHelper"

echo
echo "== 5. seed the profile the helper/app expect =="
sudo mkdir -p "$W"
sudo cp "/Library/Application Support/mcode-wifi/profile1x.rtl" "$W/profile1x.rtl" 2>/dev/null \
  && echo "  seeded profile1x.rtl from our daemon profile" \
  || echo "  (no seed profile available - the helper will create one)"
sudo chown root:wheel "$W/profile1x.rtl" 2>/dev/null
sudo chmod 600 "$W/profile1x.rtl" 2>/dev/null

echo
echo "== 6. root launch daemon: the helper =="
sudo tee /Library/LaunchDaemons/Wlan.SoftwareDaemon.plist > /dev/null <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>Wlan.SoftwareDaemon</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Library/Application Support/WLAN/RtWlanHelper</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>ProcessType</key>
    <string>Interactive</string>
    <key>StandardOutPath</key>
    <string>/var/log/Wlan.SoftwareDaemon.log</string>
    <key>StandardErrorPath</key>
    <string>/var/log/Wlan.SoftwareDaemon.log</string>
</dict>
</plist>
PLIST
sudo chown root:wheel /Library/LaunchDaemons/Wlan.SoftwareDaemon.plist
sudo chmod 644 /Library/LaunchDaemons/Wlan.SoftwareDaemon.plist
plutil -lint /Library/LaunchDaemons/Wlan.SoftwareDaemon.plist

echo
echo "== 7. user launch agent: the app at login =="
mkdir -p /Users/pk/Library/LaunchAgents
sudo tee /Users/pk/Library/LaunchAgents/WlanAC.plist > /dev/null <<'PLIST'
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
</dict>
</plist>
PLIST
chown pk:staff /Users/pk/Library/LaunchAgents/WlanAC.plist
chmod 644 /Users/pk/Library/LaunchAgents/WlanAC.plist
plutil -lint /Users/pk/Library/LaunchAgents/WlanAC.plist

echo
echo "== 8. load both =="
sudo launchctl bootstrap system /Library/LaunchDaemons/Wlan.SoftwareDaemon.plist 2>&1 | head -3
launchctl bootstrap gui/$(id -u) /Users/pk/Library/LaunchAgents/WlanAC.plist 2>&1 | head -3
sleep 3
echo "--- helper daemon ---"
sudo launchctl print system/Wlan.SoftwareDaemon 2>&1 | grep -E 'state|pid|program' | head -6
echo "--- app ---"
launchctl print gui/$(id -u)/WlanAC 2>&1 | grep -E 'state|pid|program' | head -6
ps aux | grep -i -e StatusBarApp -e RtWlanHelper | grep -v grep

echo
echo "WLAN-INSTALL-DONE"
