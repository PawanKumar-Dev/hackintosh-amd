# Park the NVIDIA driver: kernel args without nvfb=1 so macOS can boot again.
# OpenCore rewrites boot-args at every start (the 1401 app put boot-args in the
# NVRAM Delete list), so the only way to reach a desktop is to remove the
# driver arguments from the config itself.
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$dormant = '-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4'

Write-Output "=== park the driver in both OpenCore copies ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    Copy-Item $cfg "$cfg.bak-parked" -Force
    $text = [System.IO.File]::ReadAllText($cfg)
    # NVRAM Add boot-args and Misc.Boot.Args
    $text = [regex]::Replace($text, '(?s)(<key>boot-args</key>\s*<string>).*?(</string>)', ('$1' + $dormant + '$2'))
    $text = [regex]::Replace($text, '(?s)(<key>Args</key>\s*<string>).*?(</string>)', ('$1' + $dormant + '$2'))
    # also drop the delete entries the app added, so the tool entries can work again
    $text = $text -replace '(?s)\s*<string>boot-args</string>', ''
    $text = $text -replace '(?s)\s*<string>nullmoth-remove</string>', ''
    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "parked: $cfg"
}

Write-Output ""
Write-Output "=== verify ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); g='7C436110-AB2A-4BBB-A880-FE41995C9F02'; print(sys.argv[1]); print('   NVRAM add :', d['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82'].get('boot-args')); print('   Misc args :', d['Misc']['Boot'].get('Args')); print('   delete    :', d['NVRAM']['Delete'].get(g)); print('   tools     :', [t.get('Name') for t in d.get('Tools',[])]); print('   AMD quirks: ProvideCurrentCpuInfo=', d['Kernel']['Quirks'].get('ProvideCurrentCpuInfo'), ' ProvideCpuGdt=', d['ACPI']['Quirks'].get('ProvideCpuGdt'))" $cfg
}
