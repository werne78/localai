@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
title Lokales KI-Paket - Portable Installation & Upgrade

:: Konfigurierbare Quellen/Versionen (standardmaessig neueste Version)
set "STRATA_ZIP_URL=https://github.com/Niko1221/Strata/archive/refs/heads/main.zip"
set "OPEN_WEBUI_PKG=open-webui"

:: Basisverzeichnis des Installers (ohne abschliessenden Backslash)
set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

echo ========================================================================
echo   LOKALES KI-PAKET (Strata + Open WebUI) - INSTALLATION ^& UPGRADE
echo ========================================================================
echo.
echo   Alle Downloads, Python-Umgebungen, Modelle und Konfigurationen werden
echo   ausschliesslich im gewaehlten Zielordner abgelegt.
echo.

:: ------------------------------------------------------------------------
:: ZIELORDNER KONFIGURIEREN (Parameter oder Eingabe, Default = Installer-Ort)
:: ------------------------------------------------------------------------
set "INSTALL_DIR=%~1"
set "CLI_MODE=%~2"
if "!INSTALL_DIR!"=="" (
    echo   Standard-Zielordner: %SCRIPT_DIR%
    set /p "INSTALL_DIR=  Zielordner eingeben [Enter fuer Standard]: "
)
if "!INSTALL_DIR!"=="" set "INSTALL_DIR=%SCRIPT_DIR%"

:: Anfuehrungszeichen bereinigen, in absoluten Pfad aufloesen und Backslash entfernen
set "INSTALL_DIR=!INSTALL_DIR:"=!"
for %%I in ("!INSTALL_DIR!") do set "INSTALL_DIR=%%~fI"
if "!INSTALL_DIR:~-1!"=="\" set "INSTALL_DIR=!INSTALL_DIR:~0,-1!"

echo.
echo   [OK] Zielordner festgelegt auf: !INSTALL_DIR!
echo ========================================================================
echo.

:: ------------------------------------------------------------------------
:: VORAB-CHECK & PORTABLE VERZEICHNISSTRUKTUR ANLEGEN
:: ------------------------------------------------------------------------
mkdir "!INSTALL_DIR!\bin" 2>nul
mkdir "!INSTALL_DIR!\cache\uv-python" 2>nul
mkdir "!INSTALL_DIR!\cache\uv-cache" 2>nul
mkdir "!INSTALL_DIR!\cache\pip" 2>nul
mkdir "!INSTALL_DIR!\cache\huggingface" 2>nul
mkdir "!INSTALL_DIR!\cache\torch" 2>nul
mkdir "!INSTALL_DIR!\cache\sentence-transformers" 2>nul
mkdir "!INSTALL_DIR!\cache\tiktoken" 2>nul
mkdir "!INSTALL_DIR!\data\open-webui" 2>nul
mkdir "!INSTALL_DIR!\data\backups" 2>nul
mkdir "!INSTALL_DIR!\tmp" 2>nul

if not exist "!INSTALL_DIR!\tmp" (
    echo [FEHLER] Der Zielordner "!INSTALL_DIR!" konnte nicht erstellt werden.
    echo.
    echo [LOESUNG]
    echo   Pruefe, ob das Laufwerk existiert und du Schreibrechte in diesem Pfad hast.
    echo.
    pause
    exit /b 1
)

:: Alle Caches & Pfade strikt auf den Zielordner umlenken
set "UV_PYTHON_INSTALL_DIR=!INSTALL_DIR!\cache\uv-python"
set "UV_CACHE_DIR=!INSTALL_DIR!\cache\uv-cache"
set "UV_TOOL_DIR=!INSTALL_DIR!\cache\uv-tools"
set "PIP_CACHE_DIR=!INSTALL_DIR!\cache\pip"
set "HF_HOME=!INSTALL_DIR!\cache\huggingface"
set "HUGGINGFACE_HUB_CACHE=!INSTALL_DIR!\cache\huggingface\hub"
set "XDG_CACHE_HOME=!INSTALL_DIR!\cache"
set "TORCH_HOME=!INSTALL_DIR!\cache\torch"
set "SENTENCE_TRANSFORMERS_HOME=!INSTALL_DIR!\cache\sentence-transformers"
set "TIKTOKEN_CACHE_DIR=!INSTALL_DIR!\cache\tiktoken"
set "DATA_DIR=!INSTALL_DIR!\data\open-webui"
set "TMPDIR=!INSTALL_DIR!\tmp"
set "TEMP=!INSTALL_DIR!\tmp"
set "TMP=!INSTALL_DIR!\tmp"

