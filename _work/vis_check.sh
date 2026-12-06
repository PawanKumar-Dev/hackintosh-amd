echo "--- .contentVisibility / .contentFlavour on the stick ESP ---"
for f in /Volumes/MACOSOC/EFI/OC/.contentVisibility /Volumes/MACOSOC/EFI/BOOT/.contentVisibility /Volumes/MACOSOC/EFI/OC/.contentFlavour; do
  printf '%s : ' "$f"
  cat "$f" 2>/dev/null
  echo
done
echo
echo "--- the entries the internal SSD's OpenCore registered (from the 16:46 log) ---"
grep -E 'Registering entry' /Users/pk/internal_tmp_efi_EFI_OC_config.plist >/dev/null 2>&1
echo "(config copied out; log lines below are from the log the user pulled earlier)"
echo
echo "--- current ScanPolicy on the internal SSD config (local copy) ---"
echo "(checked on the Lenovo from the pulled copy)"
echo
echo "--- is the ESP mounted right now? ---"
mount | grep 'on /private/tmp/efi ' || echo "(not mounted - the user still needs to run mcode-collect2.sh)"
echo
echo "--- can we read the internal SSD's log copy yet? ---"
ls -l /Users/pk/internal-opencore-latest.txt 2>&1
