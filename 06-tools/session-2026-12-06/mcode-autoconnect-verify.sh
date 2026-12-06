#!/bin/bash
W="/Library/Application Support/WLAN"
LOG=/Users/pk/Library/Logs/WlanAC.err.log
echo "=== uptime / who ==="
uptime; date; who
echo
echo "=== the GPU (must be the internal SSD boot) ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -E 'Chipset|VRAM|Metal|Resolution' | sed 's/^/  /'
echo
echo "=== boot args in effect ==="
sysctl -n kern.bootargs
echo
echo "=== the link ==="
ifconfig en1 | grep -E 'inet |status|ether' | sed 's/^/  /'
echo
echo "=== THE TRAIL: how the app joined on its own after the boot ==="
sudo grep -n -e 'initWifiProfile' -e 'CurrentDefaultProfile' -e 'ApplyTheProfile' -e 'setApplyProfileInfo' \
     -e 'WirelessAssoc' -e 'Disconnected' -e 'mismatch' -e 'connection item' -e 'updateAssociatedNetwork' \
     -e '4WAY' "$LOG" 2>/dev/null | tail -22 | sed 's/^/  /'
echo
echo "=== the profile store (the app's own archive) ==="
sudo ls -l "$AUX_UNUSED" 2>/dev/null
sudo ls -l "$W/com.realtek.utility.wifi/" | sed 's/^/  /'
echo "--- the app's prefs ---"
sudo plutil -p "$W/com.realtek.utility.wifi/wifiUtility.plist" | sed 's/^/  /'
echo
echo "=== the vendor jobs ==="
ps aux | grep -i -e StatusBarApp -e RtWlanHelper -e wpa_supplicant | grep -v grep | sed 's/^/  /'
echo
echo "=== the OpenCore log on the internal ESP ==="
sudo mkdir -p /private/tmp/efi
mount | grep -q "on /private/tmp/efi " || sudo mount_msdos /dev/disk0s1 /private/tmp/efi >/dev/null 2>&1
logf=$(ls -t /private/tmp/efi/opencore-*.txt 2>/dev/null | head -1)
if [ -n "$logf" ]; then
  echo "  file: $logf"
  grep -i -e 'boot-args' -e 'Booter path' -e 'RtWlan' "$logf" | head -8 | sed 's/^/  /'
else
  echo "  (no opencore log yet on the ESP)"
fi
sudo diskutil unmount /dev/disk0s1 >/dev/null 2>&1
echo "AUTO-CONNECT-VERIFY-DONE"
