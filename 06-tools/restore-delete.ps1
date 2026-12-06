# Restore OpenCore's NVRAM Delete entry for boot-args while keeping the
# driver-dormant value in Add.
#
# Why: OpenCore never overwrites an existing NVRAM variable ("ignored, exists"),
# so a stale boot-args would survive forever. The 1401 app puts boot-args in the
# Delete list so that OpenCore removes the stale value first and then writes the
# Add value - but ONLY when the two differ, otherwise the delete is skipped
# ("matches add"). Our Add value (dormant) differs from the stale firmware value
# (nvfb=1 ...), so the delete + add will happen on every boot.
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$GUID = '7C436110-AB2A-4BBB-A880-FE41995C9F82'
$dormant = '-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4'

foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    Copy-Item $cfg "$cfg.bak-deleterestore" -Force
    $text = [System.IO.File]::ReadAllText($cfg)

    # 1. the Add value stays the dormant one
    $text = [regex]::Replace($text, '(?s)(<key>boot-args</key>\s*<string>).*?(</string>)', ('$1' + $dormant + '$2'))
    $text = [regex]::Replace($text, '(?s)(<key>Args</key>\s*<string>).*?(</string>)', ('$1' + $dormant + '$2'))

    # 2. put the Delete list back for this GUID
    if ($text -notmatch ('<key>' + [regex]::Escape($GUID) + '</key>\s*<array>')) {
        $block = "<key>$GUID</key>`n`t`t<array>`n`t`t`t<string>boot-args</string>`n`t`t`t<string>nullmoth-remove</string>`n`t`t</array>"
        $text = $text -replace '(<key>Delete</key>\s*<dict>)', ('$1' + "`n`t`t" + $block)
        Write-Output "re-created the Delete entry in $cfg"
    }
    else {
        # make sure boot-args is listed
        $m = [regex]::Match($text, '(?s)(<key>' + [regex]::Escape($GUID) + '</key>\s*<array>)(.*?)(</array>)')
        if ($m.Groups[2].Value -notmatch '<string>boot-args</string>') {
            $new = $m.Groups[1].Value + "`n`t`t`t<string>boot-args</string>" + $m.Groups[2].Value + $m.Groups[3].Value
            $text = $text.Substring(0, $m.Index) + $new + $text.Substring($m.Index + $m.Length)
            Write-Output "added boot-args to the Delete list in $cfg"
        }
    }

    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
}

Write-Output ""
Write-Output "=== verify ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { continue }
    python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); g='7C436110-AB2A-4BBB-A880-FE41995C9F82'; print(sys.argv[1]); print('   NVRAM add   :', d['NVRAM']['Add'][g].get('boot-args')); print('   NVRAM delete:', d['NVRAM']['Delete'].get(g)); print('   Misc args   :', d['Misc']['Boot'].get('Args')); print('   tools       :', [t.get('Name') for t in d.get('Tools',[])])" $cfg
}
