#!/bin/bash
# mcode-gpu-reboot.sh - clear the stale driver-off flag, clean the ESP so OpenCore
# can write its boot log, and reboot into the GPU test.
# Run as:  sudo bash /Users/pk/mcode-gpu-reboot.sh
set -u
G="7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove"

echo "== 1. unmount + fsck the internal ESP (a dirty FAT stops OpenCore writing its log) =="
umount /private/tmp/efi 2>&1 || umount /tmp/efi 2>&1 || echo "(was not mounted)"
fsck_msdos -y /dev/disk0s1 2>&1 | tail -3

echo
echo "== 2. clear the stale 'driver off' flag =="
if nvram -d "$G"; then
  echo "  cleared"
else
  echo "  nvram -d failed - OpenCore's NVRAM.Delete clears it at boot anyway"
fi
echo "  flag now: $(nvram $G 2>&1 | tr -d '\000')"

echo
echo "== 3. reboot into the GPU test =="
sleep 2
shutdown -r now
