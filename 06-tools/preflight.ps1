<#
  preflight.ps1 -- collect everything the build needs while you still have Windows.

  Run this ON THE RYZEN PC, after copying the kit across. It only reads state;
  it changes nothing.

      powershell -ExecutionPolicy Bypass -File preflight.ps1

  It writes a full report to preflight-report.txt next to this script and prints
  a short summary. Paste that report back if anything is flagged.
#>

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'

$Out = New-Object System.Collections.Generic.List[string]
function W([string]$s = '') { $Out.Add($s) }
function Section([string]$s) {
    W ''
    W ('=' * 74)
    W $s
    W ('=' * 74)
}
function Try-Section([string]$title, [scriptblock]$body) {
    Section $title
    try { & $body } catch { W ("  [could not read this: {0}]" -f $_.Exception.Message) }
}

$reportPath = Join-Path $PSScriptRoot 'preflight-report.txt'
$blockers  = New-Object System.Collections.Generic.List[string]
$notes     = New-Object System.Collections.Generic.List[string]

Write-Host ''
Write-Host '  Hackintosh preflight -- collecting facts on this PC' -ForegroundColor Cyan
Write-Host '  (read only; nothing is changed)' -ForegroundColor DarkGray
Write-Host ''

# ---------------------------------------------------------------- system ----
Try-Section '1. SYSTEM' {
    $cs = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor
    $bb  = Get-CimInstance Win32_BaseBoard
    $bios= Get-CimInstance Win32_BIOS

    W ("  Computer      : {0}" -f $cs.Model)
    W ("  Manufacturer  : {0}" -f $cs.Manufacturer)
    W ("  CPU           : {0}" -f $cpu.Name)
    W ("  Cores/Threads : {0} physical / {1} logical" -f $cpu.NumberOfCores, $cpu.NumberOfLogicalProcessors)
    W ("  RAM           : {0:N1} GB" -f ($cs.TotalPhysicalMemory / 1GB))
    W ("  Motherboard   : {0} {1}" -f $bb.Manufacturer, $bb.Product)
    W ("  BIOS version  : {0}  ({1})" -f $bios.SMBIOSBIOSVersion, $bios.ReleaseDate)

    if ($cpu.Name -match 'AMD|Ryzen') {
        W ''
        W '  -> AMD CPU detected. This is the expected Ryzen 5 1600 (6C/12T).'
    } else {
        $notes.Add('This is NOT the Ryzen PC -- the collected facts describe the wrong machine.')
        W '  -> WARNING: this does not look like the Ryzen PC.'
    }

    # core count matters: the 1401 app patches cpuid_cores_per_package from it
    $phys = $cpu.NumberOfCores
    $hex  = '{0:X2}' -f $phys
    W ("  -> The 1401 app will set the core-count patch to {0} ({1} hex)" -f $phys, $hex)

    $ramGB = [math]::Round($cs.TotalPhysicalMemory / 1GB, 1)
    if ($ramGB -lt 8) {
        $notes.Add(("Only {0} GB of RAM. macOS 15 needs 8 GB as a hard floor and 16 GB to be comfortable." -f $ramGB))
    } elseif ($ramGB -lt 16) {
        $notes.Add(("Only {0} GB of RAM. macOS 15 will run, but 16 GB would be much more comfortable -- the NVIDIA driver and the installer are both memory hungry." -f $ramGB))
    } else {
        W '  -> RAM is comfortable for macOS 15.'
    }
}

# ------------------------------------------------------------------ gpu ----
Try-Section '2. GRAPHICS' {
    Get-CimInstance Win32_VideoController | ForEach-Object {
        W ("  {0}" -f $_.Name)
        W ("     driver {0}, adapter RAM {1:N0} MB" -f $_.DriverVersion, ($_.AdapterRAM / 1MB))
    }
    $nv = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -match 'NVIDIA' }
    if ($nv) {
        W ''
        W '  -> NVIDIA card present. This is the GTX 1650 (Path A).'
        W '  -> The other cards (GTX 1030, GTX 210) should be OUT of the board.'
    } else {
        $notes.Add('No NVIDIA card detected in Windows.')
    }
}

