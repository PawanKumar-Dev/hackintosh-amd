G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
P=0; F=0
ck() { if [ "$2" = "$3" ]; then echo "  PASS  $1"; P=$((P+1)); else echo "  FAIL  $1"; echo "         expected: [$2]"; echo "         actual  : [$3]"; F=$((F+1)); fi; }
ckhas() { case "$3" in *"$2"*) echo "  PASS  $1"; P=$((P+1));; *) echo "  FAIL  $1 (missing $2)"; F=$((F+1));; esac; }
cknot() { case "$3" in *"$2"*) echo "  FAIL  $1 (found $2)"; F=$((F+1));; *) echo "  PASS  $1"; P=$((P+1));; esac; }

echo "### 1. driver-off triggers: only the NVRAM flag may be set ###"
echo "  flag nullmoth-remove : $(nvram $G:nullmoth-remove 2>&1 | tr -d '\000')"
ck "flag is set (we clear it)" "SET" "$(nvram $G:nullmoth-remove 2>/dev/null | tr -d '\000' | grep -q 'nullmoth-remove' && echo SET || echo UNSET)"
cknot "boot-args have no -nvoff" "-nvoff" "$(sysctl -n kern.bootargs)"
ck "guard counter absent (guard not tripped)" "ABSENT" "$(nvram nullmoth-nv-starts 2>&1 | grep -q 'not found' && echo ABSENT || echo PRESENT)"
ck "guard ok marker" "1" "$(nvram nullmoth-nv-ok 2>/dev/null | tr -d '\000' | awk '{print $2}')"
echo "  root latch: $(ioreg -l -w0 -c IORegistryEntry 2>/dev/null | grep -m1 nullmoth-guard-off-this-boot)"
cknot "root latch says driver NOT off" "nullmoth-guard-off-this-boot\" = No" "$(ioreg -l -w0 2>/dev/null | grep -m1 nullmoth-guard-off-this-boot)"

echo
echo "### 2. driver 3.2 files intact ###"
ck "driver-version" "3.2" "$(cat /Library/NullMoth/driver-version 2>/dev/null)"
for k in NVRM NVAccel NVRMFB NVRMAGDC; do
  ck "kext $k present" "YES" "$([ -d /Library/Extensions/$k.kext ] && echo YES || echo NO)"
done
ck "NVMTLDriver.bundle" "YES" "$([ -d /Library/GPUBundles/NVMTLDriver.bundle ] && echo YES || echo NO)"
ck "nvmtl bundle" "YES" "$([ -d /Library/GPUBundles/nvmtl ] && echo YES || echo NO)"
ck "allow file mode" "644" "$(stat -f%Lp /Library/GPUBundles/nvmtl-allow.txt 2>/dev/null)"
ck "allow file owner" "root:wheel" "$(stat -f%Su:%Sg /Library/GPUBundles/nvmtl-allow.txt 2>/dev/null)"
ck "firmware" "620.70.06" "$(ls /Library/NullMoth/nvfw/nvidia 2>/dev/null)"
ck "AuxKC present" "YES" "$([ -f /Library/KernelCollections/AuxiliaryKernelExtensions.kc ] && echo YES || echo NO)"

echo
echo "### 3. internal SSD ESP contents ###"
ck "ESP mounted" "YES" "$(mount | grep -q 'on /private/tmp/efi ' && echo YES || echo NO)"
ck "OpenCore.efi size" "872448" "$(stat -f%z /tmp/efi/EFI/OC/OpenCore.efi 2>/dev/null)"
ck "BOOTx64.efi size" "872448" "$(stat -f%z /tmp/efi/EFI/BOOT/BOOTx64.efi 2>/dev/null)"
if cmp -s /tmp/efi/EFI/OC/OpenCore.efi /tmp/efi/EFI/BOOT/BOOTx64.efi 2>/dev/null; then echo "  PASS  binaries identical"; P=$((P+1)); else echo "  FAIL  binaries differ"; F=$((F+1)); fi
ck "NullMothSafe.efi on ESP" "YES" "$([ -f /tmp/efi/EFI/OC/Tools/NullMothSafe.efi ] && echo YES || echo NO)"
ck "AMFIPass.kext on ESP" "YES" "$([ -d /tmp/efi/EFI/OC/Kexts/AMFIPass.kext ] && echo YES || echo NO)"
ck "backup of pre-patch config" "YES" "$(ls /tmp/efi/EFI/OC/config.plist.bak-gpu-* >/dev/null 2>&1 && echo YES || echo NO)"

echo
echo "### 4. reboot script staged and intact ###"
ck "script exists" "YES" "$([ -f /Users/pk/mcode-gpu-reboot.sh ] && echo YES || echo NO)"
ck "script sha256" "5e7c294b3babed06cfc243800780eaf1065340cf2e3535a3dc21d31e91b75939" "$(shasum -a 256 /Users/pk/mcode-gpu-reboot.sh | awk '{print $1}')"
ckhas "script clears the flag" "nvram -d" "$(cat /Users/pk/mcode-gpu-reboot.sh)"
ckhas "script fsck's the ESP" "fsck_msdos" "$(cat /Users/pk/mcode-gpu-reboot.sh)"
ckhas "script reboots" "shutdown -r now" "$(cat /Users/pk/mcode-gpu-reboot.sh)"
ck "script has no CR" "NO" "$(grep -c $'\r' /Users/pk/mcode-gpu-reboot.sh 2>/dev/null | grep -q '^0$' && echo NO || echo YES)"

echo
echo "### 5. stick fallback still intact ###"
ck "stick ESP mounted" "YES" "$(mount | grep -q 'MACOSOC' && echo YES || echo NO)"
ck "stick BOOT config lints" "OK" "$(plutil -lint /Volumes/MACOSOC/EFI/BOOT/config.plist 2>&1 | sed 's/.*: //')"
ck "stick OC config lints" "OK" "$(plutil -lint /Volumes/MACOSOC/EFI/OC/config.plist 2>&1 | sed 's/.*: //')"
ck "stick boot-args dormant" "-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4" "$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" /Volumes/MACOSOC/EFI/BOOT/config.plist)"
ck "stick == its baseline copy" "IDENTICAL" "$(cmp -s /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist && echo IDENTICAL || echo DIFFER)"
ck "stick == OC baseline copy" "IDENTICAL" "$(cmp -s /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist && echo IDENTICAL || echo DIFFER)"
ck "stick baseline has no nvfb" "0" "$(grep -c 'nvfb=1' /Volumes/MACOSOC/EFI/BOOT/config.plist || true)"

echo
echo "================================================"
echo " PASS: $P    FAIL: $F"
echo "================================================"
