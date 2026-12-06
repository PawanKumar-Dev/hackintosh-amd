# FINAL PASS on the macOS USB stick (research-backed, matches upstream issue #104
#  - a known-working GTX 1650 setup - and the driver's own installer requirements).
#
#  1. driver-dormant kernel args (so macOS boots)   -> later switched to the GPU args
#  2. BAR quirks exactly as the working recipe: ResizeGpuBars=13, ResizeAppleGpuBars=-1
#  3. text picker (Builtin) so OpenCore tools are visible
#  4. move the broken staged recovery aside (HPET panic-loop trap)
#  5. stage the permission-fix script (WindowServer must be able to read the allow list)
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$dormant = '-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1'

Write-Output "=== 1/2/3. args, BAR quirks, picker in both configs ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    $text = [System.IO.File]::ReadAllText($cfg)

    # dormant kernel args for now (both the NVRAM entry and Misc.Boot.Args)
    $text = [regex]::Replace($text, '(?s)(<key>boot-args</key>\s*<string>).*?(</string>)', ('$1' + $dormant + '$2'))
    $text = [regex]::Replace($text, '(?s)(<key>Args</key>\s*<string>).*?(</string>)', ('$1' + $dormant + '$2'))

    # BAR sizing exactly as the working GTX 1650 recipe (upstream issue #104)
    $text = [regex]::Replace($text, '(?s)(<key>ResizeGpuBars</key>\s*<integer>)-?\d+(</integer>)', '${1}13${2}')
    $text = [regex]::Replace($text, '(?s)(<key>ResizeAppleGpuBars</key>\s*<integer>)-?\d+(</integer>)', '${1}-1${2}')

    # text picker: OpenCore tools visible, Space works on Reset NVRAM
    $text = [regex]::Replace($text, '(?s)(<key>PickerMode</key>\s*<string>).*?(</string>)', '$1Builtin$2')

    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "patched $cfg"
}

Write-Output ""
Write-Output "=== verify ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (Test-Path $cfg) {
        python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); g='7C436110-AB2A-4BBB-A880-FE41995C9F82'; print(sys.argv[1]); print('  args        :', d['NVRAM']['Add'][g]['boot-args']); print('  ResizeGpuBars     :', d['UEFI']['Quirks']['ResizeGpuBars']); print('  ResizeAppleGpuBars:', d['Booter']['Quirks']['ResizeAppleGpuBars']); print('  picker      :', d['Misc']['Boot']['PickerMode']); print('  tools       :', [t.get('Name') for t in d.get('Tools',[])])" $cfg
    }
}

Write-Output ""
Write-Output "=== 4. move the broken staged recovery aside (HPET panic-loop trap) ==="
if (Test-Path "$ESP\com.apple.recovery.boot") {
    Move-Item "$ESP\com.apple.recovery.boot" "$ESP\com.apple.recovery.boot.disabled" -Force
    Write-Output "moved -> com.apple.recovery.boot.disabled (renamed, nothing deleted)"
}

Write-Output ""
Write-Output "=== 5. stage the permission-fix script (needs sudo on the Mac) ==="
$perm = @'
#!/bin/bash
# mcode-perm-fix.sh -- run as: sudo bash ~/mcode-perm-fix.sh
# WindowServer (user _windowserver) must be able to read the Metal allow list and
# the driver bundles, or CoreDisplay aborts with "Failed to create MetalDevice" and
# the screen resets on every start (upstream issue #38).
set -e
GB=/Library/GPUBundles
echo "=== before ==="
ls -l "$GB/nvmtl-allow.txt"
sudo -u _windowserver cat "$GB/nvmtl-allow.txt" >/dev/null 2>&1 && echo "WindowServer CAN read it" || echo "WindowServer CANNOT read it (this is the bug)"

echo
echo "=== fixing ==="
cp -p "$GB/nvmtl-allow.txt" "/Users/Shared/nvmtl-allow-before-fix-$(date +%Y%m%d-%H%M%S).txt"
chmod 644 "$GB/nvmtl-allow.txt"
chmod -R go-w,a+rX "$GB/NVMTLDriver.bundle" "$GB/NVIDIAShared.bundle" "$GB/nvmtl"
mkdir -p "$GB/nvmtl/aircache" "$GB/nvmtl/spvcache"
chown -R _windowserver:wheel "$GB/nvmtl/aircache" "$GB/nvmtl/spvcache"
chmod 0755 "$GB/nvmtl/aircache" "$GB/nvmtl/spvcache"

echo
echo "=== after ==="
ls -l "$GB/nvmtl-allow.txt"
sudo -u _windowserver cat "$GB/nvmtl-allow.txt" >/dev/null && echo "OK: WindowServer can read the allow list"
ls -ld "$GB/nvmtl/aircache" "$GB/nvmtl/spvcache"

echo
echo "=== also mount the internal ESP so the config can be synced ==="
mkdir -p /tmp/efi
diskutil mount -mountPoint /tmp/efi disk0s1 2>/dev/null || mount_msdos /dev/disk0s1 /tmp/efi 2>/dev/null || true
mount | grep disk0s1 || echo "(internal ESP not mounted - not fatal)"
echo
echo "done. Next: arm the GPU args and reboot."
'@
$bytes = [System.Text.Encoding]::UTF8.GetBytes(($perm -replace "`r`n", "`n"))
[System.IO.File]::WriteAllBytes('E:\mcode-perm-fix.sh', $bytes)
Write-Output ("E:\mcode-perm-fix.sh  size={0} bytes" -f $bytes.Length)
