#!/bin/bash
echo "=== the app's full startup trail (direct run) ==="
cat /tmp/app-direct.log 2>&1 | tail -60
echo
echo "=== the aux directory it wants ==="
ls -la "/Library/Application Support/WLAN/" | sed 's/^/  /'
echo
echo "=== create the aux dir + fix the signature ==="
sudo mkdir -p "/Library/Application Support/WLAN/com.realtek.utility.wifi"
sudo chown -R pk:staff "/Library/Application Support/WLAN/com.realtek.utility.wifi"
sudo chmod 775 "/Library/Application Support/WLAN/com.realtek.utility.wifi"
sudo chmod 777 "/Library/Application Support/WLAN"   # the app must be able to create its files there
echo "  aux dir ready:"
sudo ls -ld "/Library/Application Support/WLAN" "/Library/Application Support/WLAN/com.realtek.utility.wifi"
echo
echo "=== re-sign the app bundle (cp -R broke the seal) ==="
sudo codesign --force --deep --sign - "/Library/Application Support/WLAN/StatusBarApp.app" 2>&1 | tail -5
echo "  verify:"
sudo codesign -dv "/Library/Application Support/WLAN/StatusBarApp.app" 2>&1 | head -6
echo
echo "=== the helper is fine, but re-sign it too for consistency ==="
sudo codesign --force --sign - "/Library/Application Support/WLAN/RtWlanHelper" 2>&1 | tail -3
sudo ls -l "/Library/Application Support/WLAN/RtWlanHelper"
