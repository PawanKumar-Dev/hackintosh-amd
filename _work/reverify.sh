PASS=0; FAIL=0
ck() { # ck "label" "expected" "actual"
  if [ "$2" = "$3" ]; then echo "  PASS  $1"; PASS=$((PASS+1));
  else echo "  FAIL  $1"; echo "          expected: $2"; echo "          actual  : $3"; FAIL=$((FAIL+1)); fi
}
has() { # has "label" "needle" "haystack"
  case "$3" in *"$2"*) echo "  PASS  $1"; PASS=$((PASS+1));; *) echo "  FAIL  $1 (missing: $2)"; FAIL=$((FAIL+1));; esac
}
hasnt() {
  case "$3" in *"$2"*) echo "  FAIL  $1 (found: $2)"; FAIL=$((FAIL+1));; *) echo "  PASS  $1"; PASS=$((PASS+1));; esac
}

GPU="-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 nvrmsettle=10000"
DORM="-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4"
GUID="7C436110-AB2A-4BBB-A880-FE41995C9F82"

echo "############ A. INTERNAL SSD ESP (/tmp/efi) - the GPU experiment surface ############"
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  echo "--- $f"
  ck "plutil lint" "OK" "$(plutil -lint "$f" 2>&1 | sed 's/.*: //')"
  ck "boot-args" "$GPU" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$GUID:boot-args" "$f")"
  ck "csr bytes" "430a0000" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$GUID:csr-active-config" "$f" | xxd -p | tr -d '\n')"
  hasnt "no nv_disable=1" "nv_disable=1" "$(cat "$f")"
  ck "Kernel.Block id" "com.apple.iokit.IONDRVSupport" "$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Identifier' "$f")"
  ck "Kernel.Block strategy" "Exclude" "$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Strategy' "$f")"
  ck "Kernel.Block enabled" "true" "$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Enabled' "$f")"
  ck "AMFIPass in Kernel:Add" "AMFIPass.kext" "$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Add' "$f" | grep -c 'AMFIPass.kext' | sed 's/^0$/NO-AMFIPASS/')"
  ck "SSDT-HPET disabled" "false" "$(/usr/libexec/PlistBuddy -c 'Print :ACPI:Add:6:Enabled' "$f")"
  ck "custom entry name" "macOS 15 (internal SSD)" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Name' "$f")"
  ck "entry uses backslashes" "YES" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Path' "$f" | grep -c 'CoreServices\\\\boot.efi')"
  ck "entry has no forward-slash file part" "NO" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Path' "$f" | grep -c 'CoreServices/boot.efi')"
  ck "Debug.Target" "67" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Debug:Target' "$f")"
  ck "ExposeSensitiveData" "7" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ExposeSensitiveData' "$f")"
  ck "PickerMode" "Builtin" "$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:PickerMode' "$f")"
  ck "NVRAM.Delete has boot-args" "YES" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$GUID" "$f" | grep -c 'boot-args')"
  ck "NVRAM.Delete has csr-active-config" "YES" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$GUID" "$f" | grep -c 'csr-active-config')"
  ck "ProvideCurrentCpuInfo" "true" "$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Quirks:ProvideCurrentCpuInfo' "$f")"
  ck "tool: Remove NVIDIA driver" "Remove NVIDIA driver" "$(/usr/libexec/PlistBuddy -c 'Print :Tools:0:Name' "$f")"
  ck "tool: once" "Start once without NVIDIA driver" "$(/usr/libexec/PlistBuddy -c 'Print :Tools:1:Name' "$f")"
