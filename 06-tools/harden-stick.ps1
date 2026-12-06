# Make EVERY boot of the stick safe, regardless of what the NVRAM holds:
#   - Kernel/Block: NVIDIA (NullMoth) + Realtek dongle cannot load
#   - kernel args keep Safe Mode (-s) so nothing third-party starts
#   - the recovery script then re-enables Wi-Fi and clears the daemon
$ErrorActionPreference = 'Stop'
$ESP = 'D:\EFI'
$patcher = 'C:\Projects\hackintosh-amd\06-tools\patch-oc-phase2.py'

$block = @'
		<key>Block</key>
		<array>
			<dict>
				<key>Arch</key>
				<string>x86_64</string>
				<key>Comment</key>
				<string>Block NullMoth NVRM - hard reset in IOFramebuffer::postOpen</string>
				<key>Enabled</key>
				<true/>
				<key>Identifier</key>
				<string>com.nullmoth.NVRM</string>
				<key>MaxKernel</key>
				<string></string>
				<key>MinKernel</key>
				<string></string>
			</dict>
			<dict>
				<key>Arch</key>
				<string>x86_64</string>
				<key>Comment</key>
				<string>Block NullMoth NVAccel</string>
				<key>Enabled</key>
				<true/>
				<key>Identifier</key>
				<string>com.nullmoth.NVAccel</string>
				<key>MaxKernel</key>
				<string></string>
				<key>MinKernel</key>
				<string></string>
			</dict>
			<dict>
				<key>Arch</key>
				<string>x86_64</string>
				<key>Comment</key>
				<string>Block NullMoth NVRMFB</string>
				<key>Enabled</key>
				<true/>
				<key>Identifier</key>
				<string>com.nullmoth.NVRMFB</string>
				<key>MaxKernel</key>
				<string></string>
				<key>MinKernel</key>
				<string></string>
			</dict>
			<dict>
				<key>Arch</key>
				<string>x86_64</string>
				<key>Comment</key>
				<string>Block NullMoth NVRMAGDC</string>
				<key>Enabled</key>
				<true/>
				<key>Identifier</key>
				<string>com.nullmoth.NVRMAGDC</string>
				<key>MaxKernel</key>
				<string></string>
				<key>MinKernel</key>
				<string></string>
			</dict>
			<dict>
				<key>Arch</key>
				<string>x86_64</string>
				<key>Comment</key>
				<string>Block RtWlanU while the wifi daemon is removed</string>
				<key>Enabled</key>
				<true/>
				<key>Identifier</key>
				<string>com.realtek.driver.RtWlanU</string>
				<key>MaxKernel</key>
				<string></string>
				<key>MinKernel</key>
				<string></string>
			</dict>
		</array>
'@

foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (-not (Test-Path $cfg)) { Write-Output "skip $cfg"; continue }
    $text = [System.IO.File]::ReadAllText($cfg)
    $pattern = '(?s)<key>Block</key>\s*<array>.*?</array>'
    if ($text -match $pattern) {
        $text = [regex]::Replace($text, $pattern, { param($m) $block.TrimEnd() })
    }
    else {
        Write-Output "!! no Block array in $cfg"
    }
    [System.IO.File]::WriteAllText($cfg, $text, (New-Object System.Text.UTF8Encoding($false)))
    Write-Output "Kernel/Block written to $cfg"
}

Write-Output "=== kernel args: Safe Mode (-s) + driver dormant ==="
foreach ($cfg in @("$ESP\BOOT\config.plist", "$ESP\OC\config.plist")) {
    if (Test-Path $cfg) { python $patcher $cfg 2 'nv_disable=1 -s' }
}

Write-Output "=== validate + show ==="
foreach ($cfg in @("$ESP\BOOT\config.plist")) {
    python -c "import plistlib,sys; d=plistlib.load(open(sys.argv[1],'rb')); print('PLIST OK'); print('blocks:', [b['Identifier'] for b in d['Kernel']['Block'] if b.get('Enabled')]); print('args:', d['NVRAM']['Add']['7C436110-AB2A-4BBB-A880-FE41995C9F82']['boot-args'])" $cfg
}