:: ------------------------------------------------------------------------
:: BESTEHENDE INSTALLATION ERKENNEN & UPGRADE-MODUS WAEHLEN
:: ------------------------------------------------------------------------
set "INSTALL_MODE=FRESH"
set "HAS_STRATA_BACKUP=0"

if exist "!INSTALL_DIR!\strata\START-HERE.bat" if exist "!INSTALL_DIR!\config.env" (
    if /i "!CLI_MODE!"=="--update-strata" (
        set "INSTALL_MODE=UPGRADE_FULL"
    ) else if /i "!CLI_MODE!"=="--update-model" (
        set "INSTALL_MODE=UPGRADE_MODEL"
    ) else if /i "!CLI_MODE!"=="--update-webui" (
        set "INSTALL_MODE=UPGRADE_WEBUI"
    ) else (
        echo ========================================================================
        echo   BESTEHENDE INSTALLATION ERKANNT
        echo ========================================================================
        echo   Deine Chats ^(data\open-webui^) und persoenlichen Einstellungen
        echo   ^(config.env^) bleiben in jedem Modus vollstaendig erhalten.
        echo.
        echo   [1] Voll-Upgrade: Neuestes Strata + empfohlenes Modell + Open WebUI
        echo       ^(Sichert alten "strata"-Ordner vorab als "strata_backup"^)
        echo   [2] Nur Modell aktualisieren / wechseln ^(behaelt aktuelles Strata^)
        echo   [3] Nur Open WebUI aktualisieren ^(schnell, inkl. Datenbank-Backup^)
        echo   [4] Abbrechen
        echo.
        set "UPGRADE_CHOICE="
        set /p "UPGRADE_CHOICE=  Auswahl [1-4, Enter fuer 1]: "
        if "!UPGRADE_CHOICE!"=="" set "UPGRADE_CHOICE=1"
        if "!UPGRADE_CHOICE!"=="1" (
            set "INSTALL_MODE=UPGRADE_FULL"
        ) else if "!UPGRADE_CHOICE!"=="2" (
            set "INSTALL_MODE=UPGRADE_MODEL"
        ) else if "!UPGRADE_CHOICE!"=="3" (
            set "INSTALL_MODE=UPGRADE_WEBUI"
        ) else (
            echo.
            echo [INFO] Vorgang abgebrochen. Es wurden keine Dateien veraendert.
            echo.
            pause
            exit /b 0
        )
        echo.
    )

    :: Pruefen, ob Strata aktuell laeuft (sonst kann strata-Ordner nicht getauscht werden)
    curl -sf http://127.0.0.1:8080/health >nul 2>&1
    if not errorlevel 1 (
        echo [FEHLER] Strata laeuft aktuell noch im Hintergrund ^(Port 8080^).
        echo.
        echo [LOESUNG]
        echo   Bitte beende zuerst "start.bat" ^(Strg+C^) und das Strata-Fenster,
        echo   und starte "install.bat" danach erneut.
        echo.
        pause
        exit /b 1
    )
)

:: uv.exe kopieren oder automatisch herunterladen, falls nicht vorhanden
if exist "%SCRIPT_DIR%\bin\uv.exe" (
    if /i not "!INSTALL_DIR!"=="%SCRIPT_DIR%" (
        copy /y "%SCRIPT_DIR%\bin\uv.exe" "!INSTALL_DIR!\bin\uv.exe" >nul
    )
)

if not exist "!INSTALL_DIR!\bin\uv.exe" (
    echo [Vorbereitung] Lade portable Python-Verwaltung ^(uv.exe^) herunter...
    curl -fsSL -L https://github.com/astral-sh/uv/releases/latest/download/uv-x86_64-pc-windows-msvc.zip -o "!INSTALL_DIR!\tmp\uv.zip"
    if errorlevel 1 (
        echo.
        echo [FEHLER] Download von uv.exe fehlgeschlagen.
        echo.
        echo [LOESUNG]
        echo   1. Pruefe deine Internetverbindung ^(Firewall/VPN^).
        echo   2. Alternativ kannst du "uv.exe" manuell von GitHub laden und in
        echo      "!INSTALL_DIR!\bin\uv.exe" ablegen.
        echo.
        pause
        exit /b 1
    )
    tar -xf "!INSTALL_DIR!\tmp\uv.zip" -C "!INSTALL_DIR!\bin"
    del "!INSTALL_DIR!\tmp\uv.zip" 2>nul
    if not exist "!INSTALL_DIR!\bin\uv.exe" (
        echo [FEHLER] uv.exe konnte nicht entpackt werden.
        pause
        exit /b 1
    )
    echo   [OK] uv.exe erfolgreich bereitgestellt.
    echo.
)

