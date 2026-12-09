<p align="center">
  <img src="assets/logo.png" width="96" alt="Kalea RAID Dashboard">
</p>

<h1 align="center">Kalea RAID Dashboard</h1>

<p align="center">
  Dashboard leggera per monitorare RAID e dischi NVMe delle schede
  <b>PCIe NVMe RAID con chip Marvell 88NR2241</b> (es. KALEA-INFORMATIQUE) su Windows Server.<br>
  Nessuna installazione, nessun servizio sempre acceso: solo PowerShell e una pagina HTML.
</p>

<p align="center">
  <img src="docs/screenshot.png" alt="Dashboard - tutto OK" width="800">
</p>

---

## Perché

Le schede NVMe RAID non HPE/Dell/Lenovo non vengono monitorate dall'iLO/iDRAC del server e
il produttore fornisce solo un tool a riga di comando (`mnv_cli.exe`).
Questa dashboard legge quel tool una volta al giorno (o su richiesta) e mostra a colpo d'occhio
se il RAID e i dischi stanno bene.

## Funzionalità

- **Semaforo generale** (Tutto OK / Attenzione / Problema) e riepilogo dei problemi in alto
- **Stato del RAID**: Functional / Degraded, livello, dimensione, dischi
- **Per ogni NVMe**: temperatura, usura, Critical Warning, errori dati, modello, seriale, firmware
- **Grafico temperature** degli ultimi 30 giorni con soglie di attenzione
- **Pulsante "Aggiorna"** per leggere i valori del momento (versione `.hta`)
- **Avviso dati vecchi** se l'aggiornamento automatico si è fermato
- Nessuna dipendenza: PowerShell 5.1 (incluso in Windows Server), niente Python, niente server web

<p align="center">
  <img src="docs/screenshot-alert.png" alt="Dashboard - problema rilevato" width="800">
</p>

## Requisiti

| | |
|---|---|
| Sistema | Windows Server 2016 / 2019 / 2022 / 2025 (o Windows 10/11) |
| Scheda | PCIe NVMe RAID con chip **Marvell 88NR2241** |
| Tool | `mnv_cli.exe` (cartella `win\64` del pacchetto tool fornito con la scheda) |
| Permessi | Account amministratore |

> `mnv_cli.exe` **non è incluso** nel repository: è software del produttore.
> Si trova nel pacchetto `PCIe_NVMe_RAID_2241 tools` (file `win.rar` → cartella `64`).

## Installazione

1. Copia `mnv_cli.exe` in `C:\Tools\Kalea\win\64\` (percorso predefinito).
2. Scarica o clona questo repository sul server.
3. Apri **PowerShell come amministratore** nella cartella del repository e lancia:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\install.ps1
   ```

4. Devono comparire 5 righe verdi. Sul desktop trovi il collegamento **Dashboard Kalea**.
5. *(Consigliato)* Tasto destro sul collegamento → **Aggiungi alla barra delle applicazioni**:
   aprendo la dashboard da lì, nella barra compare il logo invece dell'icona generica.

### Parametri opzionali

```powershell
.\install.ps1 -InstallDir 'D:\Kalea' -CliPath 'D:\Tools\mnv_cli.exe' -Ora '08:30' -NoShare
```

| Parametro | Default | Descrizione |
|---|---|---|
| `-InstallDir` | `C:\Tools\Kalea` | Cartella di installazione |
| `-CliPath` | `<InstallDir>\win\64\mnv_cli.exe` | Percorso di `mnv_cli.exe` |
| `-Ora` | `12:00` | Ora dell'aggiornamento giornaliero |
| `-NoShare` | — | Non crea la cartella condivisa di rete |

### Cosa fa l'installazione

