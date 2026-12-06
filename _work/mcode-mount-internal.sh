#!/bin/bash
# mcode-mount-internal.sh - mount the internal SSD's ESP, make it writable, and
# copy the live OpenCore configs out so they can be edited.
# Run as:  sudo bash /Users/pk/mcode-mount-internal.sh
set -u

echo "== mount =="
mkdir -p /tmp/efi
mount | grep -q 'on /private/tmp/efi ' || mount_msdos /dev/disk0s1 /tmp/efi
mount | grep 'efi'

echo
echo "== make it writable for the normal user =="
chmod -R a+rwX /tmp/efi 2>&1 | head -3
ls -ld /tmp/efi

echo
echo "== copy the live configs out =="
for c in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  [ -f "$c" ] || { echo "  absent: $c"; continue; }
  out="/Users/pk/live$(echo "$c" | tr '/' '_')"
  cp "$c" "$out" && chmod 644 "$out" && echo "  $out  ($(stat -f%z "$out") bytes)"
done

echo
echo "== where do the kexts actually live? (the booter path decides) =="
echo "  BOOT/Kexts : $(ls /tmp/efi/EFI/BOOT/Kexts 2>/dev/null | tr '\n' ' ')"
echo "  OC/Kexts   : $(ls /tmp/efi/EFI/OC/Kexts 2>/dev/null | tr '\n' ' ')"
echo
echo "MOUNTED-OK"