:: Schnellpfad: Nur Open WebUI aktualisieren
if "!INSTALL_MODE!"=="UPGRADE_WEBUI" goto STEP_WEBUI

:: ------------------------------------------------------------------------
:: SCHRITT 1/6: NVIDIA-Treiber & GPU pruefen (bei Multi-GPU: meister VRAM)
:: ------------------------------------------------------------------------
echo [Schritt 1/6] Pruefe NVIDIA-Grafikkarte und Treiber...
echo   -^> Aktuell: Lese GPU-Modell, VRAM und Treiberversion aus.

nvidia-smi --query-gpu=name,memory.total,driver_version --format=csv,noheader,nounits > "!INSTALL_DIR!\tmp\gpu_info.txt" 2>nul
if errorlevel 1 (
    echo.
    echo [FEHLER] Es wurde kein aktiver NVIDIA-Treiber gefunden.
    echo.
    echo [LOESUNG]
    echo   1. Lade den aktuellen NVIDIA-Treiber herunter: https://www.nvidia.de/drivers
    echo   2. Installiere ihn, starte Windows neu und fuehre "install.bat" erneut aus.
    echo.
    pause
    exit /b 1
)

set "GPU_NAME="
set "VRAM_MB=0"
set "DRIVER_VER="
for /f "usebackq tokens=1,2,3 delims=," %%A in ("!INSTALL_DIR!\tmp\gpu_info.txt") do (
    set "CUR_NAME=%%A"
    set "CUR_VRAM=%%B"
    set "CUR_DRV=%%C"
    set "CUR_VRAM=!CUR_VRAM: =!"
    set "CUR_DRV=!CUR_DRV: =!"
    if !CUR_VRAM! GTR !VRAM_MB! (
        set "GPU_NAME=!CUR_NAME!"
        set "VRAM_MB=!CUR_VRAM!"
        set "DRIVER_VER=!CUR_DRV!"
    )
)
del "!INSTALL_DIR!\tmp\gpu_info.txt" 2>nul

if "!GPU_NAME!"=="" (
    echo.
    echo [FEHLER] GPU-Daten konnten nicht ausgelesen werden.
    echo.
    echo [LOESUNG]
    echo   Pruefe in einer Eingabeaufforderung die Ausgabe von "nvidia-smi".
    echo.
    pause
    exit /b 1
)

echo   [OK] Erkannt: !GPU_NAME! (!VRAM_MB! MB VRAM, Treiber !DRIVER_VER!)
echo   -^> Als Naechstes: Arbeitsspeicher (RAM) auslesen und passendes Modell waehlen.
echo.

:: ------------------------------------------------------------------------
:: SCHRITT 2/6: System-RAM ermitteln & passendes Modell waehlen
:: ------------------------------------------------------------------------
echo [Schritt 2/6] Ermittle System-RAM und waehle das optimale KI-Modell...
echo   -^> Aktuell: Lese verfuegbaren Arbeitsspeicher ueber Windows aus.

