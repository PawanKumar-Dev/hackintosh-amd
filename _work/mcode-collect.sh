#!/bin/bash
# mcode-collect.sh - mount the internal SSD's ESP, copy out the OpenCore boot log
# and the config, and print the kernel-patching lines that explain why
# Kernel -> Block (IONDRVSupport) had no effect.
# Run as:  sudo bash /Users/pk/mcode-collect.sh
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
  echo
  echo "== copying $L out =="
  cp "$L" /Users/pk/internal-opencore-latest.txt && chmod 644 /Users/pk/internal-opencore-latest.txt
  echo
  echo "---- kernel collection / patching / blocker lines ----"
  grep -n -i -E 'kernel collection|KernelCollections|prelinked|blocker|Exclude|patching|boot-path|Loaded configuration|Booter path' "$L" | head -40
  echo
  echo "---- kext / add / block related ----"
  grep -n -i -E 'IONDRV|kext|Block' "$L" | head -30
fi

echo
echo "== copy the configs out too =="
for c in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  [ -f "$c" ] || continue
  out="/Users/pk/internal$(echo "$c" | tr '/' '_')"
  cp "$c" "$out" && chmod 644 "$out" && echo "copied $out"
done

echo
echo "== Preboot layout as macOS sees it (for the collection path) =="
ls -d /System/Volumes/Preboot/*/boot/System/Library/KernelCollections 2>/dev/null
ls -d /System/Volumes/Preboot/*/System/Library/KernelCollections 2>/dev/null
find /System/Volumes/Preboot -maxdepth 8 -name 'BootKernelExtensions.kc' -exec ls -la {} \; 2>/dev/null

echo
echo "COLLECT-OK"
