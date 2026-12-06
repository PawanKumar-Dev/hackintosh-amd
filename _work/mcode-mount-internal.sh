#!/bin/bash
# mcode-mount-internal.sh - mount the internal SSD's ESP (disk0s1) for the GPU work.
# Run as:  sudo bash /Users/pk/mcode-mount-internal.sh
# Does: mount, copy the OpenCore config out for inspection, make the mount writable.
set -u

echo "== fsck (already clean, quick check) =="
fsck_msdos -y /dev/disk0s1 2>&1 | tail -3

echo
echo "== mount =="
mkdir -p /tmp/efi
if mount | grep -q 'on /tmp/efi '; then
    echo "already mounted"
else
    mount_msdos /dev/disk0s1 /tmp/efi || { echo "STOP: mount failed"; exit 2; }
fi
mount | grep 'on /tmp/efi '

echo
echo "== make it writable for the normal user (best effort) =="
chmod -R a+rwX /tmp/efi 2>&1 | head -3
chmod a+rwX /tmp/efi 2>&1 | head -3
ls -ld /tmp/efi

echo
echo "== EFI tree =="
find /tmp/efi -maxdepth 3 2>/dev/null | head -60

echo
echo "== copy configs out for inspection =="
for c in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  if [ -f "$c" ]; then
    out="/Users/pk/internal$(echo "$c" | tr '/' '_')"
    cp "$c" "$out" && chmod 644 "$out" && echo "copied $c -> $out"
  else
    echo "absent: $c"
  fi
done

echo
echo "== also list OpenCore logs already on this ESP =="
ls -lt /tmp/efi/opencore-*.txt 2>/dev/null | head -5 || echo "(no opencore logs here)"

echo
echo "== OpenCore binaries =="
ls -l /tmp/efi/EFI/OC/OpenCore.efi /tmp/efi/EFI/BOOT/BOOTx64.efi 2>&1

echo
echo "== kexts / tools on this ESP =="
ls /tmp/efi/EFI/OC/Kexts 2>/dev/null | tr '\n' ' '; echo
ls /tmp/efi/EFI/OC/Tools 2>/dev/null | tr '\n' ' '; echo

echo
echo "MOUNTED-OK"
