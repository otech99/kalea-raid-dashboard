@echo off
rem Kalea RAID Dashboard - aggiornamento manuale da un altro PC
rem Avvia sul server l'attivita' "Kalea Dashboard" e riapre la pagina.
rem Serve un account amministratore del server.
rem __SERVER__ viene sostituito da install.ps1 con il nome del server.

set SERVER=__SERVER__
echo Aggiornamento dashboard Kalea su %SERVER% in corso...
schtasks /run /s %SERVER% /tn "Kalea Dashboard" >nul 2>&1
if errorlevel 1 (
    echo.
    echo ERRORE: impossibile avviare l'aggiornamento sul server %SERVER%.
    echo Serve un account amministratore del server.
    echo.
    pause
    exit /b 1
)
echo Attendo 15 secondi...
timeout /t 15 /nobreak >nul
start "" "\\%SERVER%\KaleaDash\dashboard.html"