set "RAM_GB="
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "[math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)"`) do (
    set "RAM_GB=%%A"
)

if "!RAM_GB!"=="" (
    echo.
    echo [FEHLER] Der Arbeitsspeicher konnte nicht ermittelt werden.
    echo.
    echo [LOESUNG]
    echo   Starte "install.bat" per Rechtsklick als Administrator oder pruefe,
    echo   ob PowerShell auf diesem System blockiert ist.
    echo.
    pause
    exit /b 1
)

echo   [OK] Erkannter Arbeitsspeicher: !RAM_GB! GB RAM

if !VRAM_MB! LSS 5500 (
    echo.
    echo [FEHLER] Zu wenig Grafikspeicher erkannt ^(!VRAM_MB! MB VRAM^).
    echo.
    echo [LOESUNG]
    echo   Dieses Paket benoetigt eine NVIDIA-Grafikkarte mit mindestens 6 GB VRAM.
    echo.
    pause
    exit /b 1
)

if !RAM_GB! GEQ 56 (
    if !VRAM_MB! GEQ 30000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Ultra"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=65"
        set "MODEL_DESC=Qwen4-35B-A3B - Ultra - hoechste Qualitaet, 128K Kontext, Vision"
    ) else if !VRAM_MB! GEQ 22000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Balanced"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=60"
        set "MODEL_DESC=Qwen4-35B-A3B - Balanced - 24 GB VRAM, 128K Kontext, Vision"
    ) else if !VRAM_MB! GEQ 15000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Balanced"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=60"
        set "MODEL_DESC=Qwen4-35B-A3B - Balanced - Hybrid 16 GB VRAM + 64 GB RAM, 128K Kontext, Vision"
    ) else (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Compact"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=40"
        set "MODEL_DESC=Qwen4-35B-A3B - Compact - schnell, 128K Kontext, Vision"
    )
) else if !RAM_GB! GEQ 28 (
    if !VRAM_MB! GEQ 30000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Ultra"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=55"
        set "MODEL_DESC=Qwen4-35B-A3B - Ultra - 32 GB+ VRAM, 128K Kontext, Vision"
    ) else if !VRAM_MB! GEQ 22000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Balanced"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=50"
        set "MODEL_DESC=Qwen4-35B-A3B - Balanced - 24 GB VRAM, 128K Kontext, Vision"
    ) else if !VRAM_MB! GEQ 15000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Compact"
        set "STRATA_CONTEXT=131072"
        set "MIN_GB=40"
        set "MODEL_DESC=Qwen4-35B-A3B - Compact - 16 GB VRAM, 128K Kontext, Vision"
    ) else if !VRAM_MB! GEQ 11000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Compact"
        set "STRATA_CONTEXT=65536"
        set "MIN_GB=40"
        set "MODEL_DESC=Qwen4-35B-A3B - Compact - 12 GB VRAM, 64K Kontext, Vision"
    ) else (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Compact"
        set "STRATA_CONTEXT=32768"
        set "MIN_GB=40"
        set "MODEL_DESC=Qwen4-35B-A3B - Compact - 6-10 GB VRAM Hybrid, 32K Kontext, Vision"
    )
) else if !RAM_GB! GEQ 14 (
    if !VRAM_MB! GEQ 15000 (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Compact"
        set "STRATA_CONTEXT=65536"
        set "MIN_GB=40"
        set "MODEL_DESC=Qwen4-35B-A3B - Compact - 16 GB+ VRAM / 16 GB RAM, 64K Kontext, Vision"
    ) else (
        set "STRATA_FAMILY=qwen4-35b-a3b"
        set "STRATA_MODEL=Compact"
        set "STRATA_CONTEXT=32768"
        set "MIN_GB=40"
        set "MODEL_DESC=Qwen4-35B-A3B - Compact - 6-12 GB VRAM / 16 GB RAM Elastic, 32K Kontext, Vision"
    )
) else (
    echo.
    echo [FEHLER] Zu wenig Arbeitsspeicher erkannt ^(!RAM_GB! GB RAM^).
    echo.
    echo [LOESUNG]
    echo   Dieses Paket benoetigt mindestens 16 GB System-RAM.
    echo.
    pause
    exit /b 1
)

echo   [OK] Ausgewaehltes Modell: !MODEL_DESC!
echo   -^> Als Naechstes: Pruefung des freien Speicherplatzes auf dem Ziellaufwerk.
echo.

:: ------------------------------------------------------------------------
:: SCHRITT 3/6: Freien Speicherplatz auf dem ZIEL-Laufwerk pruefen
:: ------------------------------------------------------------------------
set "DRIVE_LETTER=!INSTALL_DIR:~0,1!"
set "DRIVE_COLON=!INSTALL_DIR:~1,1!"
echo [Schritt 3/6] Pruefe freien Speicherplatz auf Laufwerk !DRIVE_LETTER!: (mind. !MIN_GB! GB)...
echo   -^> Aktuell: Ermittle verfuegbaren Speicher fuer Zielordner "!INSTALL_DIR!".

set "FREE_GB="
if "!DRIVE_COLON!"==":" (
    for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "try { [math]::Floor((Get-PSDrive -Name '!DRIVE_LETTER!' -ErrorAction Stop).Free / 1GB) } catch {}"`) do (
        set "FREE_GB=%%A"
    )
)

