#!/bin/sh
# deep-verify.sh  -  run on the Mac as:  sudo sh /Users/pk/mcode-kit/deep-verify.sh
# Mounts the internal SSD's EFI partition (disk0s1), fingerprints both live
# OpenCore configs, grabs the newest OpenCore boot log, then unmounts and
# fsck's the ESP so the next boot writes a fresh log again.
# Output lands in /Users/pk/mcode-kit/deep-verify.out (readable over SSH).

OUT=/Users/pk/mcode-kit/deep-verify.out
ESP=/tmp/efi
LOGDIR=/Users/pk/mcode-kit

mkdir -p "$ESP" "$LOGDIR"

{
  echo "== date =="
  date
  echo
  echo "== disk0 layout =="
  diskutil list disk0
  echo
  echo "== mount disk0s1 =="
  if ! mount_msdos /dev/disk0s1 "$ESP"; then
    echo "mount_msdos failed, trying mount -t msdos"
    mount -t msdos /dev/disk0s1 "$ESP"
  fi
  echo
  echo "== live config fingerprints =="
  for f in "$ESP/EFI/OC/config.plist" "$ESP/EFI/BOOT/config.plist"; do
    if [ -f "$f" ]; then
      shasum -a 256 "$f"
      ls -l "$f"
    else
      echo "MISSING $f"
    fi
  done
  echo
  echo "== live internal boot-args / csr (BOOT config wins) =="
  plutil -extract 'NVRAM.Add.7C436110-AB2A-4BBB-A880-FE41995C9F82.boot-args' raw "$ESP/EFI/BOOT/config.plist" 2>&1
  plutil -extract 'NVRAM.Add.7C436110-AB2A-4BBB-A880-FE41995C9F82.csr-active-config' raw "$ESP/EFI/BOOT/config.plist" 2>&1
  echo
  echo "== custom picker entries =="
  plutil -extract 'Misc.Boot.Entries' xml1 -o - "$ESP/EFI/BOOT/config.plist" 2>&1 | grep -E '<string>' | head -20
  echo
  echo "== newest OpenCore logs on the ESP =="
  ls -t "$ESP"/opencore-*.txt 2>/dev/null | head -3
  NEW=$(ls -t "$ESP"/opencore-*.txt 2>/dev/null | head -1)
  if [ -n "$NEW" ]; then
    cp "$NEW" "$LOGDIR/opencore-newest.txt"
    echo "-- key lines of $NEW --"
    grep -a -E "Booter path|Loaded configuration|nullmoth-remove|Adding custom entry" "$NEW" | head -12
    echo "-- tail --"
    tail -6 "$NEW"
  else
    echo "no opencore log found on the ESP"
  fi
  echo
  echo "== unmount =="
  # diskutil first: a plain "umount" can fail with "Resource busy", and an
  # fsck_msdos against a mounted volume runs in NO WRITE mode and leaves the
  # FAT marked dirty - which would stop OpenCore from logging the next boot.
  diskutil unmount /dev/disk0s1 || umount "$ESP"
  echo
  echo "== fsck_msdos =="
  fsck_msdos -y /dev/disk0s1
  echo
  echo "== done =="
} > "$OUT" 2>&1

chmod 644 "$OUT"
echo "written: $OUT"
