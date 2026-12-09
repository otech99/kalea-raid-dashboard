# =====================================================================
#  Kalea RAID Dashboard - installazione
#  Da eseguire UNA volta sul server, in PowerShell come amministratore,
#  dalla cartella del repository:
#    powershell -ExecutionPolicy Bypass -File .\install.ps1
#
#  Parametri opzionali:
#    -InstallDir  cartella di installazione   (default C:\Tools\Kalea)
#    -CliPath     percorso di mnv_cli.exe     (default <InstallDir>\win\64\mnv_cli.exe)
#    -Ora         ora dell'aggiornamento giornaliero (default 12:00)
#    -NoShare     non creare la cartella condivisa
# =====================================================================
#Requires -RunAsAdministrator
param(
    [string]$InstallDir = 'C:\Tools\Kalea',
    [string]$CliPath    = '',
    [string]$Ora        = '12:00',
    [switch]$NoShare
)
$ErrorActionPreference = 'Stop'

if (-not $CliPath) { $CliPath = Join-Path $InstallDir 'win\64\mnv_cli.exe' }
$scripts = Join-Path $InstallDir 'scripts'
$dash    = Join-Path $InstallDir 'dashboard'
$src     = Join-Path $PSScriptRoot 'src'
$task    = 'Kalea Dashboard'
$share   = 'KaleaDash'
$desk    = 'C:\Users\Public\Desktop'

if (-not (Test-Path $CliPath)) {
    Write-Host "ATTENZIONE: mnv_cli.exe non trovato in $CliPath" -ForegroundColor Yellow
    Write-Host "La dashboard mostrera' un errore finche' il tool non e' presente (vedi README)." -ForegroundColor Yellow
}

# 1. File
New-Item -ItemType Directory -Force -Path $scripts, $dash | Out-Null
Copy-Item (Join-Path $src 'collect.ps1')   $scripts -Force
Copy-Item (Join-Path $src 'template.html') $scripts -Force
Copy-Item (Join-Path $PSScriptRoot 'assets\logo.ico') $scripts -Force
(Get-Content (Join-Path $src 'Aggiorna.bat') -Raw).Replace('__SERVER__', $env:COMPUTERNAME) |
    Set-Content (Join-Path $dash 'Aggiorna.bat') -Encoding ASCII -NoNewline
Write-Host "[1/5] File copiati in $InstallDir" -ForegroundColor Green

# 2. Cartella condivisa in sola lettura per tutti (Everyone tramite SID)
if (-not $NoShare) {
    $everyone = (New-Object Security.Principal.SecurityIdentifier 'S-1-1-0').Translate([Security.Principal.NTAccount]).Value
    if (-not (Get-SmbShare -Name $share -ErrorAction SilentlyContinue)) {
        New-SmbShare -Name $share -Path $dash -ReadAccess $everyone | Out-Null
    }
    # Permette ad Aggiorna.bat di avviare l'attivita' dagli altri PC
    Get-NetFirewallRule | Where-Object {
        $_.DisplayGroup -match 'Scheduled Tasks|attivit. pianificat' -and $_.DisplayGroup -match 'Remot'
    } | Enable-NetFirewallRule
    Write-Host "[2/5] Condivisione \\$env:COMPUTERNAME\$share pronta (sola lettura)" -ForegroundColor Green
} else {
    Write-Host "[2/5] Condivisione saltata (-NoShare)" -ForegroundColor Green
}

# 3. Attivita' pianificata giornaliera, come SYSTEM
$arg = "-NoProfile -ExecutionPolicy Bypass -File `"$scripts\collect.ps1`" -Cli `"$CliPath`" -Base `"$InstallDir`""
$action    = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $arg
$trigger   = New-ScheduledTaskTrigger -Daily -At $Ora
$principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings  = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 5) -StartWhenAvailable
Register-ScheduledTask -TaskName $task -Action $action -Trigger $trigger `
    -Principal $principal -Settings $settings -Force | Out-Null
Write-Host "[3/5] Attivita' pianificata '$task' creata (ogni giorno alle $Ora)" -ForegroundColor Green

# 4. Primo aggiornamento
Start-ScheduledTask -TaskName $task
$hta = Join-Path $dash 'dashboard.hta'
for ($i = 0; $i -lt 30 -and -not (Test-Path $hta); $i++) { Start-Sleep -Seconds 1 }
Start-Sleep -Seconds 2
if (Test-Path $hta) {
    Write-Host "[4/5] Dashboard generata" -ForegroundColor Green
    Get-Content (Join-Path $scripts 'collect.log') -Tail 1
} else {
    Write-Host "[4/5] Dashboard NON generata: controlla $scripts\collect.log" -ForegroundColor Red
}

# 5. Collegamento sul desktop (tutti gli utenti)
$ws = New-Object -ComObject WScript.Shell
$s  = $ws.CreateShortcut("$desk\Dashboard Kalea.lnk")
$s.TargetPath   = Join-Path $env:WINDIR 'System32\mshta.exe'
$s.Arguments    = "`"$hta`""
$s.IconLocation = Join-Path $scripts 'logo.ico'
$s.Save()
Remove-Item "$desk\Aggiorna Kalea.lnk" -ErrorAction SilentlyContinue
Write-Host "[5/5] Collegamento 'Dashboard Kalea' creato sul desktop" -ForegroundColor Green
