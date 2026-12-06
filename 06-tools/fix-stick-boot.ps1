# Prepare the macOS USB stick so it boots a SAFE macOS via EFI/BOOT/BOOTX64.EFI
# Run on the Lenovo with the stick plugged in (D: = MACOSOC ESP, E: = MACOS-SETUP).

$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$patcher = 'C:\Projects\hackintosh-amd\06-tools\patch-oc-phase2.py'

Write-Output "=== 1. copy the whole OpenCore tree next to BOOTX64.EFI ==="
New-Item -ItemType Directory -Force -Path "$ESP\BOOT" | Out-Null
foreach ($d in 'ACPI', 'Drivers', 'Kexts', 'Resources', 'Tools') {
    Copy-Item "$ESP\OC\$d" "$ESP\BOOT\$d" -Recurse -Force
}
Copy-Item "$ESP\OC\config.plist" "$ESP\BOOT\config.plist" -Force
Copy-Item "$ESP\OC\OpenCore.efi" "$ESP\BOOT\BOOTX64.EFI" -Force
Get-ChildItem "$ESP\BOOT" | Select-Object Name,@{n='MB';e={if ($_.PSIsContainer) { '' } else { [math]::Round($_.Length / 1MB, 2) }}} | Format-Table -AutoSize | Out-String -Width 80

Write-Output "=== 2. panic-proof kernel args: NVIDIA driver stays OFF (nv_disable=1) ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    python $patcher $cfg 2 'nv_disable=1'
}

Write-Output "=== 3. refresh the Safe-Mode recovery script on the data volume ==="
$script = @'
#!/bin/bash
# mcode-safe-fix.sh -- run in the Mac Terminal:
#     sudo bash /Volumes/MACOS-SETUP/mcode-safe-fix.sh
echo "=============================================="
echo " 1. WHAT ACTUALLY PANICKED"
echo "=============================================="
for f in $(ls -t /Library/Logs/DiagnosticReports/Kernel*.panic 2>/dev/null | head -3); do
  echo "--------- $f ---------"; head -30 "$f"; echo "..."
done
echo
echo "=============================================="
echo " 2. KILL THE WIFI DAEMON (my bug)"
echo "=============================================="
launchctl unload /Library/LaunchDaemons/com.mcode.wifi.plist 2>/dev/null
[ -f /Library/LaunchDaemons/com.mcode.wifi.plist ] && mv /Library/LaunchDaemons/com.mcode.wifi.plist /Users/pk/mcode-wifi.plist.disabled
printf '#!/bin/bash\nexit 0\n' > /Users/pk/mcode-wifi-daemon.sh
chmod 700 /Users/pk/mcode-wifi-daemon.sh
rm -f "/Library/Application Support/mcode-wifi/profile1x.rtl"
echo "daemon removed"
echo
echo "=============================================="
echo " 3. INTERNAL SSD ESP (disk0s1): repair + read its OpenCore log"
echo "=============================================="
mkdir -p /tmp/efi
diskutil unmount force /tmp/efi >/dev/null 2>&1
if ! diskutil mount -mountPoint /tmp/efi disk0s1 >/dev/null 2>&1; then
  fsck_msdos -y /dev/disk0s1 2>&1 | tail -4
  diskutil mount -mountPoint /tmp/efi disk0s1 >/dev/null 2>&1 || /sbin/mount_msdos /dev/disk0s1 /tmp/efi || mount -t msdos /dev/disk0s1 /tmp/efi
fi
if mount | grep -q disk0s1; then
  echo "--- internal ESP ---"; ls /tmp/efi/ | head -12
  L=$(ls -t /tmp/efi/opencore-*.txt 2>/dev/null | head -1)
  if [ -n "$L" ]; then
    echo "=== INTERNAL ESP LOG: $L ==="
    grep -e 'MBA:NV' -e 'Should boot from' -e 'Perform boot' -e 'ignored, exists' -e 'Setting NVRAM' "$L" | head -18
  else
    echo "(no opencore log on the internal ESP)"
  fi
  umount /tmp/efi
else
  echo "!! internal ESP will not mount"
fi
echo
echo "=============================================="
echo " 4. OPENCORE CONFIGS ON THE STICK"
echo "=============================================="
for c in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  if [ -f "$c" ]; then
    echo "--- $c ---"
    bash /Users/pk/mcode-oc-patch.sh "$c" 2 'nv_disable=1'
  else
    echo "(missing: $c)"
  fi
done
echo
echo "=============================================="
echo " 5. REBOOTING IN 15s"
echo "=============================================="
echo "Type the WiFi password once when asked, then I take over over SSH."
echo
sleep 15
shutdown -r now
'@
$bytes = [System.Text.Encoding]::UTF8.GetBytes(($script -replace "`r`n", "`n"))
[System.IO.File]::WriteAllBytes('E:\mcode-safe-fix.sh', $bytes)
Write-Output ("E:\mcode-safe-fix.sh  size={0}" -f $bytes.Length)

Write-Output ""
Write-Output "=== 4. verify ==="
Select-String -Path "$ESP\BOOT\config.plist" -Pattern 'nv_disable' | Select-Object -First 2 | ForEach-Object { $_.Line.Trim() }
Write-Output ("EFI/BOOT tree size: {0} MB" -f [math]::Round((Get-ChildItem "$ESP\BOOT" -Recurse -File | Measure-Object Length -Sum).Sum / 1MB, 1))
