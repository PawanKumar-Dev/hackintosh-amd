echo "=== try unprivileged diskutil mount (FS is clean now) ==="
diskutil mount disk0s1 2>&1
echo
diskutil info disk0s1 | grep -E 'Mounted|Mount Point|Volume Name'
echo
echo "=== is it there? ==="
ls -la /Volumes/ 2>&1
echo
for m in /Volumes/EFI /Volumes/ESP; do
  if [ -d "$m" ]; then
    echo "--- $m"
    ls -la "$m" 2>&1 | head -15
    echo "--- write test"
    touch "$m/.mcode-write-test" 2>&1 && echo "  WRITABLE by $(whoami)" && rm -f "$m/.mcode-write-test"
  fi
done
echo
echo "=== what is on disk0s1's EFI? ==="
find /Volumes/EFI -maxdepth 3 2>/dev/null | head -40
echo "DONE"
