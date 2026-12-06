set -u
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"

echo "=== is the internal ESP still mounted? ==="
mount | grep 'on /private/tmp/efi ' || { echo "NOT MOUNTED"; exit 2; }

echo
echo "=== current Delete list (internal) ==="
/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" /tmp/efi/EFI/OC/config.plist

echo
echo "=== add nullmoth-remove to NVRAM.Delete (upstream 1401 behaviour) ==="
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  cp "$f" "$f.bak-rmflag-$(date +%Y%m%d-%H%M%S)"
  /usr/libexec/PlistBuddy -c "Delete :NVRAM:Delete:$G" "$f"
  /usr/libexec/PlistBuddy -c "Add :NVRAM:Delete:$G array" "$f"
  for k in boot-args ForceDisplayRotationInEFI csr-active-config nullmoth-remove; do
    /usr/libexec/PlistBuddy -c "Add :NVRAM:Delete:$G string $k" "$f"
  done
  echo "--- $f"
  /usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f"
  plutil -lint "$f"
done

echo
echo "=== verify boot-args untouched and correct ==="
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  echo "--- $f"
  /usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f"
  echo "  hpet enabled: $(/usr/libexec/PlistBuddy -c 'Print :ACPI:Add:6:Enabled' "$f")"
  echo "  block: $(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Identifier' "$f") / $(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Enabled' "$f")"
done

echo
echo "=== the STICK must stay untouched (Rule 1) ==="
for f in /Volumes/MACOSOC/EFI/OC/config.plist /Volumes/MACOSOC/EFI/BOOT/config.plist; do
  echo "--- $f"
  /usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$f"
  echo "  boot-args: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
done

echo
echo "=== the live flag (OpenCore will delete it at the next boot) ==="
nvram $G:nullmoth-remove 2>&1 | tr -d '\000'
echo
echo "PATCH-OK"
