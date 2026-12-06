# Put the system back into a bootable, driver-dormant state and stage the
# official 1401 app (its "boot picker" sets the kernel args and clears the
# driver's guard counters the supported way).
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$safe = '-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1'

Write-Output "=== 1. driver-dormant kernel args in both OpenCore configs ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    $text = [System.IO.File]::ReadAllText($cfg)
    $text = [regex]::Replace($text, '(?s)(<key>boot-args</key>\s*<string>).*?(</string>)', ('$1' + $safe + '$2'))
    $text = [regex]::Replace($text, '(?s)(<key>Args</key>\s*<string>).*?(</string>)', ('$1' + $safe + '$2'))
    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "patched $cfg"
}

Write-Output "=== 2. verify ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (Test-Path $cfg) {
        python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); g='7C436110-AB2A-4BBB-A880-FE41995C9F82'; print(sys.argv[1],'OK'); print('  NVRAM:', d['NVRAM']['Add'][g]['boot-args']); print('  Misc :', d['Misc']['Boot']['Args'])" $cfg
    }
}

Write-Output "=== 3. stage the official 1401 app + driver package on the payload volume ==="
Copy-Item 'C:\Projects\hackintosh-amd\05-gpu-nvidia\1401-Mac-2.7.2.dmg' 'E:\1401-Mac-2.7.2.dmg' -Force
Copy-Item 'C:\Projects\hackintosh-amd\05-gpu-nvidia\nullmoth-nvidia-2.7.2.tar.gz' 'E:\nullmoth-nvidia-2.7.2.tar.gz' -Force
Get-ChildItem 'E:\' -Filter '*.dmg' | Select-Object Name,@{n='MB';e={[math]::Round($_.Length/1MB,1)}} | Format-Table -AutoSize | Out-String -Width 60
Get-ChildItem 'E:\' -Filter '*.tar.gz' | Select-Object Name,@{n='MB';e={[math]::Round($_.Length/1MB,1)}} | Format-Table -AutoSize | Out-String -Width 60
