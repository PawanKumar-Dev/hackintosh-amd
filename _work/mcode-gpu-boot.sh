#!/bin/bash
# mcode-gpu-boot.sh - clean both ESPs so OpenCore can write its boot logs,
# then reboot into the GPU test (internal SSD OpenCore, GPU args armed).
# Run as:  sudo bash /Users/pk/mcode-gpu-boot.sh
set -u

echo "== 1. fsck the stick's ESP (disk2s2) =="
fsck_msdos -y /dev/disk2s2 2>&1 | tail -3

echo
echo "== 2. unmount + fsck the internal SSD's ESP (disk0s1) =="
umount /private/tmp/efi 2>&1 || umount /tmp/efi 2>&1 || echo "(was not mounted)"
fsck_msdos -y /dev/disk0s1 2>&1 | tail -3

echo
echo "== 3. reboot into the GPU test =="
echo "   (expect the OpenCore picker from the WDC WDS240G2G0A - internal SSD)"
sleep 2
shutdown -r now