done
echo "--- ESP binaries / files"
ck "OpenCore.efi size" "872448" "$(stat -f%z /tmp/efi/EFI/OC/OpenCore.efi)"
ck "BOOTx64.efi size" "872448" "$(stat -f%z /tmp/efi/EFI/BOOT/BOOTx64.efi)"
if cmp -s /tmp/efi/EFI/OC/OpenCore.efi /tmp/efi/EFI/BOOT/BOOTx64.efi; then echo "  PASS  OpenCore.efi == BOOTx64.efi"; PASS=$((PASS+1)); else echo "  FAIL  binaries differ"; FAIL=$((FAIL+1)); fi
ck "NullMothSafe.efi present" "YES" "$([ -f /tmp/efi/EFI/OC/Tools/NullMothSafe.efi ] && echo YES || echo NO)"
ck "AMFIPass.kext on ESP" "YES" "$([ -d /tmp/efi/EFI/OC/Kexts/AMFIPass.kext ] && echo YES || echo NO)"
ck "GPU config backups on ESP" "YES" "$(ls /tmp/efi/EFI/OC/config.plist.bak-gpu-* >/dev/null 2>&1 && echo YES || echo NO)"
ck "ESP mounted" "YES" "$(mount | grep -q 'on /tmp/efi ' && echo YES || echo NO)"

echo
echo "############ B. USB STICK - fallback, must stay GPU-free ############"
for f in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  echo "--- $f"
  ck "plutil lint" "OK" "$(plutil -lint "$f" 2>&1 | sed 's/.*: //')"
  ck "boot-args dormant" "$DORM" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$GUID:boot-args" "$f")"
  for bad in nvfb=1 nvaccel=1 nvfbheads amfi_get_out_of_my_way amfi=0x80 nvrmsettle ipc_control_port_options; do
    hasnt "no $bad" "$bad" "$(cat "$f")"
  done
  ck "baseline identical" "IDENTICAL" "$(cmp -s "$f" "/Volumes/MACOS-SETUP/safe-baseline/$(basename $(dirname $(dirname "$f")))-config.plist" && echo IDENTICAL || echo DIFFER)"
done

echo
echo "############ C. DRIVER 3.2 on the Mac ############"
ck "driver-version" "3.2" "$(cat /Library/NullMoth/driver-version 2>/dev/null)"
ck "os-major" "15" "$(cat /Library/NullMoth/os-major 2>/dev/null)"
ck "firmware" "620.70.06" "$(ls /Library/NullMoth/nvfw/nvidia 2>/dev/null)"
for k in NVRM NVAccel NVRMFB NVRMAGDC; do
  ck "kext $k" "YES" "$([ -d /Library/Extensions/$k.kext ] && echo YES || echo NO)"
done
ck "NVMTLDriver.bundle" "YES" "$([ -d /Library/GPUBundles/NVMTLDriver.bundle ] && echo YES || echo NO)"
ck "nvmtl-allow.txt mode" "644" "$(stat -f%Lp /Library/GPUBundles/nvmtl-allow.txt)"
ck "nvmtl-allow.txt owner" "root:wheel" "$(stat -f%Su:%Sg /Library/GPUBundles/nvmtl-allow.txt)"

echo
echo "############ D. CURRENT SESSION (must still be safe/dormant) ############"
ck "live boot-args dormant" "$DORM" "$(sysctl -n kern.bootargs)"
ck "live boot-path = stick (last boot)" "YES" "$(nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>/dev/null | grep -q '1E7423D2' && echo YES || echo NO)"

echo
echo "############ E. BOOT SCRIPT about to run ############"
ck "script exists" "YES" "$([ -f /Users/pk/mcode-gpu-boot.sh ] && echo YES || echo NO)"
ck "fsck stick disk2s2" "YES" "$(grep -q '/dev/disk2s2' /Users/pk/mcode-gpu-boot.sh && echo YES || echo NO)"
ck "fsck internal disk0s1" "YES" "$(grep -q '/dev/disk0s1' /Users/pk/mcode-gpu-boot.sh && echo YES || echo NO)"
ck "reboot" "YES" "$(grep -q 'shutdown -r now' /Users/pk/mcode-gpu-boot.sh && echo YES || echo NO)"
ck "no CRLF in script" "NO" "$(grep -c $'\r' /Users/pk/mcode-gpu-boot.sh 2>/dev/null || echo 0)"
ck "no BOM in script" "NO" "$(head -c3 /Users/pk/mcode-gpu-boot.sh | xxd -p | grep -c 'efbbbf')"

echo
echo "================================================"
echo " PASS: $PASS    FAIL: $FAIL"
echo "================================================"
