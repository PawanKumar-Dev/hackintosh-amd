# AMD-correct OpenCore quirks + config sync for the macOS USB stick.
# Fixes the installer/recovery kernel hang at AppleIntelCPUPowerManagement::_pmInitThread
# and the missing "Macintosh HD" picker entry.
#   Kernel.Quirks.ProvideCurrentCpuInfo  true  -> false   (documented AMD value)
#   ACPI.Quirks.ProvideCpuGdt            (absent) -> true   (documented AMD value)
#   ACPI.Quirks.ActivateHpetSupport       true  -> false   (no SSDT-HPET.aml exists)
#   NVRAM.Delete keeps boot-args + nullmoth-remove (the 1401 app's own entries)
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'

Write-Output "=== newest OpenCore logs on the stick (why is the macOS entry gone?) ==="
$logs = Get-ChildItem "$ESP\opencore-*.txt" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 3
$logs | Select-Object Name, LastWriteTime | Format-Table -AutoSize | Out-String -Width 100
$new = $logs | Select-Object -First 1
if ($new) {
    Write-Output "--- boot entry discovery in $($new.Name) ---"
    Select-String -Path $new.FullName -Pattern 'Predefined|is missing|was found|Missing partition|Found partition|Registering entry|Should boot from' |
        Select-Object -First 22 | ForEach-Object { $_.Line.Trim() }
    Write-Output "--- kernel args used ---"
    Select-String -Path $new.FullName -Pattern 'MBA:NV' | Select-Object -First 3 | ForEach-Object { $_.Line.Trim() }
}

Write-Output ""
Write-Output "=== applying the AMD-correct quirks to both configs ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    Copy-Item $cfg "$cfg.bak-amdfix" -Force
    $text = [System.IO.File]::ReadAllText($cfg)

    # Kernel -> Quirks -> ProvideCurrentCpuInfo : true -> false
    $text = [regex]::Replace($text,
        '(?s)(<key>ProvideCurrentCpuInfo</key>\s*<)(true|false)(/>)', '${1}false${3}')

    # ACPI -> Quirks -> ProvideCpuGdt : insert as true if absent
    if ($text -notmatch '<key>ProvideCpuGdt</key>') {
        $text = $text -replace '(<key>ProvideAcpiGdt</key>)', '$1'   # no-op guard
        $text = $text -replace '(\s*)(<key>Quirks</key>\s*<dict>)', ('$1$2' + "`n`t`t`t<key>ProvideCpuGdt</key>`n`t`t`t<true/>")
    }

    # ACPI -> Quirks -> ActivateHpetSupport : true -> false (no SSDT-HPET.aml in the ACPI folder)
    $text = [regex]::Replace($text,
        '(?s)(<key>ActivateHpetSupport</key>\s*<)(true|false)(/>)', '${1}false${3}')

    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "patched $cfg"
}

Write-Output ""
Write-Output "=== verify ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); k=d['Kernel']['Quirks']; a=d['ACPI']['Quirks']; g='7C436110-AB2A-4BBB-A880-FE41995C9F82'; print(sys.argv[1]); print('   ProvideCurrentCpuInfo :', k.get('ProvideCurrentCpuInfo')); print('   ProvideCpuGdt         :', a.get('ProvideCpuGdt')); print('   ActivateHpetSupport   :', a.get('ActivateHpetSupport')); print('   PluginType            :', a.get('PluginType')); print('   NVRAM delete          :', d['NVRAM']['Delete'].get(g)); print('   NVRAM add boot-args   :', d['NVRAM']['Add'][g].get('boot-args')); print('   BAR                   :', d['UEFI']['Quirks'].get('ResizeGpuBars'), '/', d['Booter']['Quirks'].get('ResizeAppleGpuBars'))" $cfg
}
