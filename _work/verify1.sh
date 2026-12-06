echo "=== 1. which OpenCore booted this session? ==="
nvram -p 2>/dev/null | grep -i "boot-path" || echo "(no boot-path var in NVRAM)"
echo
echo "=== 2. live + NVRAM boot-args ==="
sysctl -n kern.bootargs
echo "--- raw NVRAM ---"
nvram boot-args 2>&1 | tr -d '\000' | head -2
echo
echo "=== 3. 1401 app state dir ==="
ls -la /Library/NullMoth/state 2>&1
for f in /Library/NullMoth/state/*; do
  echo "--- $f"; head -c 500 "$f" 2>/dev/null; echo
done 2>/dev/null
echo
echo "=== 4. kext approval state ==="
systemextensionsctl list 2>&1 | head -15
echo "--- policy db greps for our kexts ---"
plutil -p /var/db/SystemPolicyConfiguration/Extensions 2>/dev/null | grep -i -E 'NVRM|NVAccel|NVRMFB|NVRMAGDC' | head -20 || echo "(none / not readable)"
echo
echo "=== 5. driver install facts ==="
cat /Library/NullMoth/driver-version
cat /Library/NullMoth/os-major
ls /Library/NullMoth/nvfw/nvidia
ls -l /Library/GPUBundles/nvmtl-allow.txt
ls -ld /Library/GPUBundles/nvmtl /Library/GPUBundles/NVMTLDriver.bundle
echo "--- backup of the previous state ---"
ls /Library/NullMoth/backup-20261205-222536.x0DUFJ
echo
echo "=== 6. stick integrity: live vs baseline ==="
for pair in "/Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist" "/Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist"; do
  set -- $pair
  if cmp -s "$1" "$2"; then echo "  IDENTICAL: $1"; else echo "  DIFFER:    $1"; fi
done
echo
echo "=== 7. stick OpenCore binaries + tree ==="
ls -l /Volumes/MACOSOC/EFI/OC/OpenCore.efi /Volumes/MACOSOC/EFI/BOOT/BOOTx64.efi
ls /Volumes/MACOSOC/EFI/OC/Tools/
echo "kexts:"; ls /Volumes/MACOSOC/EFI/OC/Kexts/ | tr '\n' ' '; echo
echo
echo "=== 8. plist lint on both stick configs ==="
plutil -lint /Volumes/MACOSOC/EFI/BOOT/config.plist
plutil -lint /Volumes/MACOSOC/EFI/OC/config.plist
echo
echo "=== 9. AMFIPass in Kernel:Add? ==="
/usr/libexec/PlistBuddy -c "Print :Kernel:Add" /Volumes/MACOSOC/EFI/OC/config.plist 2>&1 | grep -i -E 'BundlePath|Enabled' | head -30
echo
echo "=== 10. custom entry path as stored ==="
/usr/libexec/PlistBuddy -c "Print :Misc:Boot:Entries:0" /Volumes/MACOSOC/EFI/BOOT/config.plist 2>&1
echo "DONE"
