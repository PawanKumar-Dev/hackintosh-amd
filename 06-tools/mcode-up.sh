#!/bin/bash
# mcode-up.sh - the ONE command to run on the Mac while the USB stick is
# plugged in. It does three things:
#
#   1. collects the native-driver diagnosis and saves it ON THE STICK
#      (/Volumes/MACOS-SETUP/mcode-diag-<timestamp>.txt)
#   2. uploads that report to a paste relay (only if the Mac has internet)
#   3. brings the vendor Wi-Fi daemon back up so the Mac is reachable by SSH
#
#   bash /Volumes/MACOS-SETUP/mcode-up.sh
#
# It asks for the sudo password once (for the ESP mount and the daemon).
set -u
STICK=/Volumes/MACOS-SETUP
TS=$(date +%Y%m%d-%H%M%S)
OUT="$STICK/mcode-diag-$TS.txt"

{
echo "=== mcode native-wifi diag $(date '+%F %T') ==="
echo
echo "### 0. interfaces"
ifconfig -a 2>/dev/null | grep -E '^[a-z0-9]+:|inet ' | head -40
echo
echo "### 1. loaded Wi-Fi kexts"
kmutil showloaded --list-only 2>/dev/null | grep -i -e zekri -e RTL8188 -e Rtwlan -e 'io.github'
echo
echo "### 2. USB bus: ids and product strings"
ioreg -p IOUSB -w0 2>/dev/null | grep -i -e '"idVendor"' -e '"idProduct"' -e 'USB Product Name' -e 'USB Vendor Name'
echo
echo "### 3. USB host devices"
ioreg -p IOUSB -w0 -c IOUSBHostDevice 2>/dev/null | grep -i -e 0bda -e 8179 -e 'USB Product' -e 'USB Serial'
echo
echo "### 4. USB interfaces: bInterfaceNumber / bConfigurationValue"
ioreg -p IOUSB -w0 -c IOUSBHostInterface 2>/dev/null | grep -i -e '"idVendor"' -e '"idProduct"' -e 'bInterfaceNumber' -e 'bConfigurationValue'
echo
echo "### 5. driver wrapper / controller instances"
ioreg -rc IOPCIEDeviceWrapper 2>/dev/null | grep -i -e zekri -e RTL8188 -e 'IOClass' | head -30
echo "--- AirportItlwm ---"
ioreg -rc AirportItlwm 2>/dev/null | head -25
echo
echo "### 6. network services"
ifconfig -l
networksetup -listallnetworkservices 2>&1
echo
echo "### 7. /Library/Extensions"
ls -1 /Library/Extensions 2>/dev/null
echo
echo "### 8. driver log - last 3 hours"
log show --last 3h --style compact 2>/dev/null | grep -i -e rtl8188 -e airportitlwm -e zekri | tail -60
echo
echo "### 9. driver log - last 45 minutes"
log show --last 45m --style compact 2>/dev/null | grep -i -e rtl8188 -e airportitlwm | tail -30
echo
echo "### 10. boot args"
sysctl -n kern.bootargs
echo
echo "### 11. internal SSD ESP"
echo "--- disks ---"
diskutil list 2>&1 | head -45
echo "--- find the internal SSD EFI partition ---"
FOUND=""
for p in /dev/disk*s1; do
  info=$(diskutil info "$p" 2>/dev/null)
  [ -z "$info" ] && continue
  mp=$(echo "$info" | awk -F': *' '/Mount Point/{print $2}')
  [ "$mp" = "/Volumes/MACOSOC" ] && continue
  echo "$info" | grep -q "Volume Name: EFI" || continue
  echo "  candidate: $p (mounted at: ${mp:-none})"
  sudo mkdir -p /private/tmp/efi
  if ! mount | grep -q 'on /private/tmp/efi '; then
    sudo mount_msdos "$p" /private/tmp/efi >/tmp/mcode-mount.log 2>&1
    if ! mount | grep -q 'on /private/tmp/efi '; then
      echo "    mount failed, running fsck and retrying:"
      tail -2 /tmp/mcode-mount.log
      sudo fsck_msdos -y "$p" 2>&1 | tail -2
      sudo mount_msdos "$p" /private/tmp/efi >/tmp/mcode-mount.log 2>&1
    fi
  fi
  if mount | grep -q 'on /private/tmp/efi '; then
    FOUND="$p"
    break
  fi
done
echo "  using: ${FOUND:-none}"
mount | grep -i efi
echo "--- EFI/OC/Kexts ---"
ls -1 /private/tmp/efi/EFI/OC/Kexts 2>/dev/null
echo "--- EFI/BOOT/Kexts ---"
ls -1 /private/tmp/efi/EFI/BOOT/Kexts 2>/dev/null
echo "--- newest OpenCore log on the ESP ---"
logf=$(ls -t /private/tmp/efi/opencore-*.txt 2>/dev/null | head -1)
if [ -n "$logf" ]; then
  echo "file: $logf"
  grep -i -e 'RTL8188' -e 'Rtwlan' -e 'Kext' -e 'boot.efi' -e 'Booter' "$logf" | head -40
else
  echo "(no OpenCore log found on the ESP)"
fi
echo
echo "=== end ==="
} > "$OUT" 2>&1

echo "report saved on the stick: $OUT"
echo

URL=$(curl -s --max-time 60 --data-binary @"$OUT" https://paste.rs 2>/dev/null)
case "$URL" in
  http*) echo "paste url: $URL" ;;
  *)     echo "paste url: <none - the Mac has no internet yet>" ;;
esac
echo

echo "starting the vendor Wi-Fi daemon ..."
if [ -f /Library/LaunchDaemons/com.mcode.wifi.plist ]; then
  sudo launchctl bootstrap system /Library/LaunchDaemons/com.mcode.wifi.plist 2>&1 | head -2
  sudo launchctl kickstart -k system/com.mcode.wifi 2>&1 | head -2
else
  sudo nohup /Users/pk/mcode-wifi-daemon.sh > /tmp/mcode-wifi-run.log 2>&1 &
  echo "  (daemon plist is disabled - started it directly)"
fi
sleep 25

echo
echo "--- interfaces now ---"
ifconfig -l
for i in en0 en1 en2 en3 en4 en5 en6; do
  a=$(ipconfig getifaddr $i 2>/dev/null)
  [ -n "$a" ] && echo "  $i = $a"
done
echo "--- daemon log ---"
tail -8 /var/log/mcode-wifi.log 2>/dev/null
echo
echo "MCODE-UP-DONE"
