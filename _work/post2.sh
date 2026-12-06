echo "=== kernel boot guard (must be absent = the display came up) ==="
nvram nullmoth-nv-starts 2>&1 | tr -d '\000'
echo "  nv-ok marker: $(nvram nullmoth-nv-ok 2>/dev/null | tr -d '\000')"
echo
echo "=== the stick is still pristine (Rule 1) ==="
echo "  boot-args: $(/usr/libexec/PlistBuddy -c 'Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args' /Volumes/MACOSOC/EFI/BOOT/config.plist)"
echo "  nvfb=1 count: $(grep -c 'nvfb=1' /Volumes/MACOSOC/EFI/BOOT/config.plist || true)"
echo "  stick == baseline: $(cmp -s /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist && echo IDENTICAL || echo DIFFER)"
echo
echo "=== BAR / VRAM / scanout detail from the kernel ==="
log show --last 25m --style compact --predicate 'process == "kernel"' 2>/dev/null | grep -i -E 'bar1|BARS|VRAM|scanout|rm_init|PASS 1|gsp' | tail -18
echo
echo "=== display ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -E 'Chipset|VRAM|Metal|Resolution|UI Looks|Main Display'
echo
echo "=== the 1401 app: does it manage the internal SSD config now? ==="
ls -l /Library/NullMoth/state* 2>/dev/null || echo "(no app state file)"
echo
echo "=== volumes still mounted ==="
ls /Volumes
