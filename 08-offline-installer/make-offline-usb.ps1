<#
  make-offline-usb.ps1 -- turn the 1401 app's USB stick into an OFFLINE macOS
  installer stick (UnPlugged layout).

  Run on the RYZEN PC as Administrator, AFTER the 1401 app has written the stick:

      powershell -ExecutionPolicy Bypass -File make-offline-usb.ps1 -DiskNumber 2

  What it does:
    1. Saves the stick's current EFI\ and com.apple.recovery.boot\ folders.
    2. Wipes the stick and lays it out as GPT with two partitions:
         - FAT32, 2 GB, label "EFI"      -> EFI\ + com.apple.recovery.boot\
         - ExFAT, rest, label "UNPLUGGED" -> the macOS payload + UnPlugged.command
    3. Puts back EFI\ and com.apple.recovery.boot\, and swaps the recovery image
       for the MONTEREY one (a Sonoma+ recovery cannot mount ExFAT; Monterey can).
    4. Copies UnPlugged.command onto the ExFAT partition.

  It does NOT download the 15.67 GB macOS payload -- run download-macos-files.bat
  for that, pointing it at the UNPLUGGED volume.
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)][int]$DiskNumber,
    [string]$KitRoot = "",
    [string]$ExfatLabel = "UNPLUGGED",
    [string]$FatLabel = "EFI",
    [int]$FatSizeGB = 2,
    [string]$PayloadFolder = "",
    [string]$KitFolder = "",
    [switch]$KeepCurrentRecovery
)

$ErrorActionPreference = 'Stop'

if (-not $KitRoot) { $KitRoot = Split-Path -Parent $PSScriptRoot }

function Say($m) { Write-Host $m -ForegroundColor Cyan }
function Ok($m) { Write-Host "  OK   $m" -ForegroundColor Green }
function Warn($m) { Write-Host "  WARN $m" -ForegroundColor Yellow }
function Die($m) { Write-Host "`n  ERROR: $m" -ForegroundColor Red; Write-Host ""; exit 1 }

Say ""
Say "=== make-offline-usb : preparing an OFFLINE macOS installer stick ==="
Say ""

# ---------------------------------------------------------------- sanity ----
$id = [Security.Principal.WindowsIdentity]::GetCurrent()
if (-not (New-Object Security.Principal.WindowsPrincipal($id)).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Die "This needs Administrator. Right-click the .bat and 'Run as administrator'."
}

$disk = Get-Disk -Number $DiskNumber -ErrorAction SilentlyContinue
if (-not $disk) { Die "Disk $DiskNumber does not exist." }

