$ErrorActionPreference = 'Stop'
$log = 'C:\Projects\hackintosh-amd\08-offline-installer\make-offline-usb.log'
try {
    Start-Transcript -Path $log -Force | Out-Null
    & 'C:\Projects\hackintosh-amd\08-offline-installer\make-offline-usb.ps1' `
        -DiskNumber 1 `
        -PayloadFolder 'C:\Projects\hackintosh-amd\90-local-kit\macos-payload-offline' `
        -KitFolder 'C:\Projects\hackintosh-amd' `
        -Confirm:$false
    $code = $LASTEXITCODE
    Write-Host "script finished, exit=$code"
} catch {
    Write-Host "ERROR: $_"
} finally {
    try { Stop-Transcript | Out-Null } catch {}
}