if "!FREE_GB!"=="" (
    echo   [WARNUNG] Freier Speicherplatz konnte nicht ermittelt werden - fahre trotzdem fort.
) else if !FREE_GB! LSS !MIN_GB! (
    if exist "!INSTALL_DIR!\strata\START-HERE.bat" (
        echo   [WARNUNG] Nur !FREE_GB! GB frei ^(empfohlen: !MIN_GB! GB^).
        echo             Da Strata im Zielordner bereits vorhanden ist, wird fortgefahren.
    ) else (
        echo.
        echo [FEHLER] Nicht genug freier Speicherplatz auf Laufwerk !DRIVE_LETTER!:.
        echo          Frei: !FREE_GB! GB  ^|  Benoetigt: !MIN_GB! GB
        echo.
        echo [LOESUNG]
        echo   1. Schaffe mindestens !MIN_GB! GB Platz auf Laufwerk !DRIVE_LETTER!: frei
        echo      ODER starte "install.bat" erneut und waehle einen Zielordner auf
        echo      einem groesseren Laufwerk.
        echo.
        pause
        exit /b 1
    )
) else (
    echo   [OK] !FREE_GB! GB frei auf Laufwerk !DRIVE_LETTER!:.
)
echo   -^> Als Naechstes: Pruefung der Windows Visual C++ Laufzeitbibliothek.
echo.

:: ------------------------------------------------------------------------
:: SCHRITT 4/6: Visual C++ Redistributable (x64) pruefen (winget + curl-Fallback)
:: ------------------------------------------------------------------------
echo [Schritt 4/6] Pruefe Microsoft Visual C++ Redistributable (x64)...
echo   -^> Aktuell: Pruefe Windows-Registry auf installierte C++-Runtime.

reg query "HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64" /v Installed 2>nul | find "0x1" >nul
if errorlevel 1 (
    echo   [INFO] Visual C++ Redistributable fehlt. Starte automatische Installation...
    echo          ^(Bitte bestaetige die Windows-Sicherheitsabfrage, falls sie erscheint.^)
    set "VCREDIST_OK=0"
    where winget >nul 2>&1
    if not errorlevel 1 (
        winget install -e --id Microsoft.VCRedist.2015+.x64 --accept-source-agreements --accept-package-agreements
        if not errorlevel 1 set "VCREDIST_OK=1"
    )
    if "!VCREDIST_OK!"=="0" (
        echo   [INFO] Lade Visual C++ Redistributable direkt von Microsoft herunter...
        curl -fsSL -L https://aka.ms/vs/17/release/vc_redist.x64.exe -o "!INSTALL_DIR!\tmp\vc_redist.x64.exe"
        if not errorlevel 1 (
            "!INSTALL_DIR!\tmp\vc_redist.x64.exe" /install /passive /norestart
            if not errorlevel 1 set "VCREDIST_OK=1"
            if errorlevel 3010 if not errorlevel 3011 set "VCREDIST_OK=1"
            del "!INSTALL_DIR!\tmp\vc_redist.x64.exe" 2>nul
        )
    )
    if "!VCREDIST_OK!"=="0" (
        echo.
        echo [FEHLER] Automatische Installation von Visual C++ Redistributable fehlgeschlagen.
        echo.
        echo [LOESUNG]
        echo   1. Manuell herunterladen: https://aka.ms/vs/17/release/vc_redist.x64.exe
        echo   2. Installieren und danach "install.bat" erneut starten.
        echo.
        pause
        exit /b 1
    )
    echo   [OK] Visual C++ Redistributable wurde erfolgreich installiert.
) else (
    echo   [OK] Visual C++ Redistributable ist bereits vorhanden.
)
echo   -^> Als Naechstes: Einrichten von Strata und dem KI-Modell (!STRATA_MODEL!).
echo.

:: ------------------------------------------------------------------------
:: SCHRITT 5/6: Strata & KI-Modell in den Zielordner laden / aktualisieren
:: ------------------------------------------------------------------------
echo [Schritt 5/6] Richte Strata-Engine und KI-Modell im Zielordner ein...
echo   -^> Hinweis: Der Modell-Download kann je nach Internetleitung 15-60 Min. dauern.
echo      Bitte dieses Fenster nicht schliessen!

:: Bei Voll-Upgrade: bisherigen strata-Ordner sicher nach strata_backup verschieben
if "!INSTALL_MODE!"=="UPGRADE_FULL" if exist "!INSTALL_DIR!\strata" (
    echo   -^> Aktuell: Sichere bestehenden "strata"-Ordner nach "strata_backup"...
    if exist "!INSTALL_DIR!\strata_backup" rd /s /q "!INSTALL_DIR!\strata_backup" 2>nul
    ren "!INSTALL_DIR!\strata" strata_backup
    if errorlevel 1 (
        echo.
        echo [FEHLER] Der bestehende Ordner "strata" konnte nicht gesichert werden.
        echo.
        echo [LOESUNG]
        echo   Schliesse alle Programme/Fenster, die auf "!INSTALL_DIR!\strata" zugreifen,
        echo   und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )
    set "HAS_STRATA_BACKUP=1"
    echo   [OK] Alter "strata"-Ordner gesichert unter: !INSTALL_DIR!\strata_backup
)

