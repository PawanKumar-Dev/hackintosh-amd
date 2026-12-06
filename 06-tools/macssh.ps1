# Run a local shell script on the macOS Hackintosh over SSH (key auth, no password).
# Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File macssh.ps1 -Script <path.sh>
#
# Transport note: the script is base64-encoded and piped through `base64 -D | bash`
# on the Mac. Piping raw bytes over stdin made PowerShell's StreamWriter prepend a
# UTF-8 BOM (EF BB BF), which made bash choke on line 1.

param(
    [Parameter(Mandatory = $true)]
    [string]$Script
)

$ErrorActionPreference = 'Stop'

$keyFile = 'C:\Users\Pk\AppData\Local\Temp\mcode_mac'
$target  = 'pk@10.103.143.113'
$sshExe  = 'C:\WINDOWS\System32\OpenSSH\ssh.exe'

if (-not (Test-Path $Script)) { Write-Error "script not found: $Script"; exit 1 }
if (-not (Test-Path $keyFile)) { Write-Error "ssh key not found: $keyFile"; exit 1 }

$bytes = [System.IO.File]::ReadAllBytes($Script)

# Strip UTF-8 BOM if present
if ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) {
    $bytes = $bytes[3..($bytes.Length - 1)]
}

# Normalise CRLF -> LF
$text  = [System.Text.Encoding]::UTF8.GetString($bytes) -replace "`r`n", "`n"
$bytes = [System.Text.Encoding]::UTF8.GetBytes($text)

$b64 = [Convert]::ToBase64String($bytes)
$remote = "echo $b64 | base64 -D | bash"

$psi = New-Object System.Diagnostics.ProcessStartInfo
$psi.FileName  = $sshExe
$psi.Arguments = "-i `"$keyFile`" -o StrictHostKeyChecking=accept-new -o BatchMode=yes -o ConnectTimeout=10 -o LogLevel=ERROR $target `"$remote`""
$psi.UseShellExecute = $false
$psi.RedirectStandardInput  = $true
$psi.RedirectStandardOutput = $true
$psi.RedirectStandardError  = $false

$proc = [System.Diagnostics.Process]::Start($psi)
$proc.StandardInput.Close()
$out = $proc.StandardOutput.ReadToEnd()
$proc.WaitForExit()

Write-Output $out
Write-Output "=== EXIT $($proc.ExitCode) ==="