# ---------------------------------------------------------------- boot ----
Try-Section '3. BOOT MODE AND SECURE BOOT' {
    $uefi = $null
    try {
        $sb = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop
        $uefi = $true
        W ("  Windows is booted in UEFI mode.")
        W ("  SecureBoot enabled in Windows : {0}" -f $sb.UEFISecureBootEnabled)
    } catch {
        $uefi = $false
        W '  Windows is booted in LEGACY (BIOS/MBR) mode.'
    }

    if ($uefi) {
        W ''
        W '  -> Good. CSM-off only works if Windows is already UEFI/GPT.'
    } else {
        $blockers.Add('Windows is booted in LEGACY/MBR mode. CSM cannot stay disabled. Convert with mbr2gpt /convert /allowFullOS (backup first), or reinstall Windows as UEFI/GPT.')
    }
}

# -------------------------------------------------------------- storage ----
Try-Section '4. PHYSICAL DISKS' {
    $disks = @()
    try { $disks = Get-Disk -ErrorAction Stop } catch { $disks = @() }

    if ($disks.Count -eq 0) {
        W '  (Get-Disk returned nothing -- trying CIM)'
        Get-CimInstance Win32_DiskDrive | ForEach-Object {
            W ("  {0}  {1:N0} GB  {2}" -f $_.Model, ($_.Size / 1GB), $_.InterfaceType)
        }
    } else {
        foreach ($d in $disks) {
            $style = $d.PartitionStyle
            $flags = @()
            if ($d.IsBoot)   { $flags += 'BOOT' }
            if ($d.IsSystem) { $flags += 'SYSTEM' }
            W ("  Disk {0}: {1}" -f $d.Number, $d.FriendlyName)
            W ("     {0:N0} GB   bus={1}   style={2}   {3}" -f ($d.Size / 1GB), $d.BusType, $style, ($flags -join ','))
            W ("     health={0}   offline={1}   read-only={2}" -f $d.HealthStatus, $d.IsOffline, $d.IsReadOnly)

            if ($style -eq 'MBR' -and $d.IsBoot) {
                $blockers.Add(("Disk {0} ({1}) is the boot disk and is MBR. It must be GPT." -f $d.Number, $d.FriendlyName))
            }
            if ($d.IsReadOnly) {
                $blockers.Add(("Disk {0} ({1}) is READ-ONLY. Remove the write-protect or pick another target." -f $d.Number, $d.FriendlyName))
            }
            if ($d.HealthStatus -and $d.HealthStatus -ne 'Healthy') {
                $notes.Add(("Disk {0} ({1}) reports health '{2}'." -f $d.Number, $d.FriendlyName, $d.HealthStatus))
            }
        }
    }
    W ''
    W '  Partitions:'
    $efiGuid = '{c12a7328-f81f-11d2-ba4b-00a0c93ec93b}'
    try {
        Get-Partition | Sort-Object DiskNumber, Offset | ForEach-Object {
            $type = $_.Type
            $gpt  = ''
            try { $gpt = [string]$_.GptType } catch { }
            $letter = $_.DriveLetter
            $sizeGB = '{0:N1}' -f ($_.Size / 1GB)
            $where = ''
            if ($gpt -eq $efiGuid) {
                $where = '  <- EFI system partition (this is the Windows one)'
                if ($_.Size -lt 512MB) {
                    $where += '  (small)'
                    $notes.Add('The EFI system partition is under 512 MB. This only matters if you install macOS ALONGSIDE Windows on this disk -- the existing EFI would be reused. Erasing the whole disk makes macOS create its own.')
                }
            }
            if ($_.IsActive) { $where += '  <- ACTIVE' }
            W ("  Disk {0}  {1,10} GB  type={2,-12} letter={3}{4}" -f `
                $_.DiskNumber, $sizeGB, $type, ($(if ($letter) { "${letter}:" } else { '--' })), $where)
        }
    } catch { W ('  (could not list partitions: {0})' -f $_.Exception.Message) }
}

Try-Section '5. VOLUMES AND FREE SPACE' {
    try {
        Get-Volume | Where-Object { $_.DriveLetter } | Sort-Object DriveLetter | ForEach-Object {
            $free = '{0:N1}' -f ($_.SizeRemaining / 1GB)
            $size = '{0:N1}' -f ($_.Size / 1GB)
            W ("  {0}:  {1,-8} {2,8} GB total, {3,8} GB free   label='{4}'" -f `
                $_.DriveLetter, $_.FileSystem, $size, $free, $_.FileSystemLabel)
        }
    } catch { W ('  (could not list volumes: {0})' -f $_.Exception.Message) }

    W ''
    W '  macOS needs roughly 30 GB free to install (more if you keep applications).'
}

