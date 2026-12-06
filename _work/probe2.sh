set -e
BASE=/Volumes/MACOS-SETUP/safe-baseline
mkdir -p "$BASE"
cp /Volumes/MACOSOC/EFI/BOOT/config.plist "$BASE/BOOT-config.plist"
cp /Volumes/MACOSOC/EFI/OC/config.plist  "$BASE/OC-config.plist"
cp /Users/pk/restore-stick-safe.sh "$BASE/restore-stick-safe.sh"
echo "--- safe-baseline on the stick ---"
ls -l "$BASE"
echo
echo "--- sanity: baseline must carry no nvfb=1 ---"
for f in "$BASE/BOOT-config.plist" "$BASE/OC-config.plist"; do
  printf '%s : nvfb=1 x%s\n' "$f" "$(grep -c 'nvfb=1' "$f" || true)"
done
echo
echo "--- also keep a copy of the restore script next to the data payload ---"
cp /Users/pk/restore-stick-safe.sh /Volumes/MACOS-SETUP/restore-stick-safe.sh
ls -l /Volumes/MACOS-SETUP/restore-stick-safe.sh
echo
echo "--- disk0s1 mount state ---"
diskutil info disk0s1 | grep -E 'Mounted|Volume Name|File System Personality|Device Node'
echo
echo "--- is the internal ESP reachable at all? ---"
mount | grep -i disk0s1 || echo "(disk0s1 not mounted)"
ls /tmp/efi 2>/dev/null || echo "(no /tmp/efi)"
echo "DONE"
