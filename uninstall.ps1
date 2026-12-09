# =====================================================================
#  Kalea RAID Dashboard - disinstallazione
#  PowerShell come amministratore:
#    powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 [-KeepData]
#  -KeepData  conserva lo storico (scripts\history.csv)
#  Il tool mnv_cli (cartella win) non viene toccato.
# =====================================================================
#Requires -RunAsAdministrator
param(
    [string]$InstallDir = 'C:\Tools\Kalea',
    [switch]$KeepData
)

Unregister-ScheduledTask -TaskName 'Kalea Dashboard' -Confirm:$false -ErrorAction SilentlyContinue
Remove-SmbShare -Name 'KaleaDash' -Force -ErrorAction SilentlyContinue
Remove-Item 'C:\Users\Public\Desktop\Dashboard Kalea.lnk', 'C:\Users\Public\Desktop\Aggiorna Kalea.lnk' -ErrorAction SilentlyContinue
Remove-Item (Join-Path $InstallDir 'dashboard') -Recurse -Force -ErrorAction SilentlyContinue

$scripts = Join-Path $InstallDir 'scripts'
if ($KeepData) {
    Get-ChildItem $scripts -Exclude 'history.csv' -ErrorAction SilentlyContinue | Remove-Item -Force
    Write-Host "Disinstallato. Storico conservato in $scripts\history.csv" -ForegroundColor Green
} else {
    Remove-Item $scripts -Recurse -Force -ErrorAction SilentlyContinue
    Write-Host "Disinstallato." -ForegroundColor Green
}
