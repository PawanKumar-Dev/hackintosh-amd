#!/bin/bash
# mcode-fix-picker.sh - final configuration pass:
#   * internal SSD (the experiment surface): ScanPolicy -> 0, HideAuxiliary -> true
#     so the picker shows the macOS entry + the 1401 tools and the recovery
#     entries move behind Spacebar instead of being deleted
#   * USB stick (the fallback): add -nvoff so a fallback boot can never wait
#     for a card that nv_disable=1 hides
#   * refresh the stick's baseline copies, fsck both ESPs, reboot to the GPU test
# Run as:  sudo bash /Users/pk/mcode-fix-picker.sh
set -u
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
DORM="-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff"

echo "== 1. mount the internal SSD's ESP =="
mkdir -p /tmp/efi
mount | grep -q 'on /private/tmp/efi ' || mount_msdos /dev/disk0s1 /tmp/efi
mount | grep 'efi'

TS=$(date +%Y%m%d-%H%M%S)

echo
echo "== 2. internal SSD: ScanPolicy -> 0, HideAuxiliary -> true =="
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  cp "$f" "$f.bak-final-$TS"
  /usr/libexec/PlistBuddy -c "Set :Misc:Security:ScanPolicy 0" "$f" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :Misc:Security:ScanPolicy integer 0" "$f"
  /usr/libexec/PlistBuddy -c "Set :Misc:Boot:HideAuxiliary true" "$f" 2>/dev/null \
    || /usr/libexec/PlistBuddy -c "Add :Misc:Boot:HideAuxiliary bool true" "$f"
  plutil -lint "$f"
done

echo
echo "== 3. USB stick: add -nvoff to the fallback boot-args =="
for f in /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOSOC/EFI/BOOT/config.plist; do
  cp "$f" "$f.bak-nvoff-$TS"
  /usr/libexec/PlistBuddy -c "Set :NVRAM:Add:$G:boot-args $DORM" "$f"
  /usr/libexec/PlistBuddy -c "Set :Misc:Boot:Args $DORM" "$f" 2>/dev/null || true
  plutil -lint "$f"
done

echo
echo "== 4. verify the internal SSD =="
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  echo "--- $f"
  echo "  ScanPolicy    : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f")"
  echo "  HideAuxiliary : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:HideAuxiliary' "$f")"
  echo "  boot-args     : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
  echo "  Delete        : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" | tr '\n' ' ')"
  echo "  entry 0       : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Name' "$f")"
  echo "  hpet enabled  : $(/usr/libexec/PlistBuddy -c 'Print :ACPI:Add:6:Enabled' "$f")"
  echo "  block kext    : $(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Identifier' "$f")"
done

echo
echo "== 5. verify the stick (must stay GPU-free) =="
for f in /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOSOC/EFI/BOOT/config.plist; do
  echo "--- $f"
  echo "  boot-args     : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
  echo "  nvfb=1 count  : $(grep -c 'nvfb=1' "$f" || true)"
  echo "  nvaccel count : $(grep -c 'nvaccel=1' "$f" || true)"
  echo "  amfi count    : $(grep -c 'amfi=0x80' "$f" || true)"
  echo "  ScanPolicy    : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f")"
done

echo
echo "== 6. refresh the stick's baseline copies =="
mkdir -p /Volumes/MACOS-SETUP/safe-baseline
cp /Volumes/MACOSOC/EFI/OC/config.plist   /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist
cp /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist
ls -l /Volumes/MACOS-SETUP/safe-baseline/

echo
echo "== 7. unmount + fsck the internal ESP (a dirty FAT stops OpenCore logging) =="
umount /private/tmp/efi 2>&1 || true
fsck_msdos -y /dev/disk0s1 2>&1 | tail -2

echo
echo "== 8. reboot into the GPU test =="
sleep 2
shutdown -r now
