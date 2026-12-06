set -e
TS=$(date +%Y%m%d-%H%M%S)
echo "=== installing GPU-armed configs on the internal SSD ESP ==="
for pair in "OC /tmp/efi/EFI/OC/config.plist" "BOOT /tmp/efi/EFI/BOOT/config.plist"; do
  set -- $pair
  tag=$1; target=$2
  cp "$target" "$target.bak-gpu-$TS"
  cp "/Users/pk/gpu-$tag-config.plist" "$target"
  echo "installed $tag -> $target  (backup: $target.bak-gpu-$TS)"
done

echo
echo "=== verify from the ESP ==="
for f in /tmp/efi/EFI/OC/config.plist /tmp/efi/EFI/BOOT/config.plist; do
  echo "--- $f"
  plutil -lint "$f"
  echo "  boot-args: $(/usr/libexec/PlistBuddy -c 'Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args' "$f")"
  echo "  csr      : $(/usr/libexec/PlistBuddy -c 'Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:csr-active-config' "$f" | tr -d '\n' | base64 -D 2>/dev/null | xxd -p | tr -d '\n' | sed 's/^/0x/')"
  echo "  entries  : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Name' "$f")"
  echo "  entries1 : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Entries:0:Path' "$f")"
  echo "  hpet     : $(/usr/libexec/PlistBuddy -c 'Print :ACPI:Add:6:Enabled' "$f")"
  echo "  block    : $(/usr/libexec/PlistBuddy -c 'Print :Kernel:Block:0:Identifier' "$f")"
  echo "  target   : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Debug:Target' "$f")"
  echo "  expose   : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Security:ExposeSensitiveData' "$f")"
  echo "  timeout  : $(/usr/libexec/PlistBuddy -c 'Print :Misc:Boot:Timeout' "$f")"
done

echo
echo "=== confirm the STICK is still dormant (Rule 1) ==="
for f in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  echo "  $f -> nvfb=1 x$(grep -c 'nvfb=1' "$f" || true) | $(/usr/libexec/PlistBuddy -c 'Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args' "$f")"
done

echo
echo "=== fsck the stick's ESP so OpenCore can write logs there too ==="
fsck_msdos -y /dev/disk2s2 2>&1 | tail -3 || echo "(needs root - run it manually)"
echo "INSTALL-OK"
