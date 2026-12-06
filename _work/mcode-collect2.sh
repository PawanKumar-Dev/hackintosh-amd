#!/bin/bash
# mcode-collect2.sh - mount the internal SSD's ESP, copy out the OpenCore boot log
# from the successful GPU boot, and leave the mount writable so the picker entries
# can be retired without another password prompt.
# Run as:  sudo bash /Users/pk/mcode-collect2.sh
set -u

echo "== mount =="
mkdir -p /tmp/efi
mount | grep -q 'on /private/tmp/efi ' || mount_msdos /dev/disk0s1 /tmp/efi
mount | grep 'efi'

echo
echo "== newest OpenCore logs on the internal ESP =="
ls -lt /tmp/efi/opencore-*.txt 2>/dev/null | head -5 || echo "(none)"
L=$(ls -t /tmp/efi/opencore-*.txt 2>/dev/null | head -1)
if [ -n "$L" ]; then
  cp "$L" /Users/pk/internal-opencore-latest.txt && chmod 644 /Users/pk/internal-opencore-latest.txt
  echo
  echo "---- the boot entries OpenCore registered in that log ----"
  grep -E 'Registering entry|Booter path|Loaded configuration|boot-path' "$L" | head -20
  echo
  echo "---- the kernel collection / blocker / kext lines ----"
  grep -i -E 'Prelinked blocker|kernel collection|KernelCollections|not in Boot KC' "$L" | head -10
fi

echo
echo "== make the mount writable for the normal user =="
chmod -R a+rwX /tmp/efi 2>&1 | head -3
ls -ld /tmp/efi

echo
echo "== the scanner entries still offered by this OpenCore =="
/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:ScanPolicy' /tmp/efi/EFI/OC/config.plist 2>&1
/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries' /tmp/efi/EFI/OC/config.plist 2>&1 | head -12

echo
echo "READY"
