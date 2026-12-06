#!/bin/bash
# Revert the internal SSD's OpenCore to the Realtek vendor driver.
# The GPU configuration is restored from the pre-swap backup, so it is
# bit-identical to the state that was verified working on 2026-12-05.
set -u
ESP=/private/tmp/efi
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
TS=$(date +%Y%m%d-%H%M%S)

echo "== 1. mount the internal SSD ESP =="
sudo mkdir -p "$ESP"
if ! mount | grep -q "on $ESP "; then
  DEV=""
  for p in /dev/disk*s1; do
    info=$(diskutil info "$p" 2>/dev/null)
    [ -z "$info" ] && continue
    mp=$(echo "$info" | awk -F': *' '/Mount Point/{print $2}')
    [ "$mp" = "/Volumes/MACOSOC" ] && continue
    echo "$info" | grep -qE 'Volume Name:[[:space:]]+EFI' || continue
    DEV="$p"; break
  done
  echo "  internal EFI partition: ${DEV:-none}"
  [ -z "$DEV" ] && { echo "  STOP: not found"; exit 2; }
  sudo mount_msdos "$DEV" "$ESP" >/tmp/mount.log 2>&1
  if ! mount | grep -q "on $ESP "; then
    echo "  mount failed, fsck + retry:"; tail -2 /tmp/mount.log
    sudo fsck_msdos -y "$DEV" 2>&1 | tail -2
    sudo mount_msdos "$DEV" "$ESP" >/tmp/mount.log 2>&1
  fi
fi
mount | grep -i "efi" | sed 's/^/  /'

echo
echo "== 2. the pre-swap configs =="
ls -1 "$ESP/EFI/BOOT"/config.plist.bak-nativewifi-* 2>/dev/null | sed 's/^/  /'
ls -1 "$ESP/EFI/OC"/config.plist.bak-nativewifi-* 2>/dev/null | sed 's/^/  /'

echo
echo "== 3. restore them (current configs are kept as .pre-revert) =="
for d in EFI/BOOT EFI/OC; do
  b=$(ls -t "$ESP/$d"/config.plist.bak-nativewifi-* 2>/dev/null | head -1)
  if [ -n "$b" ]; then
    sudo cp "$ESP/$d/config.plist" "$ESP/$d/config.plist.pre-revert-$TS"
    sudo cp "$b" "$ESP/$d/config.plist"
    echo "  $d/config.plist restored from $(basename "$b")"
  else
    echo "  !! no backup for $d"
  fi
done

echo
echo "== 4. verify the restored configs =="
for d in EFI/BOOT EFI/OC; do
  f="$ESP/$d/config.plist"
  echo "-- $d"
  plutil -lint "$f" | sed 's/^/   /'
  echo "   boot-args : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
  csr=$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:csr-active-config" "$f" | base64 -D 2>/dev/null | xxd -p | tr -d '\n')
  echo "   csr       : 0x$csr"
  echo "   Delete    : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" | tr '\n' ' ')"
  echo "   kexts     : $(/usr/libexec/PlistBuddy -c "Print :Kernel:Add" "$f" | grep BundlePath | sed 's/.*= //' | tr '\n' ' ')"
  echo "   entries   : $(/usr/libexec/PlistBuddy -c "Print :Misc:Boot:Entries" "$f" | grep -A1 Name | grep string | sed 's/.*= //' | tr '\n' '|')"
  echo "   HideAux   : $(/usr/libexec/PlistBuddy -c "Print :Misc:Boot:HideAuxiliary" "$f")   ScanPolicy: $(/usr/libexec/PlistBuddy -c "Print :Misc:Security:ScanPolicy" "$f")"
  echo "   hpet      : $(/usr/libexec/PlistBuddy -c "Print :ACPI:Add" "$f" | grep -A3 SSDT-HPET.aml | grep Enabled | sed 's/.*= //')"
  echo "   block     : $(/usr/libexec/PlistBuddy -c "Print :Kernel:Block" "$f" | grep -E 'Identifier|Strategy' | sed 's/.*= //' | tr '\n' ' ')"
done

echo
echo "== 5. kext files present on the ESP =="
ls -1 "$ESP/EFI/OC/Kexts" | sed 's/^/  OC   /'
ls -1 "$ESP/EFI/BOOT/Kexts" | sed 's/^/  BOOT /'

echo
echo "== 6. unmount the ESP cleanly (so the next boot can write its log) =="
sudo umount "$ESP" && echo "  unmounted"
mount | grep -i efi || echo "  (no ESP mounted)"

echo
echo "REVERT-DONE"
