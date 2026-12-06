echo "=== A. effective SIP / csr-active-config ==="
nvram csr-active-config 2>&1 | tr -d '\000' | head -3
csrutil status 2>&1
csrutil authenticated-root status 2>&1 | head -3
echo
echo "=== B. which OpenCore booted (boot-path under Apple GUID) ==="
nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>&1 | tr -d '\000' | head -3
echo
echo "=== C. kext approval database ==="
ls -l /var/db/SystemPolicyConfiguration/Extensions 2>&1
plutil -p /var/db/SystemPolicyConfiguration/Extensions 2>&1 | head -40
echo
echo "=== D. disk0s1 mounted yet? ==="
diskutil info disk0s1 | grep -E 'Mounted|Mount Point'
ls /tmp/efi 2>&1 | head
echo
echo "=== E. internal SSD ESP contents (if mounted) ==="
ls -lR /tmp/efi/EFI 2>/dev/null | head -40 || echo "(not mounted)"
echo
echo "=== F. GPU hardware present? ==="
ioreg -r -c IOPCIDevice -l -w0 2>/dev/null | grep -i -E '"device-id"|"vendor-id"|"class-code"' | head -12
echo
echo "=== G. Wi-Fi auto-connect state (housekeeping) ==="
networksetup -listallhardwareports 2>&1 | head -20
echo "--- login items / launch agents ---"
ls /Users/pk/Library/LaunchAgents 2>&1 | head
ls /Library/LaunchAgents 2>&1 | head
echo
echo "=== H. what macOS thinks of the GPU now ==="
system_profiler SPDisplaysDataType 2>&1 | head -25
echo "DONE"
