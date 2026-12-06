G="7C436110-AB2A-4BBB-A880-FE41995C9F82"

echo "=== 1. read back the patched configs from the ESP ==="
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  echo "--- $f"
  plutil -lint "$f"
  echo "  Delete: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f" | tr '\n' ' ')"
  echo "  args  : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
done

echo
echo "=== 2. recover daemon: is it armed? (it would delete the driver if the flag is set at boot) ==="
ls -l /Library/LaunchDaemons/com.nullmoth.recover.plist 2>&1
ls -l /Library/NullMoth/nullmoth-recover.sh 2>&1
launchctl list 2>/dev/null | grep -i nullmoth || echo "(no nullmoth launchd jobs loaded)"

echo
echo "=== 3. try clearing the flag WITHOUT sudo ==="
nvram -d "$G:nullmoth-remove" 2>&1 | tr -d '\000'
echo "  now: $(nvram $G:nullmoth-remove 2>&1 | tr -d '\000')"

echo
echo "=== 4. current flag state (authoritative) ==="
nvram $G:nullmoth-remove 2>&1 | tr -d '\000'
echo
echo "DONE"