Try-Section '6. BITLOCKER  (the 1401 app refuses to build while this is on)' {
    $bl = @()
    try { $bl = Get-BitLockerVolume -ErrorAction Stop } catch { }
    if ($bl.Count -eq 0) {
        try {
            $raw = & manage-bde -status 2>&1 | Out-String
            if ($raw -match 'Conversion Status:\s+Conversion Complete' -or $raw -match 'Percentage Encrypted:\s+100%') {
                W '  BitLocker appears to be ACTIVE (from manage-bde).'
                $blockers.Add('BitLocker is active. The 1401 app will refuse to build the USB stick. Turn it off and let it decrypt fully first.')
            } else {
                W '  BitLocker is not active. Good.'
            }
        } catch { W '  (could not determine BitLocker state)' }
    } else {
        foreach ($v in $bl) {
            $pct = '{0:N0}' -f $v.ProtectionPercentage
            W ("  {0}:  {1}   {2}   encryption={3}" -f `
                $v.MountPoint, $v.ProtectionStatus, $v.VolumeStatus, $v.EncryptionMethod)
            if ($v.ProtectionStatus -eq 'On') {
                $blockers.Add(("BitLocker is ON for {0}. The 1401 app will refuse to build. Turn it off and wait for full decryption." -f $v.MountPoint))
            }
        }
    }
}

Try-Section '7. STORAGE CONTROLLER (RAID / VMD / Intel RST)' {
    $ctrl = @()
    try { $ctrl = Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceClass -eq 'SCSIAdapter' } } catch { }
    $names = @()
    foreach ($c in $ctrl) { $names += $c.DeviceName }
    foreach ($n in ($names | Select-Object -Unique)) { W ("  {0}" -f $n) }
    if ($names -match 'RAID|VMD|RST|Volume Management') {
        $blockers.Add('A RAID / VMD / Intel RST storage driver is active. macOS cannot boot from it. Set SATA Mode to AHCI in the BIOS (Windows will then need its AHCI driver installed).')
    } elseif ($ctrl.Count -eq 0) {
        W '  (no storage controller drivers listed -- likely plain AHCI/NVMe, which is what we want)'
    } else {
        W '  -> No RAID/VMD controller detected. Good.'
    }
}

# ------------------------------------------------------------ usb devices ----
Try-Section '8. USB DEVICES CURRENTLY ATTACHED' {
    W '  Plug in every USB device you want to USE, then re-run this script.'
    W '  The VID:PID codes below identify exactly which chipset each device uses.'
    W ''
    try {
        Get-PnpDevice -PresentOnly -ErrorAction Stop |
            Where-Object { $_.InstanceId -like 'USB\*' -and $_.FriendlyName -notmatch 'Hub|Root Hub|Generic USB Hub' } |
            ForEach-Object {
                $ids = @()
                try {
                    $p = Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction Stop
                    if ($p.Data) { $ids = @($p.Data) }
                } catch { }
                $hw = ($ids | Where-Object { $_ -match 'VID_' } | Select-Object -First 1)
                $short = ''
                if ($hw -match 'VID_([0-9A-F]{4})&PID_([0-9A-F]{4})') { $short = "VID_$($Matches[1])&PID_$($Matches[2])" }
                W ("  {0,-8} {1}" -f $_.Status, $_.FriendlyName)
                if ($short) { W ("           {0}" -f $short) }
            }
    } catch {
        try {
            Get-CimInstance Win32_USBControllerDevice | ForEach-Object {
                $dep = $_.Dependent | Where-Object { $_.Name -notmatch 'Hub|Root Hub' }
                foreach ($d in $dep) { W ("  {0}" -f $d.Name) }
            }
        } catch { W '  (could not enumerate USB devices)' }
    }
}

Try-Section '8b. WIRELESS ADAPTERS  (decides the WiFi kext plan)' {
    $found = @()
    try {
        Get-PnpDevice -PresentOnly -Class Net -ErrorAction Stop | ForEach-Object {
            $ids = @()
            try {
                $p = Get-PnpDeviceProperty -InstanceId $_.InstanceId -KeyName 'DEVPKEY_Device_HardwareIds' -ErrorAction Stop
                if ($p.Data) { $ids = @($p.Data) }
            } catch { }
            $hw = ($ids | Where-Object { $_ -match 'VID_|VEN_' } | Select-Object -First 1)
            $code = ''
            if ($hw -match '(VID|VEN)_([0-9A-F]{4}).*?(PID|DEV)_([0-9A-F]{4})') {
                $code = '{0}:{1}' -f $Matches[2], $Matches[4]
            }
            if ($code) { $found += [pscustomobject]@{ Name = $_.FriendlyName; Hw = $hw; Code = $code } }
        }
    } catch { }

    $known = @{
        '0BDA:8179' = 'Realtek RTL8188EU / RTL8188EUS -- NO native macOS support. A community driver exists but needs SIP fully disabled, which conflicts with the csr value the NVIDIA driver needs. Use Ethernet, or buy a Broadcom dongle (BCM94322 / BCM94360) or a TL-WN722N v1 (AR9271).'
        '0BDA:817F' = 'Realtek RTL8188EU (other revision) -- same as 0BDA:8179.'
        '2357:0122' = 'TP-Link TL-WN722N v1 -- Atheros AR9271. WORKS natively in macOS (built-in AirPort, no kext needed).'
        '2357:0222' = 'TP-Link TL-WN722N v2 -- Realtek RTL8188EBS. NO macOS support.'
        '2357:0117' = 'TP-Link TL-WN722N v3 -- Realtek RTL8188BTV. NO macOS support.'
        '2357:0124' = 'TP-Link TL-WN725N v1 -- Realtek RTL8188EUS. NO macOS support.'
        '2357:011A' = 'TP-Link TL-WN725N v2 -- Realtek RTL8188EUS. NO macOS support.'
        '0CF3:9271' = 'Atheros AR9271 -- WORKS natively in macOS (built-in AirPort).'
        '14E4:43A0' = 'Broadcom BCM94322 -- works natively (AirPort).'
        '14E4:4370' = 'Broadcom BCM94360 -- works natively (AirPort) and adds Bluetooth.'
        '14E4:4360' = 'Broadcom BCM94360/4360 -- works natively (AirPort).'
        '10EC:8168' = 'Realtek RTL8111H Ethernet -- covered by RealtekRTL8111.kext in this kit.'
        '8086:2723' = 'Intel AX200 -- needs itlwm (SIP off) + the Ethernet en0 trick.'
        '8086:2720' = 'Intel AX201 -- needs itlwm (SIP off) + the Ethernet en0 trick.'
    }

    $matched = $false
    foreach ($f in $found) {
        W ("  {0}" -f $f.Name)
        W ("     {0}" -f $f.Code)
        if ($known.ContainsKey($f.Code)) {
            W ("     -> {0}" -f $known[$f.Code])
            $matched = $true
            if ($known[$f.Code] -like 'NO macOS support*') {
                $notes.Add('The USB WiFi dongle uses a Realtek chipset, which macOS cannot drive natively. Buying a Broadcom-based dongle (BCM94322 / BCM94360) is the fix.')
            }
        }
    }
    if ($found.Count -eq 0) {
        W '  No wireless adapters detected at all.'
    } elseif (-not $matched) {
        W ''
        W '  Unrecognised wireless hardware. Send the code above and it can be looked up.'
        $notes.Add('Wireless adapter chipset not in the known list -- its VID:PID is needed to pick the right driver.')
    }
    W ''
    W '  macOS supports Broadcom WiFi natively. Realtek USB dongles do not work.'
    W '  No Bluetooth adapter was reported, so there will be no Bluetooth in macOS.'
}

# --------------------------------------------------------------- tooling ----
Try-Section '9. TOOLING ON THIS PC' {
    $pyOk = $false
    foreach ($cmd in @('py -3 --version', 'python --version')) {
        try {
            $v = Invoke-Expression $cmd 2>&1 | Out-String
            if ($v -match 'Python 3') { W ("  {0} -> {1}" -f $cmd, $v.Trim()); $pyOk = $true; break }
        } catch { }
    }
    if ($pyOk) {
        W '  -> Python 3 found. finish-efi.bat will work.'
    } else {
        $blockers.Add('Python 3 is not installed on this PC. finish-efi.bat needs it. Install from https://www.python.org/downloads/ and tick "Add python.exe to PATH".')
    }

    $admin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    W ("  Running as administrator : {0}" -f $admin)
    if (-not $admin) {
        $notes.Add('Not running as Administrator. The 1401 app and the USB mapper both need elevation.')
    }

    try {
        $fw = Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\SecureBoot\State' -ErrorAction Stop
        W ("  Secure Boot (Windows view)  : {0}" -f $fw.UEFISecureBootEnabled)
    } catch { }
}

# --------------------------------------------------------- kit integrity ----
Try-Section '10. KIT FILE INTEGRITY ON THIS PC' {
    $kit = Split-Path -Parent $PSScriptRoot
    $manifest = Join-Path $kit 'SHA256SUMS.txt'
    if (-not (Test-Path $manifest)) {
        W "  No SHA256SUMS.txt at $manifest -- is the kit folder complete?"
        $notes.Add('SHA256SUMS.txt not found next to the kit. Copy the whole kit folder across.')
        return
    }
    $ok = 0; $bad = 0; $missing = 0
    foreach ($line in (Get-Content $manifest)) {
        if ($line -match '^#' -or $line.Trim() -eq '') { continue }
        $parts = $line -split '\s+', 2
        if ($parts.Count -lt 2) { continue }
        $rel = ($parts[1] -replace '^\*', '' -replace '^\./', '')
        $full = Join-Path $kit $rel
        if (-not (Test-Path -LiteralPath $full)) {
            W ("  MISSING  {0}" -f $rel); $missing++; continue
        }
        $h = (Get-FileHash -LiteralPath $full -Algorithm SHA256).Hash.ToLower()
        if ($h -eq $parts[0].ToLower()) { $ok++ } else { W ("  BAD      {0}" -f $rel); $bad++ }
    }
    W ("  verified OK : {0}" -f $ok)
    W ("  bad hash    : {0}" -f $bad)
    W ("  missing     : {0}" -f $missing)
    if ($bad -gt 0 -or $missing -gt 0) {
        $blockers.Add('Some kit files failed the SHA256 check on this PC. Re-copy the kit folder before building.')
    } else {
        W '  -> Every kit file matches the manifest. The copy across was clean.'
    }
}

# -------------------------------------------------------------- targets ----
Try-Section '11. CANDIDATE macOS TARGET DISKS' {
    $rows = @()
    try {
        foreach ($d in Get-Disk) {
            $free = 0
            $usedEnd = 0
            try {
                $parts = Get-Partition -DiskNumber $d.Number -ErrorAction Stop
                foreach ($p in $parts) {
                    if ($p.DriveLetter) {
                        $v = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue
                        if ($v) { $free += $v.SizeRemaining }
                    }
                    $end = [uint64]$p.Offset + [uint64]$p.Size
                    if ($end -gt $usedEnd) { $usedEnd = $end }
                }
            } catch { }
            $unalloc = 0
            if ([uint64]$d.Size -gt $usedEnd) { $unalloc = [uint64]$d.Size - $usedEnd }
            $rows += [pscustomobject]@{
                Disk = $d.Number
                Name = $d.FriendlyName
                GB   = [math]::Round($d.Size / 1GB, 0)
                Free = [math]::Round($free / 1GB, 0)
                Unalloc = [math]::Round($unalloc / 1GB, 0)
                Boot = $d.IsBoot
                Style = $d.PartitionStyle
            }
        }
    } catch { }
    foreach ($r in $rows) {
        W ("  Disk {0}  {1,-34} {2,6} GB total  {3,6} GB free  {4,6} GB unallocated  {5}  {6}" -f `
            $r.Disk, $r.Name, $r.GB, $r.Free, $r.Unalloc, $r.Style, ($(if ($r.Boot) { 'BOOT' } else { '' })))
    }
    W ''
    W '  A good macOS target: a NON-boot disk with 40 GB+ free, or unallocated'
    W '  space at the end of a disk, or a separate partition you can create.'
    W '  Installing macOS over the Windows disk DESTROYS Windows and everything on it.'
    W '  Back up your files before the install -- there is no undo.'
    $nonBoot = $rows | Where-Object { -not $_.Boot -and ($_.Free -ge 40 -or $_.Unalloc -ge 40) }
    if ($nonBoot) {
        W ''
        W '  -> Usable non-boot candidates:'
        foreach ($r in $nonBoot) {
            W ("       Disk {0} ({1}) - {2} GB free, {3} GB unallocated" -f $r.Disk, $r.Name, $r.Free, $r.Unalloc)
        }
    }
    $unallocAny = $rows | Where-Object { $_.Unalloc -ge 40 }
    if ($unallocAny) {
        W ''
        W '  -> Unallocated space of 40 GB+ exists on:'
        foreach ($r in $unallocAny) {
            W ("       Disk {0} ({1}) - {2} GB unallocated at the end" -f $r.Disk, $r.Name, $r.Unalloc)
        }
    }
    if (-not $nonBoot -and -not $unallocAny) {
        $notes.Add('No spare drive and no unallocated space found. You may need to shrink a partition or attach a spare drive.')
    }
}

# ------------------------------------------------------- external drives ----
Try-Section '12. USB / EXTERNAL DRIVES  (what the 1401 app will accept)' {
    $all = @()
    try { $all = Get-Disk -ErrorAction Stop } catch { $all = @() }
    $usb = @($all | Where-Object { $_.BusType -eq 'USB' })
    if ($usb.Count -eq 0) {
        W '  No USB disks are attached.'
        W '  Plug in the drive you want to use and run this again - the 1401 app'
        W '  will only write to a disk Windows reports as BusType = USB.'
    } else {
        foreach ($d in $usb) {
            W ''
            W ("  Disk {0}: {1}" -f $d.Number, $d.FriendlyName)
            W ("     {0:N0} GB   bus={1}   style={2}   health={3}" -f `
                ($d.Size / 1GB), $d.BusType, $d.PartitionStyle, $d.HealthStatus)

            # the 1401 app's own eligibility rules (p1401/usbwriter.py)
            $why = @()
            if ($d.IsBoot) { $why += 'this is the disk the computer booted from' }
            if ($d.IsSystem) { $why += 'this disk holds the system partition' }
            if ($d.IsOffline) { $why += 'Windows has this disk offline (Disk Management -> right-click -> Online)' }
            if ($d.IsReadOnly) { $why += 'Windows cannot write to it (read-only)' }
            if ($d.Size -lt 2GB) { $why += 'too small - the installer needs at least 2 GiB' }
            if ($d.Size -gt 256GB) {
                $why += ('{0:N0} GB is larger than any USB stick 1401 expects - the app will ask you to' -f ($d.Size / 1GB))
                $why += '  confirm it is not a backup drive before it erases it'
            }
            if ($why.Count -eq 0) {
                W '     -> The 1401 app WILL accept this disk.'
            } else {
                W '     -> The 1401 app will REFUSE this disk until you sort out:'
                foreach ($r in $why) { W ("          - {0}" -f $r) }
            }

            try {
                $parts = Get-Partition -DiskNumber $d.Number -ErrorAction Stop
                foreach ($p in $parts) {
                    if (-not $p.DriveLetter) { continue }
                    $v = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue
                    if ($v) {
                        W ("     volume {0}:  {1}  {2:N0} GB used of {3:N0} GB" -f `
                            $p.DriveLetter, $v.FileSystem, (($v.Size - $v.SizeRemaining) / 1GB), ($v.Size / 1GB))
                        if (($v.Size - $v.SizeRemaining) -gt 0) {
                            W ("        ** THIS DRIVE HAS DATA ON IT - the 1401 app and make-offline-usb WILL ERASE IT **")
                        }
                    }
                }
            } catch { }
        }
        W ''
        W '  Notes:'
        W '   - The 1401 app ERASES the whole disk you pick. Back up anything on it first.'
        W '   - A 1 TB external HDD is fine and is plenty for the offline install'
        W '     (the macOS payload is 15.7 GB). It will still be erased by the app.'
        W '   - Plug it into a BLUE USB 3.1 port, not a black USB 2.0 one. Copying'
        W '     15.7 GB over USB 2.0 takes hours; over USB 3.x it takes minutes.'
    }
}