Say ("Target: Disk {0}  {1}  {2:N1} GB  bus={3}" -f `
    $disk.Number, $disk.FriendlyName, ($disk.Size / 1GB), $disk.BusType)
Say ""

$phys = Get-PhysicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DeviceId -eq $disk.Number }
$isRemovable = $false
if ($phys) { $isRemovable = ($phys.MediaType -eq 'Removable') }
# a USB-attached external HDD reports MediaType 'HDD', not 'Removable', so the
# bus type is the real signal
if ($disk.BusType -eq 'USB') { $isRemovable = $true }
if ($disk.IsBoot -or $disk.IsSystem) { $isRemovable = $false }

if (-not $isRemovable) {
    Warn "Disk $DiskNumber is not a USB disk (bus: $($disk.BusType))."
    Warn "The 1401 app and this script only work on USB drives."
    $answer = Read-Host "  Type YES to continue anyway"
    if ($answer -ne "YES") { Die "Stopped." }
}

# ------------------------------------------------- save what is on it now ----
$oldVol = $null
try {
    $oldVol = Get-Partition -DiskNumber $DiskNumber -ErrorAction Stop |
             Where-Object { $_.DriveLetter } | Select-Object -First 1
} catch { }

$stage = Join-Path $env:TEMP ("offline-usb-stage-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory -Force -Path $stage | Out-Null

if ($oldVol) {
    $root = "$($oldVol.DriveLetter):\"
    Say "Saving the current contents of $root ..."
    # Everything at the stick root is saved. The 1401 app leaves EFI\,
    # com.apple.recovery.boot\ and NullMoth\ (the NVIDIA driver payload for
    # installing into macOS later) - the last one is easy to lose on a
    # repartition, so nothing is left behind.
    foreach ($item in (Get-ChildItem -LiteralPath $root -Force)) {
        Copy-Item -LiteralPath $item.FullName -Destination $stage -Recurse -Force
        Ok ("saved {0}" -f $item.Name)
    }
} else {
    Die "No readable volume found on disk $DiskNumber. Run the 1401 app first so it writes the stick."
}

if (-not (Test-Path (Join-Path $stage "EFI"))) {
    Die "No EFI folder was found on the stick - the 1401 app has not written it yet."
}

# --------------------------------------------- the older recovery swap ----
# A Sonoma-or-later recovery environment (Sequoia's is) does not allow mounting
# FAT32 or ExFAT volumes, so it cannot see the payload partition. An older one
# (Monterey) can. That is UnPlugged's own documented workaround.
$recovery = Join-Path $stage "com.apple.recovery.boot"
if ($KeepCurrentRecovery) {
    Say ""
    Say "Keeping the recovery that is already on the stick (-KeepCurrentRecovery)."
    Warn "If the UNPLUGGED volume does not show up in the recovery's Terminal,"
    Warn "run this again WITHOUT that switch to swap in the older recovery."
} else {
    $older = Join-Path $KitRoot "08-offline-installer\older-recovery"
    if (Test-Path -LiteralPath $older) {
        $bs = Get-ChildItem -LiteralPath $older -Filter "BaseSystem.dmg" -ErrorAction SilentlyContinue
        if ($bs) {
            if (Test-Path -LiteralPath $recovery) {
                Get-ChildItem -LiteralPath $recovery -File | Remove-Item -Force -ErrorAction SilentlyContinue
            } else {
                New-Item -ItemType Directory -Force -Path $recovery | Out-Null
            }
            Copy-Item -LiteralPath $bs.FullName -Destination $recovery -Force
            $cl = Get-ChildItem -LiteralPath $older -Filter "BaseSystem.chunklist" -ErrorAction SilentlyContinue
            if ($cl) { Copy-Item -LiteralPath $cl.FullName -Destination $recovery -Force }
            Ok "recovery image swapped for the older (Monterey) one"
            Say "   A Sequoia/Sonoma recovery cannot mount ExFAT; the older one can."
        } else {
            Warn "older-recovery\BaseSystem.dmg not found - keeping the recovery that is on the stick"
        }
    } else {
        Warn "older-recovery folder not found - keeping the recovery that is on the stick"
    }
}

# ------------------------------------------------------------- repartition ----
Say ""
Say "Repartitioning disk $DiskNumber ..."
if ($PSCmdlet.ShouldProcess("Disk $DiskNumber", "Wipe and lay out FAT32 + ExFAT")) {
    Clear-Disk -Number $DiskNumber -RemoveData -RemoveOEM -Confirm:$false
    Initialize-Disk -Number $DiskNumber -PartitionStyle GPT -Confirm:$false
    Ok "wiped, GPT"

    $p1 = New-Partition -DiskNumber $DiskNumber -Size ($FatSizeGB * 1GB) -AssignDriveLetter
    Format-Volume -Partition $p1 -FileSystem FAT32 -NewFileSystemLabel $FatLabel `
                   -Force -Confirm:$false | Out-Null
    $fatRoot = "$($p1.DriveLetter):\"
    Ok ("FAT32 partition: {0}  {1} GB" -f $fatRoot, $FatSizeGB)

    $p2 = New-Partition -DiskNumber $DiskNumber -UseMaximumSize -AssignDriveLetter
    try {
        Format-Volume -Partition $p2 -FileSystem ExFAT -NewFileSystemLabel $ExfatLabel `
                       -AllocationUnitSize 256KB -Force -Confirm:$false | Out-Null
    } catch {
        Format-Volume -Partition $p2 -FileSystem ExFAT -NewFileSystemLabel $ExfatLabel `
                       -Force -Confirm:$false | Out-Null
        Warn "could not set a 256 KB allocation unit; using the default (keep it <= 1024 KB)"
    }
    $exfatRoot = "$($p2.DriveLetter):\"
    Ok ("ExFAT partition : {0}  label {1}" -f $exfatRoot, $ExfatLabel)
} else {
    Say "Cancelled."
    exit 0
}

# ------------------------------------------------------------ copy files ----
Say ""
Say "Copying the EFI and recovery to $fatRoot ..."
Copy-Item -LiteralPath (Join-Path $stage "EFI") -Destination $fatRoot -Recurse -Force
if (Test-Path -LiteralPath $recovery) {
    Copy-Item -LiteralPath $recovery -Destination $fatRoot -Recurse -Force
}
Ok "EFI\ and com.apple.recovery.boot\ are on the FAT32 partition"

$unplugged = Join-Path $KitRoot "08-offline-installer\UnPlugged-main\UnPlugged.command"
if (Test-Path -LiteralPath $unplugged) {
    Copy-Item -LiteralPath $unplugged -Destination (Join-Path $exfatRoot "UnPlugged.command") -Force
    Ok "UnPlugged.command is on the ExFAT partition"
} else {
    Warn "UnPlugged.command not found at $unplugged"
}

