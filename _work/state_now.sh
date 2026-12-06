G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== 1. driver state (files must still be there) ==="
cat /Library/NullMoth/driver-version 2>&1
ls /Library/Extensions/ 2>&1 | tr '\n' ' '; echo
ls /Library/GPUBundles/ 2>&1 | tr '\n' ' '; echo
ls /Library/NullMoth/nvfw/nvidia 2>&1
echo
echo "=== 2. the NVRAM flag (set by the picker tool) ==="
nvram $G:nullmoth-remove 2>&1 | tr -d '\000'
echo
echo "=== 3. the STICK's config: did the tool write -nvoff into it? ==="
for f in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  echo "--- $f"
  echo "  boot-args: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f" 2>&1)"
  echo "  Delete   : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" 2>&1 | tr '\n' ' ')"
  echo "  ScanPolicy: $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f" 2>&1)"
done
echo
echo "=== 4. the INTERNAL SSD's config (the one to fix) ==="
for f in /tmp/efi/EFI/BOOT/config.plist /tmp/efi/EFI/OC/config.plist; do
  echo "--- $f  (mounted: $(mount | grep -c 'on /private/tmp/efi '))"
  echo "  ScanPolicy  : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f" 2>&1)"
  echo "  HideAuxiliary: $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:HideAuxiliary' "$f" 2>&1)"
  echo "  boot-args   : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f" 2>&1)"
done
echo
echo "=== 5. is the internal ESP mounted right now? ==="
mount | grep 'efi' || echo "(not mounted - the fix script mounts it)"
echo
echo "=== 6. volumes ==="
ls /Volumes
