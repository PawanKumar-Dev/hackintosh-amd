G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== 1. the stick's fallback (must stay GPU-free, -nvoff present) ==="
for f in /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOSOC/EFI/BOOT/config.plist; do
  echo "--- $f"
  echo "  boot-args: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
  echo "  GPU values present: nvfb=1 x$(grep -c 'nvfb=1' "$f" || true) nvaccel=1 x$(grep -c 'nvaccel=1' "$f" || true) amfi=0x80 x$(grep -c 'amfi=0x80' "$f" || true) nvrmsettle x$(grep -c 'nvrmsettle' "$f" || true) ipc_control x$(grep -c 'ipc_control_port_options' "$f" || true)"
  echo "  ScanPolicy=$(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f")  HideAuxiliary=$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:HideAuxiliary' "$f")"
  echo "  Delete: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" | tr '\n' ' ')"
done
echo
echo "=== 2. the stick's baseline copies on the stick ==="
for n in OC BOOT; do
  printf '  %-4s : ' "$n"
  if cmp -s /Volumes/MACOSOC/EFI/$n/config.plist /Volumes/MACOS-SETUP/safe-baseline/$n-config.plist; then echo "IDENTICAL to live"; else echo "DIFFER from live"; echo "        baseline args: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" /Volumes/MACOS-SETUP/safe-baseline/$n-config.plist 2>&1)"; fi
done
echo
echo "=== 3. driver + guard ==="
echo "  driver-version: $(cat /Library/NullMoth/driver-version)"
echo "  nullmoth-nv-starts: $(nvram nullmoth-nv-starts 2>&1 | tr -d '\000' | head -1)"
echo "  nullmoth-nv-ok    : $(nvram nullmoth-nv-ok 2>&1 | tr -d '\000' | head -1)"
echo "  kexts: $(kmutil showloaded --list-only 2>/dev/null | grep -c nullmoth) nullmoth kexts loaded"
echo
echo "=== 4. the internal ESP (mounted?) and its OpenCore logs ==="
mount | grep 'on /private/tmp/efi ' || echo "  (not mounted)"
ls -lt /tmp/efi/opencore-*.txt 2>/dev/null | head -3 || echo "  (no logs visible)"
echo
echo "=== 5. the driver is really driving the display ==="
ioreg -l -w0 2>/dev/null | grep -o -E 'NVRMNVDAFramebuffer|IONDRVFramebuffer|NVRMBootFB' | sort | uniq -c
log show --last 10m --style compact --predicate 'process == "kernel"' 2>/dev/null | grep -i -E 'NVRMFBClaim|IOFramebuffer match category' | head -3
echo
echo "=== 6. Wi-Fi + SSH ==="
ifconfig en1 2>/dev/null | grep 'inet ' | sed 's/^/  /'
