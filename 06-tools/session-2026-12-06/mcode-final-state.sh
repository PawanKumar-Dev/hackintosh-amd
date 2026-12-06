#!/bin/bash
set -u
W="/Library/Application Support/WLAN"
AUX="$W/com.realtek.utility.wifi"

echo "== 1. make the mirror a symlink to the app's own store =="
sudo rm -f "$W/ProfilesList.plist"
sudo ln -s "$AUX/ProfilesList.plist" "$W/ProfilesList.plist"
ls -l "$W/ProfilesList.plist" | sed 's/^/  /'

echo
echo "== 2. the app's own store =="
sudo ls -l "$AUX" | sed 's/^/  /'

echo
echo "== 3. the vendor jobs =="
ps aux | grep -i -e StatusBarApp -e RtWlanHelper -e wpa_supplicant | grep -v grep | sed 's/^/  /'
sudo launchctl print system/Wlan.SoftwareDaemon 2>&1 | grep -E 'state =|pid =' | head -3 | sed 's/^/  /'
launchctl print gui/501/WlanAC 2>&1 | grep -E 'state =|pid =' | head -3 | sed 's/^/  /'

echo
echo "== 4. our old daemon must stay out of the way =="
sudo launchctl print system/com.mcode.wifi 2>&1 | head -2 | sed 's/^/  /'
ls -l /Library/LaunchDaemons/com.mcode.wifi.plist 2>&1 | sed 's/^/  /'
ls -l /Library/LaunchDaemons/ | grep -i mcode | sed 's/^/  /'

echo
echo "== 5. the link, the GPU, the driver =="
ifconfig en1 | grep -E 'inet |status' | sed 's/^/  /'
system_profiler SPDisplaysDataType 2>/dev/null | grep -E 'Chipset|VRAM|Metal' | sed 's/^/  /'
kmutil showloaded --list-only 2>/dev/null | grep -i -e rtwlan -e zekri | sed 's/^/  /'
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove 2>&1 | sed 's/^/  /'

echo
echo "== 6. the internal SSD's OpenCore still carries the GPU config =="
sudo mkdir -p /private/tmp/efi
mount | grep -q "on /private/tmp/efi " || sudo mount_msdos /dev/disk0s1 /private/tmp/efi >/dev/null 2>&1
for d in EFI/BOOT EFI/OC; do
  f="/private/tmp/efi/$d/config.plist"
  echo "  -- $d"
  echo "     boot-args: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args" "$f")"
  echo "     kexts    : $(/usr/libexec/PlistBuddy -c "Print :Kernel:Add" "$f" | grep BundlePath | sed 's/.*= //' | tr '\n' ' ')"
  echo "     entries  : $(/usr/libexec/PlistBuddy -c "Print :Misc:Boot:Entries" "$f" | grep -A1 Name | grep string | sed 's/.*= //' | tr '\n' '|')"
done
sudo diskutil unmount /dev/disk0s1 >/dev/null 2>&1
echo "FINAL-STATE-DONE"