if not exist "!INSTALL_DIR!\strata\START-HERE.bat" (
    echo   -^> Aktuell: Lade Strata-Quellpaket in "!INSTALL_DIR!\tmp\strata.zip"...
    curl -fsSL -L "!STRATA_ZIP_URL!" -o "!INSTALL_DIR!\tmp\strata.zip"
    if errorlevel 1 (
        echo.
        echo [FEHLER] Download von Strata fehlgeschlagen.
        echo.
        echo [LOESUNG]
        echo   Pruefe deine Internetverbindung ^(Firewall/VPN^) und starte "install.bat" erneut.
        if "!HAS_STRATA_BACKUP!"=="1" (
            echo   Deine vorherige Version liegt weiterhin sicher in "strata_backup".
        )
        echo.
        pause
        exit /b 1
    )
    if exist "!INSTALL_DIR!\Strata-main" rd /s /q "!INSTALL_DIR!\Strata-main" 2>nul
    if exist "!INSTALL_DIR!\strata" rd /s /q "!INSTALL_DIR!\strata" 2>nul
    echo   -^> Aktuell: Entpacke Strata in "!INSTALL_DIR!\strata"...
    tar -xf "!INSTALL_DIR!\tmp\strata.zip" -C "!INSTALL_DIR!"
    if errorlevel 1 (
        echo.
        echo [FEHLER] Entpacken von "strata.zip" fehlgeschlagen.
        echo.
        echo [LOESUNG]
        echo   Loesche "!INSTALL_DIR!\tmp\strata.zip" und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )
    ren "!INSTALL_DIR!\Strata-main" strata
    if errorlevel 1 (
        echo.
        echo [FEHLER] Ordner "Strata-main" konnte nicht in "strata" umbenannt werden.
        echo.
        echo [LOESUNG]
        echo   Pruefe, ob Dateien im Ordner "!INSTALL_DIR!\strata" geoeffnet sind,
        echo   und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )
    del "!INSTALL_DIR!\tmp\strata.zip" 2>nul
    if not exist "!INSTALL_DIR!\strata\START-HERE.bat" (
        echo.
        echo [FEHLER] "START-HERE.bat" wurde nach dem Entpacken nicht gefunden.
        echo.
        echo [LOESUNG]
        echo   Pruefe die Ordnerstruktur unter "!INSTALL_DIR!\strata" und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )
) else (
    echo   [INFO] Strata ist im Zielordner bereits vorhanden - ueberspringe Download.
)

echo   -^> Aktuell: Installiere Strata-Umgebung und lade Modell (!STRATA_MODEL!)...
pushd "!INSTALL_DIR!\strata"
call START-HERE.bat --setup --family !STRATA_FAMILY! --model !STRATA_MODEL! --context !STRATA_CONTEXT! --yes --no-start
if errorlevel 1 (
    popd
    echo.
    echo [FEHLER] Das Strata-Setup oder der Modell-Download wurde abgebrochen.
    echo.
    echo [LOESUNG]
    echo   Pruefe Internetverbindung und Speicherplatz und starte "install.bat" erneut.
    echo   Bereits geladene Dateien im Zielordner werden dabei weiterverwendet.
    if "!HAS_STRATA_BACKUP!"=="1" (
        echo   Hinweis: Deine vorherige Strata-Installation liegt weiterhin in "strata_backup".
    )
    echo.
    pause
    exit /b 1
)
popd

echo   [OK] Strata und das Modell !STRATA_MODEL! sind fertig eingerichtet.
echo.

:: Bei Nur-Modell-Upgrade: config.env gezielt aktualisieren und Open WebUI ueberspringen
if "!INSTALL_MODE!"=="UPGRADE_MODEL" goto STEP_CONFIG

:: ------------------------------------------------------------------------
:: SCHRITT 6/6: Open WebUI (isoliert & verschiebbar mit Python 3.12) & Backup
:: ------------------------------------------------------------------------
:STEP_WEBUI
echo [Schritt 6/6] Richte Open WebUI (Chat-Oberflaeche) im Zielordner ein...

