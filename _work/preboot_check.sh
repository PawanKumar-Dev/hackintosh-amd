echo "=== Preboot root folders (recoveryOS group vs system group) ==="
ls -1 /System/Volumes/Preboot/
echo
echo "=== looking for the recoveryOS group folder from the log (6AD8D0E2) ==="
ls -ld /System/Volumes/Preboot/6AD8D0E2-EF2D-48D7-944B-470389D3FF1F 2>&1
ls -1 /System/Volumes/Preboot/6AD8D0E2-EF2D-48D7-944B-470389D3FF1F/ 2>/dev/null | head
echo
echo "=== the system group folder (F9BDB3AC) must stay untouched ==="
ls -ld /System/Volumes/Preboot/F9BDB3AC-C66E-4A41-8464-405CFF023881 2>&1
ls -1 /System/Volumes/Preboot/F9BDB3AC-C66E-4A41-8464-405CFF023881/ 2>/dev/null | head
echo
echo "=== the stick's DMG boot folder (the external recovery entry) ==="
ls -ld /Volumes/MACOSOC/com.apple.recovery.boot 2>&1
ls -1 /Volumes/MACOSOC/com.apple.recovery.boot/ 2>/dev/null | head -6
echo
echo "=== existing .contentVisibility files ==="
for f in /System/Volumes/Preboot/*/.contentVisibility /Volumes/MACOSOC/.contentVisibility /Volumes/MACOSOC/EFI/BOOT/.contentVisibility; do
  [ -f "$f" ] && printf '%s : %s\n' "$f" "$(cat "$f")"
done
echo "(end)"
