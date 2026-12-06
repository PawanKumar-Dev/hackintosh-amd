set -e
P='PciRoot(0x0)/Pci(0x1,0x3)/Pci(0x0,0x1)/Sata(0x1,0xFFFF,0x0)/HD(2,GPT,89423B6B-C549-4958-A251-BF2FC1418D10,0x64028,0x1BEC0460)/VenMedia(BE74FCF7-0B7C-49F3-9147-01F4042E6842,A6D60DDC4C14554EA50BD8AC46B6DCF4)/\F9BDB3AC-C66E-4A41-8464-405CFF023881\System\Library\CoreServices\boot.efi'
TS=$(date +%Y%m%d-%H%M%S)

for f in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  cp "$f" "$f.bak-pathfix-$TS"
  plutil -replace Misc.Boot.Entries.0.Path -string "$P" "$f"
  plutil -remove Misc.Boot.Entries.0.Arch "$f" 2>/dev/null || true
  echo "patched: $f"
  /usr/libexec/PlistBuddy -c "Print :Misc:Boot:Entries:0" "$f"
  plutil -lint "$f"
done

echo
echo "=== re-sync baseline copies on the stick ==="
cp /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist
cp /Volumes/MACOSOC/EFI/OC/config.plist  /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist
for pair in "/Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOS-SETUP/safe-baseline/BOOT-config.plist" "/Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOS-SETUP/safe-baseline/OC-config.plist"; do
  set -- $pair
  if cmp -s "$1" "$2"; then echo "  IDENTICAL: $1"; else echo "  DIFFER: $1"; fi
done

echo
echo "=== ESP root: newest files (is OpenCore still writing logs?) ==="
ls -lt /Volumes/MACOSOC | head -8
echo
echo "=== count of opencore logs on the stick ==="
ls /Volumes/MACOSOC/opencore-*.txt 2>/dev/null | wc -l
echo
echo "=== free space on the ESP ==="
df -h /Volumes/MACOSOC | tail -2
echo
echo "=== final boot-args check on both stick configs ==="
for f in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  echo "--- $f"
  /usr/libexec/PlistBuddy -c "Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args" "$f"
  echo "  nvfb=1 count: $(grep -c 'nvfb=1' "$f" || true)"
done
echo "DONE"
