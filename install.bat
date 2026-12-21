@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
title Lokales KI-Paket (llama.cpp + Open WebUI) - Installation ^& Upgrade

:: Konfigurierbare Quellen/Versionen
set "LLAMA_FALLBACK_TAG=b13053"
set "OPEN_WEBUI_PKG=open-webui"

:: Basisverzeichnis des Installers (ohne abschliessenden Backslash)
set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

echo ========================================================================
echo   LOKALES KI-PAKET (llama.cpp + Open WebUI) - INSTALLATION ^& UPGRADE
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
set "CLI_MODEL=%~3"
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
mkdir "!INSTALL_DIR!\llama-cpp" 2>nul
mkdir "!INSTALL_DIR!\cache\llama-cpp" 2>nul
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
set "LLAMA_CACHE=!INSTALL_DIR!\cache\llama-cpp"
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
set "HAS_LLAMA_BACKUP=0"

if exist "!INSTALL_DIR!\llama-cpp\llama-server.exe" if exist "!INSTALL_DIR!\config.env" (
    if /i "!CLI_MODE!"=="--update-llama" (
        set "INSTALL_MODE=UPGRADE_FULL"
    ) else if /i "!CLI_MODE!"=="--update-model" (
        set "INSTALL_MODE=UPGRADE_MODEL"
    ) else if /i "!CLI_MODE!"=="--update-webui" (
        set "INSTALL_MODE=UPGRADE_WEBUI"
    ) else (
        echo ========================================================================
        echo   BESTEHENDE INSTALLATION ERKANNT
        echo ========================================================================
        echo   Deine Chats ^(data\open-webui^), Modelle ^(cache\llama-cpp^) und
        echo   persoenlichen Einstellungen ^(config.env^) bleiben erhalten.
        echo.
        echo   [1] Voll-Upgrade: Neuestes llama.cpp + Modellwahl + Open WebUI
        echo       ^(Sichert alten "llama-cpp"-Ordner vorab als "llama-cpp_backup"^)
        echo   [2] Nur Modell wechseln / herunterladen ^(behaelt aktuelles llama.cpp^)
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

    :: Pruefen, ob llama-server aktuell laeuft
    curl -sf http://127.0.0.1:8080/health >nul 2>&1
    if not errorlevel 1 (
        echo [FEHLER] llama.cpp Server laeuft aktuell noch im Hintergrund ^(Port 8080^).
        echo.
        echo [LOESUNG]
        echo   Bitte beende zuerst "start.bat" oder das Control Center ^(Stop All^),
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
echo   -^> Als Naechstes: Arbeitsspeicher (RAM) auslesen und KI-Modell waehlen.
echo.

:: ------------------------------------------------------------------------
:: SCHRITT 2/6: System-RAM ermitteln & KI-Modell waehlen (inkl. Gemma 4 12B)
:: ------------------------------------------------------------------------
echo [Schritt 2/6] Ermittle System-RAM und waehle das KI-Modell...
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

if !RAM_GB! LSS 14 (
    echo.
    echo [FEHLER] Zu wenig Arbeitsspeicher erkannt ^(!RAM_GB! GB RAM^).
    echo.
    echo [LOESUNG]
    echo   Dieses Paket benoetigt mindestens 16 GB System-RAM.
    echo.
    pause
    exit /b 1
)

:: Hardware-basierte Standard-Empfehlung bestimmen
set "REC_CHOICE=1"
if !RAM_GB! GEQ 28 (
    if !VRAM_MB! GEQ 22000 (
        set "REC_CHOICE=3"
    ) else if !VRAM_MB! GEQ 15000 (
        set "REC_CHOICE=2"
    ) else (
        set "REC_CHOICE=1"
    )
) else (
    set "REC_CHOICE=1"
)

echo.
echo   Verfuegbare KI-Modelle ^(alle inkl. Vision / Bilderkennung via llama.cpp^):
echo   ------------------------------------------------------------------------
echo   [1] Gemma 4 12B ^(UD-Q4_K_XL^)      - ca. 9 GB, sehr schnell, ideal fuer 8-12 GB VRAM
echo   [2] Gemma 4 12B ^(Q8_0^)            - ca. 14 GB, hoechste 12B-Qualitaet, ideal ab 16 GB VRAM
echo   [3] Qwen4-35B-A3B MoE ^(UD-Q4_K_XL^) - ca. 36 GB, starkes 35B MoE, ideal ab 24 GB VRAM / 32+ GB RAM
echo   [4] Qwen4-35B-A3B MoE ^(UD-IQ3_XXS^) - ca. 26 GB, kompaktes 35B MoE, ab 12 GB VRAM / 32 GB RAM
echo   ------------------------------------------------------------------------
echo   Empfehlung fuer deine Hardware ^(!RAM_GB! GB RAM, !VRAM_MB! MB VRAM^): [!REC_CHOICE!]
echo.

set "MODEL_CHOICE=!CLI_MODEL!"
if "!MODEL_CHOICE!"=="" (
    set /p "MODEL_CHOICE=  Modell waehlen [1-4, Enter fuer Empfehlung !REC_CHOICE!]: "
)
if "!MODEL_CHOICE!"=="" set "MODEL_CHOICE=!REC_CHOICE!"

set "LLAMA_GPU_LAYERS=99"
if "!MODEL_CHOICE!"=="1" (
    set "LLAMA_MODEL_NAME=Gemma 4 12B (UD-Q4_K_XL)"
    set "LLAMA_HF_REPO=unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL"
    set "MIN_GB=16"
    if !VRAM_MB! GEQ 15000 (
        set "LLAMA_CTX=65536"
    ) else if !VRAM_MB! GEQ 11000 (
        set "LLAMA_CTX=32768"
    ) else (
        set "LLAMA_CTX=16384"
    )
) else if "!MODEL_CHOICE!"=="2" (
    set "LLAMA_MODEL_NAME=Gemma 4 12B (Q8_0)"
    set "LLAMA_HF_REPO=unsloth/gemma-4-12b-it-GGUF:Q8_0"
    set "MIN_GB=22"
    if !VRAM_MB! GEQ 22000 (
        set "LLAMA_CTX=65536"
    ) else (
        set "LLAMA_CTX=32768"
    )
) else if "!MODEL_CHOICE!"=="3" (
    set "LLAMA_MODEL_NAME=Qwen4-35B-A3B (UD-Q4_K_XL)"
    set "LLAMA_HF_REPO=unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL"
    set "MIN_GB=45"
    if !VRAM_MB! GEQ 22000 (
        set "LLAMA_CTX=131072"
    ) else (
        set "LLAMA_CTX=65536"
    )
) else if "!MODEL_CHOICE!"=="4" (
    set "LLAMA_MODEL_NAME=Qwen4-35B-A3B (UD-IQ3_XXS)"
    set "LLAMA_HF_REPO=unsloth/Qwen4-35B-A3B-GGUF:UD-IQ3_XXS"
    set "MIN_GB=35"
    if !VRAM_MB! GEQ 15000 (
        set "LLAMA_CTX=65536"
    ) else (
        set "LLAMA_CTX=32768"
    )
) else (
    echo   [INFO] Ungueltige Eingabe - verwende Empfehlung [1] Gemma 4 12B ^(UD-Q4_K_XL^).
    set "LLAMA_MODEL_NAME=Gemma 4 12B (UD-Q4_K_XL)"
    set "LLAMA_HF_REPO=unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL"
    set "LLAMA_CTX=32768"
    set "MIN_GB=16"
)

echo   [OK] Ausgewaehltes Modell: !LLAMA_MODEL_NAME! (!LLAMA_HF_REPO!, Kontext !LLAMA_CTX!)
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
    if exist "!INSTALL_DIR!\llama-cpp\llama-server.exe" (
        echo   [WARNUNG] Nur !FREE_GB! GB frei ^(empfohlen: !MIN_GB! GB^).
        echo             Da llama.cpp im Zielordner bereits vorhanden ist, wird fortgefahren.
    ) else (
        echo.
        echo [FEHLER] Nicht genug freier Speicherplatz auf Laufwerk !DRIVE_LETTER!:.
        echo          Frei: !FREE_GB! GB  ^|  Benoetigt: !MIN_GB! GB
        echo.
        echo [LOESUNG]
        echo   1. Schaffe mindestens !MIN_GB! GB Platz auf Laufwerk !DRIVE_LETTER!: frei
        echo      ODER starte "install.bat" erneut und waehle ein kleineres Modell / anderes Laufwerk.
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
echo   -^> Als Naechstes: Herunterladen von llama.cpp (CUDA 12.4) und dem KI-Modell.
echo.

:: ------------------------------------------------------------------------
:: SCHRITT 5/6: llama.cpp (Windows x64 CUDA 12.4) & KI-Modell herunterladen
:: ------------------------------------------------------------------------
echo [Schritt 5/6] Richte llama.cpp Engine und KI-Modell im Zielordner ein...
echo   -^> Hinweis: Der Modell-Download kann je nach Internetleitung 5-45 Min. dauern.
echo      Bitte dieses Fenster nicht schliessen!

:: Bei Voll-Upgrade: bisherigen llama-cpp-Ordner sicher nach llama-cpp_backup verschieben
if "!INSTALL_MODE!"=="UPGRADE_FULL" if exist "!INSTALL_DIR!\llama-cpp" (
    echo   -^> Aktuell: Sichere bestehenden "llama-cpp"-Ordner nach "llama-cpp_backup"...
    if exist "!INSTALL_DIR!\llama-cpp_backup" rd /s /q "!INSTALL_DIR!\llama-cpp_backup" 2>nul
    ren "!INSTALL_DIR!\llama-cpp" llama-cpp_backup
    if errorlevel 1 (
        echo.
        echo [FEHLER] Der bestehende Ordner "llama-cpp" konnte nicht gesichert werden.
        echo.
        echo [LOESUNG]
        echo   Schliesse alle Programme, die auf "!INSTALL_DIR!\llama-cpp" zugreifen,
        echo   und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )
    mkdir "!INSTALL_DIR!\llama-cpp" 2>nul
    set "HAS_LLAMA_BACKUP=1"
    echo   [OK] Alter "llama-cpp"-Ordner gesichert unter: !INSTALL_DIR!\llama-cpp_backup
)

if not exist "!INSTALL_DIR!\llama-cpp\llama-server.exe" (
    echo   -^> Aktuell: Ermittle neuestes llama.cpp Release fuer Windows CUDA 12.4...
    set "LLAMA_TAG="
    for /f "usebackq delims=" %%T in (`powershell -NoProfile -Command "try { $rels = Invoke-RestMethod -Uri 'https://api.github.com/repos/ggml-org/llama.cpp/releases?per_page=10' -Headers @{'User-Agent'='localai-installer'} -TimeoutSec 15; $hit = $rels | Where-Object { $_.tag_name -match '^b\d+$' } | Select-Object -First 1; if ($hit) { $hit.tag_name } } catch {}"`) do (
        set "LLAMA_TAG=%%T"
    )
    if "!LLAMA_TAG!"=="" set "LLAMA_TAG=!LLAMA_FALLBACK_TAG!"
    echo   [OK] Verwende llama.cpp Release: !LLAMA_TAG!

    set "LLAMA_BIN_URL=https://github.com/ggml-org/llama.cpp/releases/download/!LLAMA_TAG!/llama-!LLAMA_TAG!-bin-win-cuda-12.4-x64.zip"
    set "CUDART_URL=https://github.com/ggml-org/llama.cpp/releases/download/!LLAMA_TAG!/cudart-llama-bin-win-cuda-12.4-x64.zip"

    echo   -^> Aktuell: Lade llama.cpp Binaries ^(!LLAMA_TAG!^)...
    curl -fsSL -L "!LLAMA_BIN_URL!" -o "!INSTALL_DIR!\tmp\llama-bin.zip"
    if errorlevel 1 (
        echo.
        echo [FEHLER] Download von llama.cpp fehlgeschlagen ^(!LLAMA_BIN_URL!^).
        echo.
        echo [LOESUNG]
        echo   Pruefe deine Internetverbindung ^(Firewall/VPN^) und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )

    echo   -^> Aktuell: Lade CUDA 12.4 Runtime DLLs...
    curl -fsSL -L "!CUDART_URL!" -o "!INSTALL_DIR!\tmp\cudart.zip"
    if errorlevel 1 (
        echo.
        echo [FEHLER] Download der CUDA 12.4 DLLs fehlgeschlagen.
        echo.
        echo [LOESUNG]
        echo   Pruefe deine Internetverbindung ^(Firewall/VPN^) und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )

    echo   -^> Aktuell: Entpacke llama.cpp und CUDA DLLs nach "!INSTALL_DIR!\llama-cpp"...
    tar -xf "!INSTALL_DIR!\tmp\llama-bin.zip" -C "!INSTALL_DIR!\llama-cpp"
    tar -xf "!INSTALL_DIR!\tmp\cudart.zip" -C "!INSTALL_DIR!\llama-cpp"
    del "!INSTALL_DIR!\tmp\llama-bin.zip" 2>nul
    del "!INSTALL_DIR!\tmp\cudart.zip" 2>nul

    if not exist "!INSTALL_DIR!\llama-cpp\llama-server.exe" (
        echo.
        echo [FEHLER] "llama-server.exe" wurde nach dem Entpacken nicht gefunden.
        echo.
        echo [LOESUNG]
        echo   Pruefe den Inhalt von "!INSTALL_DIR!\llama-cpp" und starte "install.bat" erneut.
        echo.
        pause
        exit /b 1
    )
    echo   [OK] llama.cpp !LLAMA_TAG! ^(CUDA 12.4^) erfolgreich eingerichtet.
) else (
    echo   [INFO] llama.cpp ist im Zielordner bereits vorhanden - ueberspringe Download.
)

:: Modell + Vision-Projektor (mmproj) direkt ueber llama-server in LLAMA_CACHE vorab laden & pruefen
echo   -^> Aktuell: Lade Modell !LLAMA_MODEL_NAME! + Vision ^(mmproj^) in cache\llama-cpp...
echo      ^(Einmaliger Download - danach 100%% offline nutzbar.^)
powershell -NoProfile -Command "$exe = [System.IO.Path]::Combine($env:INSTALL_DIR, 'llama-cpp', 'llama-server.exe'); $args = @('-hf', $env:LLAMA_HF_REPO, '--host', '127.0.0.1', '--port', '18089', '--ctx-size', '4096', '-ngl', $env:LLAMA_GPU_LAYERS, '--flash-attn', 'on', '--jinja'); $p = Start-Process -FilePath $exe -ArgumentList $args -WorkingDirectory ([System.IO.Path]::Combine($env:INSTALL_DIR, 'llama-cpp')) -NoNewWindow -PassThru; $ready = $false; for ($i=0; $i -lt 1800; $i++) { if ($p.HasExited) { break }; try { $r = Invoke-WebRequest -Uri 'http://127.0.0.1:18089/health' -UseBasicParsing -TimeoutSec 2; if ($r.StatusCode -eq 200) { $ready = $true; break } } catch { Start-Sleep -Seconds 2 } }; if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue }; if (-not $ready) { exit 1 }"
if errorlevel 1 (
    echo.
    echo [FEHLER] Das Modell !LLAMA_HF_REPO! konnte nicht geladen werden.
    echo.
    echo [LOESUNG]
    echo   Pruefe Internetverbindung, freien Speicherplatz und NVIDIA-Treiber
    echo   und starte "install.bat" erneut ^(teilweise geladene Dateien bleiben im Cache^).
    echo.
    pause
    exit /b 1
)

echo   [OK] Modell !LLAMA_MODEL_NAME! (inkl. Vision) erfolgreich geladen und geprueft.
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
:: CONFIG.ENV SCHREIBEN ODER GEZIELT AKTUALISIEREN (LLAMA_* KEYS)
:: ------------------------------------------------------------------------
:STEP_CONFIG
if exist "!INSTALL_DIR!\config.env" (
    if not "!INSTALL_MODE!"=="UPGRADE_WEBUI" (
        echo   -^> Aktuell: Aktualisiere Modell-Eintraege in config.env ^(persoenliche Settings bleiben erhalten^)...
        powershell -NoProfile -Command "$p = [System.IO.Path]::Combine($env:INSTALL_DIR, 'config.env'); $lines = [System.IO.File]::ReadAllLines($p); $updates = @{ 'LLAMA_MODEL_NAME' = $env:LLAMA_MODEL_NAME; 'LLAMA_HF_REPO' = $env:LLAMA_HF_REPO; 'LLAMA_CTX' = $env:LLAMA_CTX; 'LLAMA_GPU_LAYERS' = $env:LLAMA_GPU_LAYERS }; $seen = @{}; $out = @(); foreach ($l in $lines) { $matched = $false; foreach ($k in $updates.Keys) { if ($l -match ('^' + $k + '=')) { $seen[$k] = $true; $matched = $true; $out += ($k + '=' + $updates[$k]); break } }; if (-not $matched) { $out += $l } }; foreach ($k in $updates.Keys) { if (-not $seen.ContainsKey($k)) { $out += ($k + '=' + $updates[$k]) } }; $utf8NoBom = New-Object System.Text.UTF8Encoding($false); [System.IO.File]::WriteAllLines($p, $out, $utf8NoBom)"
        echo   [OK] config.env aktualisiert ^(WEBUI_AUTH, PORT, API-Keys unveraendert^).
    ) else (
        echo   [OK] Bestehende config.env bleibt unveraendert.
    )
) else (
    echo   -^> Aktuell: Schreibe portable Konfigurationsdatei ^(!INSTALL_DIR!\config.env^)...
    (
        echo # Lokales KI-Paket ^(llama.cpp + Open WebUI^) - Zentrale Konfiguration
        echo # Hinweis: Daten-, Cache- und Temp-Pfade werden beim Start automatisch relativ zum Ordner gesetzt.
        echo LLAMA_MODEL_NAME=!LLAMA_MODEL_NAME!
        echo LLAMA_HF_REPO=!LLAMA_HF_REPO!
        echo LLAMA_CTX=!LLAMA_CTX!
        echo LLAMA_GPU_LAYERS=!LLAMA_GPU_LAYERS!
        echo LLAMA_PORT=8080
        echo LLAMA_API_KEY=none
        echo LLAMA_EXTRA_ARGS=
        echo OPENAI_API_BASE_URL=http://127.0.0.1:8080/v1
        echo OPENAI_API_KEY=sk-local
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
    echo   - KI-Modell:       !LLAMA_MODEL_NAME! ^(Kontext: !LLAMA_CTX!^)
)
echo   - Backend:         llama.cpp Server (nur lokal: 127.0.0.1:8080, Vision aktiv)
echo   - Oberflaeche:     Open WebUI (Port 3000) ^& Control Center (Port 8888)
if "!HAS_LLAMA_BACKUP!"=="1" (
    echo.
    echo   HINWEIS ZU SPEICHERPLATZ:
    echo   Dein vorheriger llama-cpp-Ordner wurde als "llama-cpp_backup" gesichert.
    echo   Sobald alles laeuft, kannst du "llama-cpp_backup" einfach loeschen.
)
echo.
echo ------------------------------------------------------------------------
echo   SO STARTEST DU JETZT ALLES ZUSAMMEN:
echo ------------------------------------------------------------------------
echo   - Empfohlen (ohne Terminalfenster): Doppelklick auf "launcher.bat"
echo     -^> Oeffnet das Control Center unter http://localhost:8888
echo   - Klassisch (Konsole):              Doppelklick auf "start.bat"
echo     -^> Startet llama.cpp + Open WebUI direkt unter http://localhost:3000
echo ========================================================================
echo.
pause
exit /b 0
