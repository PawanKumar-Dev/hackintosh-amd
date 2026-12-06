G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
P=0; F=0
ck() { if [ "$2" = "$3" ]; then echo "  PASS  $1"; P=$((P+1)); else echo "  FAIL  $1"; echo "         expected: [$2]"; echo "         actual  : [$3]"; F=$((F+1)); fi; }
ckh() { case "$3" in *"$2"*) echo "  PASS  $1"; P=$((P+1));; *) echo "  FAIL  $1 (missing $2)"; F=$((F+1));; esac; }

echo "### internal SSD configs, read back from the ESP ###"
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  echo "--- $f"
  ck "plutil lint" "OK" "$(plutil -lint "$f" 2>&1 | sed 's/.*: //')"
  ck "ScanPolicy = 3" "3" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f")"
  ck "boot-args" "-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 nvrmsettle=10000" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
  ck "Delete list" "Array {     boot-args     ForceDisplayRotationInEFI     csr-active-config     nullmoth-remove } " "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" | tr '\n' ' ')"
  ck "custom entry name" "macOS 15 (internal SSD)" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Name' "$f")"
  ck "custom entry enabled" "true" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Enabled' "$f")"
  ck "hpet disabled" "false" "$(/usr/libexec/PlistBuddy -c 'Print :ACPI:Add:6:Enabled' "$f")"
  ck "block kext" "com.apple.iokit.IONDRVSupport" "$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Identifier' "$f")"
  ck "Debug.Target" "67" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Debug:Target' "$f")"
  ck "ExposeSensitiveData" "7" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ExposeSensitiveData' "$f")"
  ck "tool 0" "Remove NVIDIA driver" "$(/usr/libexec/PlistBuddy -c 'Print :Tools:0:Name' "$f")"
  ck "tool 1" "Start once without NVIDIA driver" "$(/usr/libexec/PlistBuddy -c 'Print :Tools:1:Name' "$f")"
  ck "Timeout" "120" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Timeout' "$f")"
done

echo
echo "### the STICK must be untouched ###"
ck "stick boot-args dormant" "-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" /Volumes/MACOSOC/EFI/BOOT/config.plist)"
ck "stick ScanPolicy untouched" "0" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' /Volumes/MACOSOC/EFI/BOOT/config.plist)"
ck "stick nvfb=1 count" "0" "$(grep -c 'nvfb=1' /Volumes/MACOSOC/EFI/BOOT/config.plist || true)"
ck "stick == baseline" "IDENTICAL" "$(cmp -s /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist && echo IDENTICAL || echo DIFFER)"

echo
echo "================================================"
echo " PASS: $P    FAIL: $F"
echo "================================================"
