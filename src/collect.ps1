# =====================================================================
#  Kalea RAID Dashboard - raccolta dati
#  Legge stato RAID e SMART della scheda NVMe RAID (Marvell 88NR2241)
#  tramite mnv_cli.exe e genera dashboard.html + dashboard.hta
#  Gira come attivita' pianificata "Kalea Dashboard" (SYSTEM)
#  @otech
# =====================================================================
param(
    [string]$Cli  = "C:\Tools\Kalea\win\64\mnv_cli.exe",
    [string]$Base = "C:\Tools\Kalea"
)

$ErrorActionPreference = 'Stop'
$scripts  = Join-Path $Base 'scripts'
$dash     = Join-Path $Base 'dashboard'
$histFile = Join-Path $scripts 'history.csv'
$logFile  = Join-Path $scripts 'collect.log'
$template = Join-Path $scripts 'template.html'
$outFile  = Join-Path $dash 'dashboard.html'
$giorni   = 30                                  # storico da conservare
$fmtData  = "yyyy-MM-dd'T'HH:mm:ss"

# --- Funzioni di lettura output mnv_cli ------------------------------
function Get-KV([string]$text) {
    # "Chiave   :   valore"  ->  hashtable
    $h = @{}
    foreach ($l in ($text -split "`r?`n")) {
        if ($l -match '^\s*([^:]+?)\s*:\s*(.*?)\s*$') { $h[$matches[1]] = $matches[2] }
    }
    $h
}
function Get-Blocks([string]$text, [string]$header) {
    # Divide l'output in blocchi che iniziano con $header (es. "PD ID:")
    $h = [regex]::Escape($header)
    [regex]::Split($text, "(?m)^(?=\s*$h)") | Where-Object { $_ -match "^\s*$h" }
}
function Num($s) { if ("$s" -match '\d+') { [int]$matches[0] } else { $null } }
function Run-Cli([string[]]$a) {
    $ErrorActionPreference = 'Continue'   # PS 5.1: stderr del tool non deve bloccare
    $out = & $Cli @a 2>&1 | Out-String
    if (-not $out.Trim()) { throw "mnv_cli $($a -join ' ') non ha restituito dati" }
    $out
}

# --- Raccolta --------------------------------------------------------
New-Item -ItemType Directory -Force -Path $scripts, $dash | Out-Null
$now  = Get-Date
$data = [ordered]@{
    updated = $now.ToString($fmtData)
    host    = $env:COMPUTERNAME
    ok      = $true
    error   = ''
    vds     = @()
    disks   = @()
    history = @()
}

try {
    if (-not (Test-Path $Cli)) { throw "mnv_cli.exe non trovato: $Cli" }

    # Volumi RAID
    $vds = foreach ($b in (Get-Blocks (Run-Cli @('info', '-o', 'vd')) 'VD ID:')) {
        $k = Get-KV $b
        [ordered]@{
            id     = $k['VD ID']
            name   = $k['Name']
            status = $k['Status']
            mode   = $k['RAID Mode']
            size   = $k['size']
            pds    = $k['PDs']
        }
    }

    # Dischi fisici + SMART
    $disks = foreach ($b in (Get-Blocks (Run-Cli @('info', '-o', 'pd')) 'PD ID:')) {
        $k  = Get-KV $b
        $id = $k['PD ID']
        $s  = Get-KV (Run-Cli @('smart', '-i', $id))
        [ordered]@{
            id     = $id
            model  = $k['Model']
            serial = $k['Serial']
            size   = $k['Size']
            fw     = $k['Firmware version']
            temp   = (Num $s['Composite Temperature'])
            wear   = (Num $s['Percentage Used'])
            crit   = $s['Critical Warning']
            media  = (Num $s['Media and Data Integrity Errors'])
        }
    }

    $data.vds   = @($vds   | Where-Object { $_ })
    $data.disks = @($disks | Where-Object { $_ })
    if ($data.disks.Count -eq 0) { throw "Nessun disco letto da mnv_cli" }
}
catch {
    $data.ok    = $false
    $data.error = $_.Exception.Message
}

# --- Storico (ultimi $giorni giorni) ---------------------------------
$hist = @()
if (Test-Path $histFile) { $hist = @(Import-Csv $histFile) }
if ($data.ok) {
    $hist += [pscustomobject]@{
        date  = $data.updated
        raid  = (@($data.vds   | ForEach-Object { $_.status }) -join '/')
        temps = (@($data.disks | ForEach-Object { $_.temp })   -join ';')
    }
}
$limite = $now.AddDays(-$giorni)
$hist = @($hist | Where-Object {
    [datetime]::ParseExact($_.date, $fmtData, $null) -ge $limite
})
if ($hist.Count) { $hist | Export-Csv $histFile -NoTypeInformation -Encoding UTF8 }

$data.history = @($hist | ForEach-Object {
    [ordered]@{ d = $_.date; t = @($_.temps -split ';' | ForEach-Object { Num $_ }) }
})

# --- Generazione pagine (.html per browser, .hta con pulsante Aggiorna)
$htaFile = [IO.Path]::ChangeExtension($outFile, '.hta')
$tpl     = Get-Content $template -Raw -Encoding UTF8
$utf8    = New-Object Text.UTF8Encoding $false
$icona   = Join-Path $scripts 'logo.ico'
$htaTag  = '<HTA:APPLICATION ID="kalea" APPLICATIONNAME="Kalea Dashboard" SINGLEINSTANCE="yes" ' +
           "WINDOWSTATE=`"normal`" ICON=`"$icona`">"

foreach ($v in @(@{ file = $outFile; hta = $false }, @{ file = $htaFile; hta = $true })) {
    $data['hta']  = $v.hta
    $data['self'] = $v.file
    $json = ConvertTo-Json -InputObject $data -Depth 6 -Compress
    $page = $tpl.Replace('__DATA__', $json)
    if ($v.hta) { $page = ([regex]'<title>').Replace($page, "$htaTag`r`n<title>", 1) }
    $tmp = "$($v.file).tmp"
    try {
        [IO.File]::WriteAllText($tmp, $page, $utf8)
        Move-Item $tmp $v.file -Force
    } catch {
        Add-Content $logFile "$($now.ToString('yyyy-MM-dd HH:mm:ss')) AVVISO: impossibile scrivere $($v.file): $($_.Exception.Message)"
    }
}

$esito = if ($data.ok) { 'OK' } else { "ERRORE: $($data.error)" }
Add-Content $logFile "$($now.ToString('yyyy-MM-dd HH:mm:ss')) $esito"
$righe = @(Get-Content $logFile)
if ($righe.Count -gt 200) { $righe[-200..-1] | Set-Content $logFile }