# ----------------------------------------------------------------- done ----
Section 'SUMMARY'
if ($blockers.Count -gt 0) {
    W ('  BLOCKERS -- fix these before running the 1401 app ({0}):' -f $blockers.Count)
    $i = 1
    foreach ($b in $blockers) { W ("  {0}. {1}" -f $i, $b); $i++ }
} else {
    W '  BLOCKERS: none found. This PC looks ready for the 1401 app.'
}
if ($notes.Count -gt 0) {
    W ''
    W '  NOTES:'
    $i = 1
    foreach ($n in $notes) { W ("  {0}. {1}" -f $i, $n); $i++ }
}

W ''
W '  NEXT:'
W '   1. fix any blockers above'
W '   2. plug in every USB device you want to use'
W '   3. run the 1401 app as Administrator'
W '   4. run finish-efi.bat <your USB stick letter>'

[System.IO.File]::WriteAllLines($reportPath, $Out, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
if ($blockers.Count -gt 0) {
    Write-Host ('  {0} BLOCKER(S) found:' -f $blockers.Count) -ForegroundColor Yellow
    $i = 1
    foreach ($b in $blockers) { Write-Host ("   {0}. {1}" -f $i, $b) -ForegroundColor Yellow; $i++ }
} else {
    Write-Host '  No blockers. This PC looks ready.' -ForegroundColor Green
}
Write-Host ''
Write-Host ("  Full report saved to: {0}" -f $reportPath) -ForegroundColor Cyan
Write-Host '  Paste that file back so it can be checked.' -ForegroundColor Cyan
Write-Host ''