# The Realtek StatusBarApp utility was staged at the old stick root by
# finish-efi.bat --wifi. The repartition wiped it, so it has to go to the
# ExFAT partition - without it the dongle is visible in the installer but
# cannot connect.
$sb = Join-Path $stage "StatusBarApp"
if (-not (Test-Path -LiteralPath $sb)) {
    # it was never on the stick (finish-efi --wifi may not have run here yet)
    $sb = Join-Path $KitRoot "05-wifi\StatusBarApp"
}
if (Test-Path -LiteralPath $sb) {
    Copy-Item -LiteralPath $sb -Destination $exfatRoot -Recurse -Force
    Ok "StatusBarApp utility carried over to the ExFAT partition"
} else {
    Warn "StatusBarApp was not found - run finish-efi.bat --wifi before this"
    Warn "  (without it the Realtek dongle appears in the installer but cannot connect)"
}

# Everything else the 1401 app left at the stick root goes to the ExFAT
# partition too - most importantly NullMoth\, which holds the NVIDIA driver
# payload you install into macOS after the system is up. It must survive.
foreach ($item in (Get-ChildItem -LiteralPath $stage -Force)) {
    if ($item.Name -in @("EFI", "com.apple.recovery.boot", "StatusBarApp")) { continue }
    Copy-Item -LiteralPath $item.FullName -Destination $exfatRoot -Recurse -Force
    Ok ("carried over {0} to the ExFAT partition" -f $item.Name)
}

# The whole kit, copied onto the drive. This is what survives into macOS:
# the internal SSD is erased by the installer, so anything still needed from
# inside macOS (the 1401 Mac app for the NVIDIA driver, the SSDT, the WiFi
# driver) has to live on the UNPLUGGED partition.
$kitCopied = $false
if ($KitFolder -and (Test-Path -LiteralPath $KitFolder)) {
    $dst = Join-Path $exfatRoot "kit"
    Say ""
    Say "Copying the kit from $KitFolder ..."
    New-Item -ItemType Directory -Force -Path $dst | Out-Null
    Copy-Item -Path (Join-Path $KitFolder "*") -Destination $dst -Recurse -Force
    $total = (Get-ChildItem -LiteralPath $dst -File -Recurse | Measure-Object -Property Length -Sum).Sum
    Ok ("kit copied: {0:N1} GB in {1}" -f ($total / 1GB), $dst)
    $kitCopied = $true
} elseif ($KitFolder) {
    Warn "kit folder not found: $KitFolder"
}

# A payload downloaded on another machine can be copied straight onto the
# ExFAT partition, so the big download never has to happen on a slow link.
$payloadCopied = $false
if ($PayloadFolder -and (Test-Path -LiteralPath $PayloadFolder)) {
    # The payload goes in the volume ROOT, not a subfolder: UnPlugged.command
    # looks for "$dir/InstallAssistant.pkg" where $dir is its own directory.
    Say ""
    Say "Copying the macOS payload from $PayloadFolder ..."
    Copy-Item -Path (Join-Path $PayloadFolder "*") -Destination $exfatRoot -Recurse -Force
    $total = (Get-ChildItem -LiteralPath $exfatRoot -File | Measure-Object -Property Length -Sum).Sum
    Ok ("payload copied: {0:N1} GB in the root of {1}" -f ($total / 1GB), $exfatRoot)
    $payloadCopied = $true
} elseif ($PayloadFolder) {
    Warn "payload folder not found: $PayloadFolder"
}

Write-Host ""
Write-Host "  ---------------------------------------------------------------" -ForegroundColor Cyan
if ($payloadCopied) {
    Write-Host "   The macOS payload is already on the drive. Nothing left to do." -ForegroundColor Cyan
    Write-Host "  ---------------------------------------------------------------" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "   Boot the drive from the Ryzen PC, open Terminal in the macOS"
    Write-Host "   recovery environment, and run:"
    Write-Host ""
    Write-Host "       /Volumes/$ExfatLabel/UnPlugged.command"
    Write-Host ""
    exit 0
}
Write-Host "   NEXT: download the macOS payload onto the UNPLUGGED volume" -ForegroundColor Cyan
Write-Host "  ---------------------------------------------------------------" -ForegroundColor Cyan
Write-Host ""
Write-Host "   1. Open a NEW command prompt (so the new drive letter is picked up)."
Write-Host "   2. cd \"$KitRoot\08-offline-installer\""
Write-Host "   3. download-macos-files.bat"
Write-Host ""
Write-Host "   That downloads InstallAssistant.pkg (about 15.7 GB for macOS 15.8)."
Write-Host "   The drive needs to be at least 32 GB."
Write-Host ""
Write-Host "   When the download finishes, the drive is ready. Boot it, open Terminal"
Write-Host "   in the macOS recovery environment, and run:"
Write-Host ""
Write-Host "       /Volumes/$ExfatLabel/UnPlugged.command"
Write-Host ""