| Elemento | Dettaglio |
|---|---|
| `C:\Tools\Kalea\scripts\` | `collect.ps1`, `template.html`, `logo.ico`, storico e log |
| `C:\Tools\Kalea\dashboard\` | `dashboard.hta`, `dashboard.html`, `Aggiorna.bat` |
| Attività pianificata | **Kalea Dashboard**, ogni giorno all'ora scelta, account SYSTEM |
| Condivisione | `\\SERVER\KaleaDash` in sola lettura (salvo `-NoShare`) |
| Firewall | Abilita "Gestione remota attività pianificate" (per `Aggiorna.bat` da altri PC) |
| Desktop | Collegamento **Dashboard Kalea** per tutti gli utenti (avvia `mshta.exe` con il logo come icona) |

## Utilizzo

| Dove | Come | Pulsante Aggiorna |
|---|---|---|
| Sul server (anche via RDP) | Doppio clic su **Dashboard Kalea** (apre `dashboard.hta`) | Sì, nella pagina |
| Da un altro PC | Apri `\\SERVER\KaleaDash\dashboard.html` nel browser | No: doppio clic su `Aggiorna.bat` nella stessa cartella |

> **Cos'è un file `.hta`?** È una pagina web che Windows apre come un programma (`mshta.exe`)
> invece che nel browser. A differenza di una pagina normale può lanciare comandi, per questo il
> pulsante **Aggiorna** funziona. Usa il motore di Internet Explorer: la pagina è scritta per
> essere compatibile con entrambi.

## Soglie del semaforo

Modificabili in `scripts\template.html` (oggetto `S` nello script):

| Valore | Attenzione (giallo) | Problema (rosso) |
|---|---|---|
| Temperatura NVMe | ≥ 55 °C | ≥ 65 °C |
| Stato RAID | — | diverso da `Functional` |
| Critical Warning | — | diverso da `0x00` |
| Errori dati (Media and Data Integrity Errors) | — | > 0 |
| Usura (Percentage Used) | ≥ 80 % | ≥ 95 % |
| Ultimo aggiornamento | > 26 ore fa | > 50 ore fa |
| Dischi trovati | — | meno di 2 |

Dopo una modifica premi **Aggiorna** per rigenerare la pagina.

## Struttura del repository

```
kalea-raid-dashboard/
├── install.ps1          installazione
├── uninstall.ps1        disinstallazione
├── src/
│   ├── collect.ps1      legge mnv_cli e genera le pagine
│   ├── template.html    modello della dashboard
│   └── Aggiorna.bat     aggiornamento da altri PC
├── assets/              logo (svg, png, ico)
└── docs/                screenshot
```

## Come funziona

```
Attività pianificata (giornaliera) / pulsante Aggiorna
        │
        ▼
collect.ps1 ──► mnv_cli info -o vd      stato RAID
            ──► mnv_cli info -o pd      dischi fisici
            ──► mnv_cli smart -i N      SMART di ogni NVMe
        │
        ├──► history.csv               storico 30 giorni
        └──► dashboard.html / .hta     pagina con i dati incorporati
```

I dati vengono inseriti direttamente nella pagina: non serve nessun server web e la pagina
funziona anche aprendola come file.

## Risoluzione problemi

| Problema | Soluzione |
|---|---|
| Pagina rossa "mnv_cli.exe non trovato" | Controlla il percorso o reinstalla con `-CliPath` |
| "Dati vecchi" | L'attività pianificata non gira: `Get-ScheduledTask 'Kalea Dashboard'` e `scripts\collect.log` |
| Il pulsante Aggiorna dà errore | Serve un account amministratore del server |
| Icona generica nella barra delle applicazioni | Aggiungi **Dashboard Kalea** alla barra (tasto destro → Aggiungi alla barra delle applicazioni) e aprila da lì. Nella barra del titolo resta l'icona generica (limite di `mshta.exe` in modalità moderna) |
| Il file `.hta` non si apre | Defender/antivirus potrebbe bloccare `mshta.exe`: usa `dashboard.html` |
| `Aggiorna.bat` da altri PC fallisce | Account non amministratore o regola firewall disattivata |
| Pagina non raggiungibile da altri PC | Verifica condivisione `\\SERVER\KaleaDash`, firewall (condivisione file) e permessi |
| Valori vuoti dopo aggiornamento del tool | Il formato di `mnv_cli` è cambiato: confronta l'output con le chiavi in `collect.ps1` |

Log: `C:\Tools\Kalea\scripts\collect.log` (ultime 200 righe).

## Disinstallazione

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1            # rimuove tutto
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 -KeepData  # conserva lo storico
```

`mnv_cli.exe` non viene toccato.

## Note

- Progetto indipendente, **non affiliato** a KALEA-INFORMATIQUE, Marvell o HPE.
- La dashboard è in **sola lettura**: non esegue operazioni sul RAID.
- Testato con scheda KALEA-INFORMATIQUE PCIe 3.0 x8 (Marvell 88NR2241), 2× Samsung 990 PRO 1TB in RAID 1,
  su HPE ProLiant ML350 Gen11 con Windows Server 2025.

## Licenza

[MIT](LICENSE)

---

<p align="right"><sub>@otech</sub></p>