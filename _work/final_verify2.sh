G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "############ 1. LIVE SESSION ############"
echo "  boot-path : $(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>&1 | tr -d '\000')"
echo "  boot-args: $(sysctl -n kern.bootargs)"
echo "  flag     : $(nvram $G:nullmoth-remove 2>&1 | tr -d '\000' | head -1)"
echo
echo "############ 2. DRIVER ############"
echo "  driver-version: $(cat /Library/NullMoth/driver-version 2>&1)"
kmutil showloaded --list-only 2>/dev/null | grep -i nullmoth | sed 's/^/  /'
echo "  display:"
system_profiler SPDisplaysDataType 2>/dev/null | sed 's/^/    /'
echo
echo "############ 3. THE STICK (fallback) ############"
for f in /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOSOC/EFI/BOOT/config.plist; do
  echo "--- $f"
  echo "  boot-args    : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f" 2>&1)"
  echo "  Misc.Boot.Args: $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Args' "$f" 2>&1)"
  echo "  nvfb=1 x$(grep -c 'nvfb=1' "$f" || true)  nvaccel=1 x$(grep -c 'nvaccel=1' "$f" || true)  amfi=0x80 x$(grep -c 'amfi=0x80' "$f" || true)  nvrmsettle x$(grep -c 'nvrmsettle' "$f" || true)  ipc_control x$(grep -c 'ipc_control_port_options' "$f" || true)"
  echo "  ScanPolicy   : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f" 2>&1)"
  echo "  HideAuxiliary: $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:HideAuxiliary' "$f" 2>&1)"
  echo "  Delete list  : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" 2>&1 | tr '\n' ' ')"
  echo "  lint         : $(plutil -lint "$f" 2>&1 | sed 's/.*: //')"
done
echo "  baseline copies:"
for n in OC BOOT; do
  echo "    $n: $(cmp -s /Volumes/MACOSOC/EFI/$n/config.plist /Volumes/MACOS-SETUP/safe-baseline/$n-config.plist && echo IDENTICAL || echo DIFFER)  nvfb=1 x$(grep -c 'nvfb=1' /Volumes/MACOS-SETUP/safe-baseline/$n-config.plist || true)"
done
echo
echo "############ 4. INTERNAL SSD ESP ############"
if mount | grep -q 'on /private/tmp/efi '; then
  echo "  mounted: YES"
  for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
    echo "--- $f"
    echo "  ScanPolicy    : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ScanPolicy' "$f" 2>&1)"
    echo "  HideAuxiliary : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:HideAuxiliary' "$f" 2>&1)"
    echo "  boot-args     : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f" 2>&1)"
    echo "  Delete list   : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" 2>&1 | tr '\n' ' ')"
    echo "  entry 0       : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Name' "$f" 2>&1)"
    echo "  hpet enabled  : $(/usr/libexec/PlistBuddy -c 'Print :ACPI:Add:6:Enabled' "$f" 2>&1)"
    echo "  block kext    : $(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Identifier' "$f" 2>&1) / $(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Enabled' "$f" 2>&1)"
    echo "  Debug.Target  : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Debug:Target' "$f" 2>&1)"
    echo "  ExposeData    : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ExposeSensitiveData' "$f" 2>&1)"
    echo "  tools         : $(/usr/libexec/PlistBuddy -c 'Print :Tools:0:Name' "$f" 2>&1) | $(/usr/libexec/PlistBuddy -c 'Print :Tools:1:Name' "$f" 2>&1)"
    echo "  lint          : $(plutil -lint "$f" 2>&1 | sed 's/.*: //')"
  done
  echo "  OpenCore logs on the ESP:"
  ls -lt /tmp/efi/opencore-*.txt 2>/dev/null | head -4 || echo "    (none - ESP not mounted or no logs)"
else
  echo "  NOT mounted (the fix script unmounts it) - checking the fix script's backups instead"
  ls -lt /tmp/efi 2>/dev/null | head -3
fi
echo
echo "############ 5. GUARD STATE ############"
echo "  nullmoth-nv-starts: $(nvram nullmoth-nv-starts 2>&1 | tr -d '\000' | head -1)"
echo "  nullmoth-nv-ok    : $(nvram nullmoth-nv-ok 2>&1 | tr -d '\000' | head -1)"
echo "  bootguard log tail:"
tail -3 /Library/NullMoth/bootguard.log 2>&1 | sed 's/^/    /'
