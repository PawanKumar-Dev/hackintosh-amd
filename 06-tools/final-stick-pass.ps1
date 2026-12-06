# Final safety pass on the macOS USB stick:
#   1. kernel args WITHOUT nvfb=1/nvaccel=1 -> the NullMoth driver stays dormant
#      (its own boot-loop guard skips the framebuffer), so no IOFramebuffer panic
#   2. keep the Kernel/Block entries for the NVIDIA + Realtek kexts
#   3. refresh the on-stick recovery script so it prints the panic log,
#      removes the wifi daemon, unblocks wifi and repairs the internal ESP
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$pb  = 'C:\Users\Pk\AppData\Local\Temp\patch_bootargs.ps1'

$safe = '-v debug=0x100 keepsyms=1 alcid=1 npci=0x2000 nv_disable=1'

Write-Output "=== 1. write the driver-dormant kernel args into both OpenCore configs ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    $text = [System.IO.File]::ReadAllText($cfg)
    # replace any <key>boot-args</key><string>...</string> with the safe string
    $text = [regex]::Replace($text, '(?s)(<key>boot-args</key>\s*<string>).*?(</string>)', ('$1' + $safe + '$2'))
    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "patched $cfg"
}

Write-Output "=== 2. verify with python (also validates the plist) ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (Test-Path $cfg) {
        python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); g='7C436110-AB2A-4BBB-A880-FE41995C9F82'; print(sys.argv[1]); print('  NVRAM args:', d['NVRAM']['Add'][g]['boot-args']); print('  Misc args :', d['Misc']['Boot']['Args']); print('  blocks    :', [b['Identifier'] for b in d['Kernel']['Block'] if b.get('Enabled')]); print('  nvfb in NVRAM args:', 'nvfb' in d['NVRAM']['Add'][g]['boot-args'])" $cfg
    }
}

Write-Output "=== 3. refresh the on-stick recovery script ==="
$script = @'
#!/bin/bash
# mcode-safe-fix.sh -- run in the Mac Terminal:
#     sudo bash /Volumes/MACOS-SETUP/mcode-safe-fix.sh
PB=/usr/libexec/PlistBuddy
GUID=7C436110-AB2A-4BBB-A880-FE41995C9F82
SAFE_ARGS="-v debug=0x100 keepsyms=1 alcid=1 npci=0x2000 nv_disable=1"

echo "=============================================="
echo " 1. WHAT ACTUALLY PANICKED"
echo "=============================================="
for f in $(ls -t /Library/Logs/DiagnosticReports/Kernel*.panic 2>/dev/null | head -3); do
  echo "--------- $f ---------"; head -35 "$f"; echo "..."
done
echo

echo "=============================================="
echo " 2. REMOVE THE WIFI DAEMON"
echo "=============================================="
launchctl unload /Library/LaunchDaemons/com.mcode.wifi.plist 2>/dev/null
[ -f /Library/LaunchDaemons/com.mcode.wifi.plist ] && mv /Library/LaunchDaemons/com.mcode.wifi.plist /Users/pk/mcode-wifi.plist.disabled
printf '#!/bin/bash\nexit 0\n' > /Users/pk/mcode-wifi-daemon.sh
chmod 700 /Users/pk/mcode-wifi-daemon.sh
rm -f "/Library/Application Support/mcode-wifi/profile1x.rtl"
echo "daemon removed"
echo

echo "=============================================="
echo " 3. OPENCORE: keep driver dormant, wifi unblocked"
echo "=============================================="
for c in /Volumes/MACOSOC/EFI/BOOT/config.plist /Volumes/MACOSOC/EFI/OC/config.plist; do
  [ -f "$c" ] || continue
  echo "--- $c ---"
  $PB -c "Set :NVRAM:Add:$GUID:boot-args $SAFE_ARGS" "$c" 2>/dev/null
  $PB -c "Set :Misc:Boot:Args $SAFE_ARGS" "$c" 2>/dev/null
  for i in 0 1 2 3 4 5 6 7 8 9; do
    ID=$($PB -c "Print :Kernel:Block:$i:Identifier" "$c" 2>/dev/null)
    if [ "$ID" = "com.realtek.driver.RtWlanU" ]; then
      $PB -c "Set :Kernel:Block:$i:Enabled false" "$c" 2>/dev/null
      echo "  RtWlanU unblocked (wifi back)"
    fi
  done
  echo -n "  boot-args now: "; $PB -c "Print :NVRAM:Add:$GUID:boot-args" "$c" 2>/dev/null
done
echo

echo "=============================================="
echo " 4. INTERNAL SSD ESP (disk0s1)"
echo "=============================================="
mkdir -p /tmp/efi
diskutil unmount force /tmp/efi >/dev/null 2>&1
if ! diskutil mount -mountPoint /tmp/efi disk0s1 >/dev/null 2>&1; then
  fsck_msdos -y /dev/disk0s1 2>&1 | tail -4
  diskutil mount -mountPoint /tmp/efi disk0s1 >/dev/null 2>&1 || /sbin/mount_msdos /dev/disk0s1 /tmp/efi || mount -t msdos /dev/disk0s1 /tmp/efi
fi
if mount | grep -q disk0s1; then
  echo "--- internal ESP ---"; ls /tmp/efi/ | head -14
  L=$(ls -t /tmp/efi/opencore-*.txt 2>/dev/null | head -1)
  if [ -n "$L" ]; then
    echo "=== INTERNAL ESP LOG: $L ==="
    grep -e 'MBA:NV' -e 'Should boot from' -e 'Perform boot' -e 'ignored, exists' "$L" | head -14
  fi
  umount /tmp/efi
else
  echo "!! internal ESP will not mount"
fi
echo
echo "=============================================="
echo " 5. REBOOTING IN 10s"
echo "=============================================="
sleep 10
shutdown -r now
'@
$bytes = [System.Text.Encoding]::UTF8.GetBytes(($script -replace "`r`n", "`n"))
[System.IO.File]::WriteAllBytes('E:\mcode-safe-fix.sh', $bytes)
Write-Output ("script: {0} bytes" -f $bytes.Length)
