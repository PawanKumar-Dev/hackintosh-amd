S=/Library/NullMoth/nullmoth-setup.sh
echo "=== head ==="
sed -n '1,45p' "$S"
echo
echo "=== option / target parsing ==="
grep -n -E '^\s*(usage|--[a-zA-Z-]+)|case "\$1"|OPENCORE_DIR|OPEN_CORE|target|TARGET|--only|--esp|--disk' "$S" | head -50
echo
echo "=== how it finds OpenCore installs ==="
grep -n -E 'EFI/OC|OpenCore\.efi|config\.plist|EFI/BOOT' "$S" | head -40
echo
echo "=== does it write to every OpenCore it finds? ==="
grep -n -E 'for .* in .*opencore|ALL_OPENCORE|found .*OpenCore|each OpenCore|every OpenCore' "$S" | head -25
echo
echo "=== files it drops ==="
grep -n -E 'NullMothSafe\.efi|\.efi"' "$S" | head -20
echo "DONE"
