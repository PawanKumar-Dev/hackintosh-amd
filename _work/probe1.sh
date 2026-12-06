echo "=== identity ==="
whoami; hostname; date
echo
echo "=== boot-args ==="
sysctl -n kern.bootargs
echo
echo "=== driver ==="
cat /Library/NullMoth/driver-version 2>&1
ls -l /Library/NullMoth/ 2>&1 | head -20
echo
echo "=== /Library/Extensions ==="
ls /Library/Extensions 2>&1
echo
echo "=== /Library/GPUBundles ==="
ls /Library/GPUBundles 2>&1
ls -l /Library/GPUBundles/nvmtl-allow.txt 2>&1
echo
echo "=== kextstat (nvidia) ==="
kextstat 2>/dev/null | grep -i -E 'nvm|nvidia' || echo "(none loaded yet - reboot needed)"
echo
echo "=== volumes ==="
ls /Volumes 2>&1
echo
echo "=== stick configs: boot-args ==="
for f in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  echo "--- $f"
  /usr/libexec/PlistBuddy -c "Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args" "$f" 2>&1
  echo "  nvfb=1 count: $(grep -c 'nvfb=1' "$f" 2>/dev/null)"
done
echo
echo "=== diskutil list ==="
diskutil list 2>&1
echo
echo "=== disk0 info ==="
diskutil info disk0 2>&1 | head -20
echo
echo "=== disk0s1 info ==="
diskutil info disk0s1 2>&1 | head -25
echo
echo "=== newest opencore logs on stick ==="
ls -t /Volumes/MACOSOC/opencore-*.txt 2>/dev/null | head -3
echo
echo "=== 1401 app / nullmoth state ==="
ls -l /Applications 2>/dev/null | grep -i -E 'nullmoth|1401'
ls -l /Library/NullMoth/backup-* -d 2>/dev/null
echo
echo "=== wifi ==="
networksetup -getairportnetwork en1 2>&1
ifconfig en1 2>&1 | grep 'inet '
