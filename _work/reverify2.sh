PASS=0; FAIL=0
ck() { if [ "$2" = "$3" ]; then echo "  PASS  $1"; PASS=$((PASS+1)); else echo "  FAIL  $1"; echo "          expected: [$2]"; echo "          actual  : [$3]"; FAIL=$((FAIL+1)); fi }
GUID="7C436110-AB2A-4BBB-A880-FE41995C9F82"
DORM="-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4"

echo "### 1. csr-active-config = 0x0A43 (bytes 43 0A 00 00, PlistBuddy adds a trailing newline) ###"
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  hex=$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$GUID:csr-active-config" "$f" | xxd -p | tr -d '\n' | cut -c1-8)
  ck "csr $f" "430a0000" "$hex"
done

echo
echo "### 2. AMFIPass present in Kernel:Add (count must be >= 1) ###"
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  n=$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Add' "$f" | grep -c 'AMFIPass.kext')
  ck "AMFIPass count $f" "OK" "$([ "$n" -ge 1 ] && echo OK || echo "MISSING($n)")"
  en=$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Add' "$f" | grep -A2 'AMFIPass.kext' | grep -c 'true')
  ck "AMFIPass enabled $f" "OK" "$([ "$en" -ge 1 ] && echo OK || echo "DISABLED($en)")"
  for k in Lilu WhateverGreen VirtualSMC AppleALC; do
    n=$(/usr/libexec/PlistBuddy -c 'Print :Kernel:Add' "$f" | grep -c "$k.kext")
    ck "$k in Kernel:Add $f" "OK" "$([ "$n" -ge 1 ] && echo OK || echo "MISSING($n)")"
  done
done

echo
echo "### 3. custom entry path separators (single backslash, no forward slash) ###"
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  P=$(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Path' "$f")
  echo "  path = $P"
  bs=$(printf '%s' "$P" | grep -c 'CoreServices\\boot.efi')
  ck "backslash form present $f" "OK" "$([ "$bs" -ge 1 ] && echo OK || echo "NO-BACKSLASH($bs)")"
  fs=$(printf '%s' "$P" | grep -c 'CoreServices/boot.efi')
  ck "no forward-slash form $f" "OK" "$([ "$fs" -eq 0 ] && echo OK || echo "FORWARD-SLASH($fs)")"
  has=$(printf '%s' "$P" | grep -c 'F9BDB3AC-C66E-4A41-8464-405CFF023881')
  ck "preboot UUID present $f" "OK" "$([ "$has" -ge 1 ] && echo OK || echo "NO-UUID($has)")"
  has=$(printf '%s' "$P" | grep -c 'DF07E8EC-4435-43CC-B9BC-97D89DC45A54')
  ck "disk0s1 partition UUID present $f" "OK" "$([ "$has" -ge 1 ] && echo OK || echo "NO-UUID($has)")"
done

echo
echo "### 4. NVRAM.Delete lists (count must be >= 1 each) ###"
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  for k in boot-args csr-active-config ForceDisplayRotationInEFI; do
    n=$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$GUID" "$f" | grep -c "$k")
    ck "Delete has $k $f" "OK" "$([ "$n" -ge 1 ] && echo OK || echo "MISSING($n)")"
  done
done

echo
echo "### 5. internal ESP actually mounted ###"
echo "  mount line: $(mount | grep efi)"
n=$(mount | grep -c 'efi')
ck "ESP mount present" "OK" "$([ "$n" -ge 1 ] && echo OK || echo "NOT-MOUNTED($n)")"

echo
echo "### 6. stick live config vs its own baseline copy (explicit paths) ###"
if cmp -s /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist; then echo "  PASS  BOOT == baseline"; PASS=$((PASS+1)); else echo "  FAIL  BOOT != baseline"; FAIL=$((FAIL+1)); fi
if cmp -s /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist; then echo "  PASS  OC == baseline"; PASS=$((PASS+1)); else echo "  FAIL  OC != baseline"; FAIL=$((FAIL+1)); fi

echo
echo "### 7. live boot-args, whitespace-normalised ###"
live=$(sysctl -n kern.bootargs | sed 's/[[:space:]]*$//')
ck "live boot-args dormant" "$DORM" "$live"

echo
echo "### 8. boot script hygiene ###"
ck "file type" "ASCII" "$(file -b /Users/pk/mcode-gpu-boot.sh | cut -d, -f1)"
ck "BOM absent" "OK" "$([ "$(head -c3 /Users/pk/mcode-gpu-boot.sh | xxd -p)" != "efbbbf" ] && echo OK || echo BOM)"
ck "CR absent" "OK" "$(grep -c $'\r' /Users/pk/mcode-gpu-boot.sh | grep -q '^0$' && echo OK || echo HAS-CR)"

echo
echo "================================================"
echo " PASS: $PASS    FAIL: $FAIL"
echo "================================================"