:: Bestehende Chat-Datenbank vor Open-WebUI-Upgrade automatisch sichern
if exist "!INSTALL_DIR!\data\open-webui\webui.db" (
    mkdir "!INSTALL_DIR!\data\backups" 2>nul
    for /f "usebackq delims=" %%T in (`powershell -NoProfile -Command "Get-Date -Format 'yyyyMMdd-HHmmss'"`) do set "BACKUP_TS=%%T"
    copy /y "!INSTALL_DIR!\data\open-webui\webui.db" "!INSTALL_DIR!\data\backups\webui-!BACKUP_TS!.db" >nul
    echo   [OK] Chat-Datenbank vor Upgrade gesichert: data\backups\webui-!BACKUP_TS!.db
)

if not exist "!INSTALL_DIR!\open-webui-venv\Scripts\python.exe" (
    echo   -^> Aktuell: Lade Python 3.12 in "!INSTALL_DIR!\cache\uv-python" und erstelle venv...
    "!INSTALL_DIR!\bin\uv.exe" venv "!INSTALL_DIR!\open-webui-venv" --python 3.12 --relocatable
    if errorlevel 1 (
        echo.
        echo [FEHLER] Python-3.12-Umgebung fuer Open WebUI konnte nicht erstellt werden.
        echo.
        echo [LOESUNG]
        echo   Pruefe Internetverbindung und ob ein Antivirenprogramm "uv.exe" blockiert.
        echo.
        pause
        exit /b 1
    )
)

echo   -^> Aktuell: Installiere / aktualisiere Open WebUI Pakete (dauert ca. 1-5 Minuten)...
"!INSTALL_DIR!\bin\uv.exe" pip install --upgrade --python "!INSTALL_DIR!\open-webui-venv\Scripts\python.exe" "!OPEN_WEBUI_PKG!"
if errorlevel 1 (
    echo.
    echo [FEHLER] Installation von Open WebUI fehlgeschlagen.
    echo.
    echo [LOESUNG]
    echo   Pruefe deine Internetverbindung, loesche bei Bedarf "!INSTALL_DIR!\open-webui-venv"
    echo   und starte "install.bat" erneut.
    echo.
    pause
    exit /b 1
)

:: ------------------------------------------------------------------------
:: CONFIG.ENV SCHREIBEN ODER GEZIELT AKTUALISIEREN (STRATA_* KEYS)
:: ------------------------------------------------------------------------
:STEP_CONFIG
if exist "!INSTALL_DIR!\config.env" (
    if not "!INSTALL_MODE!"=="UPGRADE_WEBUI" (
        echo   -^> Aktuell: Aktualisiere Modell-Eintraege in config.env ^(persoenliche Settings bleiben erhalten^)...
        powershell -NoProfile -Command "$p = [System.IO.Path]::Combine($env:INSTALL_DIR, 'config.env'); $lines = [System.IO.File]::ReadAllLines($p); $updates = @{ 'STRATA_FAMILY' = $env:STRATA_FAMILY; 'STRATA_MODEL' = $env:STRATA_MODEL; 'STRATA_CONTEXT' = $env:STRATA_CONTEXT }; $seen = @{}; $out = @(); foreach ($l in $lines) { $matched = $false; foreach ($k in $updates.Keys) { if ($l -match ('^' + $k + '=')) { $seen[$k] = $true; $matched = $true; $out += ($k + '=' + $updates[$k]); break } }; if (-not $matched) { $out += $l } }; foreach ($k in $updates.Keys) { if (-not $seen.ContainsKey($k)) { $out += ($k + '=' + $updates[$k]) } }; $utf8NoBom = New-Object System.Text.UTF8Encoding($false); [System.IO.File]::WriteAllLines($p, $out, $utf8NoBom)"
        echo   [OK] config.env aktualisiert ^(WEBUI_AUTH, PORT, API-Keys unveraendert^).
    ) else (
        echo   [OK] Bestehende config.env bleibt unveraendert.
    )
) else (
    echo   -^> Aktuell: Schreibe portable Konfigurationsdatei ^(!INSTALL_DIR!\config.env^)...
    (
        echo # Lokales KI-Paket - Zentrale Konfiguration
        echo # Hinweis: Daten-, Cache- und Temp-Pfade werden beim Start automatisch relativ zum Ordner gesetzt.
        echo STRATA_FAMILY=!STRATA_FAMILY!
        echo STRATA_MODEL=!STRATA_MODEL!
        echo STRATA_CONTEXT=!STRATA_CONTEXT!
        echo STRATA_PORT=8080
        echo STRATA_API_KEY=sk-strata-lokal-geheim
        echo OPENAI_API_BASE_URL=http://127.0.0.1:8080/v1
        echo OPENAI_API_KEY=sk-strata-lokal-geheim
        echo ENABLE_OLLAMA_API=False
        echo WEBUI_AUTH=False
        echo PORT=3000
        echo HOST=0.0.0.0
    ) > "!INSTALL_DIR!\config.env"
)

