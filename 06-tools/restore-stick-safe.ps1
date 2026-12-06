# restore-stick-safe.ps1
# Restores the USB stick's OpenCore to the known-good baseline: NO GPU boot-args
# (no nvfb=1 / nvaccel=1 / amfi=0x80 / nvrmsettle), so the stick can always boot
# macOS even when the internal SSD's OpenCore is mid-experiment.
#
# Usage (Lenovo, stick plugged in here, ESP mounted as D:):
#   powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Projects\hackintosh-amd\06-tools\restore-stick-safe.ps1"

$ErrorActionPreference = 'Stop'

$base = 'C:\Projects\hackintosh-amd\_work\safe-baseline'
$esp  = 'D:\EFI'

if (-not (Test-Path "$esp\BOOT\config.plist")) {
    throw "ESP not found at $esp - is the USB stick plugged into this machine and mounted as D:? (run Get-Volume to check)"
}
foreach ($f in @("$base\BOOT-config.plist", "$base\OC-config.plist")) {
    if (-not (Test-Path $f)) { throw "Baseline missing: $f" }
}

Copy-Item "$base\BOOT-config.plist" "$esp\BOOT\config.plist" -Force
Copy-Item "$base\OC-config.plist"  "$esp\OC\config.plist"  -Force

$args = (Select-String -Path "$esp\BOOT\config.plist" -Pattern 'nvfb=1' -SimpleMatch -Quiet)
Write-Host ""
Write-Host "Stick restored to the safe baseline."
if ($args) {
    Write-Warning "nvfb=1 still present in the restored config - inspect before booting."
} else {
    Write-Host "Confirmed: no nvfb=1 in the restored boot-args."
}
Write-Host "EFI\BOOT\config.plist and EFI\OC\config.plist are back to the dormant-args baseline."
