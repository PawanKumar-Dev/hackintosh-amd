G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== is the fix script still running? ==="
ps aux | grep -i 'mcode-fix-picker' | grep -v grep || echo "(not running)"
echo
echo "=== timestamps: live stick config vs baseline copy ==="
ls -l /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist 2>&1
echo
echo "=== baseline copies' boot-args (are they stale?) ==="
for n in OC BOOT; do
  echo "  $n baseline: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" /Volumes/MACOS-SETUP/safe-baseline/$n-config.plist 2>&1)"
done
echo
echo "=== the internal ESP backups the script left behind ==="
ls -lt /tmp/efi/EFI/OC/config.plist.bak-* 2>&1 | head -5
ls -lt /tmp/efi/EFI/BOOT/config.plist.bak-* 2>&1 | head -5
ls -lt /Volumes/MACOSOC/EFI/OC/config.plist.bak-* 2>&1 | head -4
echo
echo "=== newest OpenCore log on the internal ESP: which picker did it show? ==="
L=$(ls -t /tmp/efi/opencore-*.txt 2>/dev/null | head -1)
echo "  file: $L"
grep -E 'Registering entry' "$L" | sed 's/^/  /'
echo
echo "  --- its config + NVRAM ---"
grep -E 'Loaded configuration|Deleting NVRAM 7C436110' "$L" | sed 's/^/  /'