:: Falls start.bat / launcher.bat / launcher\ / README.md im Installer-Ordner liegen, in Zielordner kopieren
if /i not "!INSTALL_DIR!"=="%SCRIPT_DIR%" (
    if exist "%SCRIPT_DIR%\start.bat" (
        copy /y "%SCRIPT_DIR%\start.bat" "!INSTALL_DIR!\start.bat" >nul
    )
    if exist "%SCRIPT_DIR%\launcher.bat" (
        copy /y "%SCRIPT_DIR%\launcher.bat" "!INSTALL_DIR!\launcher.bat" >nul
    )
    if exist "%SCRIPT_DIR%\apps.example.json" (
        copy /y "%SCRIPT_DIR%\apps.example.json" "!INSTALL_DIR!\apps.example.json" >nul
    )
    if exist "%SCRIPT_DIR%\launcher" (
        xcopy /e /i /y "%SCRIPT_DIR%\launcher" "!INSTALL_DIR!\launcher" >nul
    )
    if exist "%SCRIPT_DIR%\README.md" (
        copy /y "%SCRIPT_DIR%\README.md" "!INSTALL_DIR!\README.md" >nul
    )
)

echo   [OK] Vorgang abgeschlossen.
echo.

:: ------------------------------------------------------------------------
:: ABSCHLUSS & ZUSAMMENFASSUNG
:: ------------------------------------------------------------------------
echo ========================================================================
if "!INSTALL_MODE!"=="FRESH" (
    echo   INSTALLATION ERFOLGREICH ABGESCHLOSSEN!
) else (
    echo   UPGRADE ERFOLGREICH ABGESCHLOSSEN!
)
echo ========================================================================
echo.
echo   Zusammenfassung deines portablen Setups:
echo   - Zielordner:      !INSTALL_DIR!
if not "!INSTALL_MODE!"=="UPGRADE_WEBUI" (
    echo   - Grafikkarte:     !GPU_NAME! ^(!VRAM_MB! MB VRAM^)
    echo   - Arbeitsspeicher: !RAM_GB! GB RAM
    echo   - KI-Modell:       !MODEL_DESC!
)
echo   - Backend:         Strata (nur lokal: 127.0.0.1:8080, ohne Browser)
echo   - Oberflaeche:     Open WebUI (Port 3000, lokal & im Heimnetz, ohne Login)
if "!HAS_STRATA_BACKUP!"=="1" (
    echo.
    echo   HINWEIS ZU SPEICHERPLATZ:
    echo   Dein vorheriger Strata-Ordner wurde als "strata_backup" gesichert.
    echo   Sobald "start.bat" erfolgreich laeuft, kannst du "strata_backup"
    echo   ^(und alte Modelle in cache\huggingface\hub^) zum Freigeben von Platz loeschen.
)
echo.
echo ------------------------------------------------------------------------
echo   SO STARTEST DU JETZT ALLES ZUSAMMEN:
echo ------------------------------------------------------------------------
echo   1. Oeffne den Zielordner:
echo         !INSTALL_DIR!
echo   2. Mache einen Doppelklick auf "start.bat".
echo   3. Warte 1-3 Minuten, bis das KI-Modell in den Speicher geladen ist
echo      (das schwarze Fenster bitte offen lassen).
echo   4. Der Browser oeffnet sich automatisch mit Open WebUI unter:
echo         http://localhost:3000
echo      (Kein Login noetig - du landest direkt im Chat.)
echo   5. Nutzung von Tablet/Laptop im selben WLAN/LAN:
echo      - Beim ersten Start das Windows-Firewall-Popup fuer "Private
echo        Netzwerke" mit "Zugriff zulassen" bestaetigen.
echo      - Die genaue Netzwerk-URL (z. B. http://192.168.x.x:3000) zeigt
echo        dir "start.bat" direkt im Fenster an. Details siehe README.md.
echo ========================================================================
echo.
pause
exit /b 0
