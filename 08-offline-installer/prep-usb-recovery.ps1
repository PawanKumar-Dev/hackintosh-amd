# prep-usb-recovery.ps1 -- finalise the external stick for an ONLINE macOS install
#
# Run this on the LENOVO while the external HDD is plugged in here.
# It prepares the stick so the macOS RECOVERY can reach the internet:
#   - puts the Realtek LAN + WiFi drivers into the recovery's Kexts folder
#   - verifies the Sequoia recovery image and its chunklist
#   - verifies the OpenCore config (HPET fix, 30 s picker, AMD quirks)
#   - verifies the 15.6 GB offline payload and UnPlugged.command
#   - writes READ-ME-FIRST.txt onto the stick with the exact commands to type
#
# Usage:  powershell -ExecutionPolicy Bypass -File prep-usb-recovery.ps1

$ErrorActionPreference = 'Stop'
$esp = 'D:'
$data = 'E:'
$recovery = Join-Path $esp 'com.apple.recovery.boot'
$kexts = Join-Path $recovery 'Kexts'

function Say($m) { Write-Host $m -ForegroundColor Cyan }
function Ok($m)  { Write-Host "  OK   $m" -ForegroundColor Green }
function Warn($m){ Write-Host "  WARN $m" -ForegroundColor Yellow }
function Die($m) { Write-Host "`n  ERROR: $m" -ForegroundColor Red; exit 1 }

Say ""
Say "=== finalising the external stick for an ONLINE macOS install ==="
Say ""

if (-not (Test-Path $esp)) { Die "$esp is not available - is the external HDD plugged in?" }
if (-not (Test-Path $data)) { Die "$data is not available - is the external HDD plugged in?" }

# ---------------------------------------------------- 1. recovery kexts ----
Say "1. Putting the Realtek drivers into the recovery's Kexts folder ..."
New-Item -ItemType Directory -Force -Path $kexts | Out-Null
$srcKexts = Join-Path $esp 'EFI\OC\Kexts'
foreach ($k in @('RtWlanU.kext','RtWlanU1827.kext','RealtekRTL8111.kext')) {
    $s = Join-Path $srcKexts $k
    if (Test-Path $s) {
        Copy-Item -LiteralPath $s -Destination $kexts -Recurse -Force
        Ok "$k -> com.apple.recovery.boot\Kexts\"
    } else {
        Warn "$k not found in EFI\OC\Kexts"
    }
}
Get-ChildItem $kexts -ErrorAction SilentlyContinue | ForEach-Object { Ok ("in recovery: " + $_.Name) }

# --------------------------------------------------- 2. recovery image ----
Say ""
Say "2. Verifying the recovery image ..."
$bs = Join-Path $recovery 'BaseSystem.dmg'
$cl = Join-Path $recovery 'BaseSystem.chunklist'
if (-not (Test-Path $bs)) { Die "BaseSystem.dmg missing from the recovery folder" }
$len = (Get-Item $bs).Length
Ok ("BaseSystem.dmg = {0:N1} MB" -f ($len/1MB))
if ($len -eq 884317790) { Ok "this is the SEQUOIA recovery (843.4 MB) - correct" }
else { Warn "unexpected size - expected 884317790 for Sequoia" }
if (Test-Path $cl) { Ok "BaseSystem.chunklist present" } else { Warn "BaseSystem.chunklist MISSING" }
Get-ChildItem $recovery -File | Where-Object { $_.Name -like 'boot.efi*' } | ForEach-Object { Ok ("boot chain: " + $_.Name) }

# ----------------------------------------------------- 3. config check ----
Say ""
Say "3. Verifying the OpenCore config ..."
python -c @"
import plistlib,sys
d=plistlib.load(open(r'D:\EFI\OC\config.plist','rb'))
b=d['Misc']['Boot']; u=d['UEFI']['Quirks']; k=d['Kernel']; bo=d['Booter']['Quirks']
def show(label,val,want):
    ok = 'OK  ' if val==want else 'WARN'
    print('  %s %-34s = %r (want %r)' % (ok,label,val,want))
show('Misc.Boot.Timeout', b.get('Timeout'), 30)
show('Misc.Boot.HideAuxiliary', b.get('HideAuxiliary'), False)
show('UEFI.Quirks.ActivateHpetSupport', u.get('ActivateHpetSupport'), True)
show('Kernel.Emulate.DummyPowerManagement', k['Emulate'].get('DummyPowerManagement'), True)
show('Kernel.Quirks.ProvideCurrentCpuInfo', k['Quirks'].get('ProvideCurrentCpuInfo'), True)
show('Booter.Quirks.SetupVirtualMap', bo.get('SetupVirtualMap'), False)
show('Booter.Quirks.DevirtualiseMmio', bo.get('DevirtualiseMmio'), False)
show('Booter.Quirks.DisableVariableWrite', bo.get('DisableVariableWrite'), True)
print('  SMBIOS =', d['PlatformInfo'].get('Generic',{}).get('SystemProductName'))
"@

# ------------------------------------------------------- 4. payload -------
Say ""
Say "4. Verifying the offline payload on $data ..."
$pkg = Join-Path $data 'InstallAssistant.pkg'
if (Test-Path $pkg) {
    $pl = (Get-Item $pkg).Length
    Ok ("InstallAssistant.pkg = {0:N1} MB" -f ($pl/1MB))
} else { Warn "InstallAssistant.pkg not found on $data" }
if (Test-Path (Join-Path $data 'UnPlugged.command')) { Ok "UnPlugged.command present" }
else { Warn "UnPlugged.command MISSING" }
if (Test-Path (Join-Path $data 'kit')) { Ok "kit present" } else { Warn "kit folder MISSING" }

# ------------------------------------------------------- 5. read-me -------
$readme = @"
macOS Sequoia install - READ ME FIRST
====================================

The stick is ready. On the Ryzen PC:

1. Plug this HDD into a USB 3.0 (blue) port.

2. Boot it. OpenCore's picker appears (30 s timer). Choose the entry
   named "Recovery" / "macOS Base System" / "Install macOS Sequoia".

3. In the recovery, open Utilities -> Terminal and get online:

     ifconfig | grep "inet "

   If there is no 192.168.x.x / 10.x.x.x address, connect the WiFi:

     networksetup -setairportnetwork en0 "YOUR-WIFI-NAME" "YOUR-PASSWORD"

   (use en1 if en0 is not the WiFi interface; check with:
     networksetup -listallhardwareports)

4. Back in the recovery menu click "Reinstall macOS Sequoia".
   It will download macOS Sequoia from Apple and install it to the
   internal 240 GB SSD.

5. When it reboots, OpenCore appears again. Pick the entry pointing at
   the internal 240 GB drive (NOT the recovery). Do not let the timer
   run out on the wrong entry.

The offline payload (InstallAssistant.pkg) is also on this stick, so if
the download fails we can still install without internet:

     /Volumes/UNPLUGGED/UnPlugged.command
   -> approach 1 (fully expand)
   -> target volume: Macintosh HD (the internal 240 GB SSD)
"@
Set-Content -LiteralPath (Join-Path $data 'READ-ME-FIRST.txt') -Value $readme -Encoding UTF8
Ok "READ-ME-FIRST.txt written to $data"

Say ""
Say "=== DONE. Bring the stick back to the Ryzen PC. ==="
Say ""
