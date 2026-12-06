#!/bin/bash
# Post-reboot verification: GPU + Wi-Fi + what OpenCore actually loaded
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== when / uptime ==="
date
uptime
echo
echo "=== the GPU (NullMoth) ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -E 'Chipset|VRAM|Metal|Resolution|Displays:' | sed 's/^/  /'
echo
echo "=== the kernel boot args actually in effect ==="
sysctl -n kern.bootargs
echo
echo "=== loaded Wi-Fi / GPU kexts ==="
kmutil showloaded --list-only 2>/dev/null | grep -i -e rtwlan -e zekri -e nvrm -e nvaccel | sed 's/^/  /'
echo
echo "=== the driver-off flag must NOT be set ==="
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove 2>&1 | sed 's/^/  /'
echo
echo "=== the network ==="
ifconfig en1 2>/dev/null | grep -E 'inet |status|ether' | sed 's/^/  /'
ifconfig -l
networksetup -listallnetworkservices | sed 's/^/  /'
echo
echo "=== the vendor jobs (app + helper daemon) ==="
ps aux | grep -i -e StatusBarApp -e RtWlanHelper -e wpa_supplicant | grep -v grep | sed 's/^/  /'
sudo launchctl print system/Wlan.SoftwareDaemon 2>&1 | grep -E 'state|pid' | head -3 | sed 's/^/  /'
launchctl print gui/$(id -u)/WlanAC 2>&1 | grep -E 'state|pid' | head -3 | sed 's/^/  /'
echo
echo "=== the saved profile store ==="
sudo ls -l "/Library/Application Support/WLAN/" | sed 's/^/  /'
echo
echo "=== OpenCore's own log from the internal ESP (ground truth) ==="
ESP=/private/tmp/efi
sudo mkdir -p "$ESP"
if ! mount | grep -q "on $ESP "; then
  sudo mount_msdos /dev/disk0s1 "$ESP" >/dev/null 2>&1
fi
logf=$(ls -t "$ESP"/opencore-*.txt 2>/dev/null | head -1)
if [ -n "$logf" ]; then
  echo "  file: $logf"
  grep -i -e 'boot-args' -e 'OC:' -e 'config.plist' -e 'RtWlan' -e 'NVRAM' "$logf" | head -25 | sed 's/^/  /'
else
  echo "  (no opencore log on the ESP)"
fi
sudo diskutil unmount /dev/disk0s1 >/dev/null 2>&1
echo
echo "VERIFY-DONE"
