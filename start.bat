@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
title Lokales KI-Paket (llama.cpp + Open WebUI) - Start

:: Aktuellen Ordner ermitteln (funktioniert auch nach Verschieben des Ordners)
set "APP_DIR=%~dp0"
if "%APP_DIR:~-1%"=="\" set "APP_DIR=%APP_DIR:~0,-1%"

echo ========================================================================
echo   LOKALES KI-PAKET (llama.cpp + Open WebUI) WIRD GESTARTET
echo ========================================================================
echo.

:: ------------------------------------------------------------------------
:: 1. PRUEFEN, OB INSTALLATION VOLLSTAENDIG IST
:: ------------------------------------------------------------------------
if not exist "%APP_DIR%\config.env" (
    echo [FEHLER] Konfigurationsdatei "config.env" nicht gefunden.
    echo [LOESUNG] Bitte fuehre zuerst "install.bat" aus.
    echo.
    pause
    exit /b 1
)

if not exist "%APP_DIR%\llama-cpp\llama-server.exe" (
    echo [FEHLER] llama.cpp Server ^("llama-cpp\llama-server.exe"^) wurde nicht gefunden.
    echo [LOESUNG] Bitte fuehre zuerst "install.bat" vollstaendig aus.
    echo.
    pause
    exit /b 1
)

if not exist "%APP_DIR%\open-webui-venv\Scripts\python.exe" (
    echo [FEHLER] Open WebUI Python-Umgebung wurde nicht gefunden.
    echo [LOESUNG] Bitte fuehre zuerst "install.bat" vollstaendig aus.
    echo.
    pause
    exit /b 1
)

:: ------------------------------------------------------------------------
:: 2. CONFIG.ENV EINLESEN & PORTABLE PFADE AKTIVIEREN
:: ------------------------------------------------------------------------
echo [1/4] Lade Konfiguration aus config.env...
for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%APP_DIR%\config.env") do (
    if not "%%A"=="" set "%%A=%%B"
)

if "!PORT!"=="" set "PORT=3000"
if "!HOST!"=="" set "HOST=0.0.0.0"
if "!LLAMA_PORT!"=="" set "LLAMA_PORT=8080"
if "!LLAMA_CTX!"=="" set "LLAMA_CTX=32768"
if "!LLAMA_GPU_LAYERS!"=="" set "LLAMA_GPU_LAYERS=99"
if "!LLAMA_HF_REPO!"=="" set "LLAMA_HF_REPO=unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL"

:: Sicherstellen, dass portable Daten-, Cache- und Temp-Ordner existieren
if not exist "%APP_DIR%\data\open-webui" mkdir "%APP_DIR%\data\open-webui"
if not exist "%APP_DIR%\cache\llama-cpp" mkdir "%APP_DIR%\cache\llama-cpp"
if not exist "%APP_DIR%\cache\torch" mkdir "%APP_DIR%\cache\torch"
if not exist "%APP_DIR%\cache\sentence-transformers" mkdir "%APP_DIR%\cache\sentence-transformers"
if not exist "%APP_DIR%\cache\tiktoken" mkdir "%APP_DIR%\cache\tiktoken"
if not exist "%APP_DIR%\tmp" mkdir "%APP_DIR%\tmp"

:: Alte temporaere open-webui-* Ordner im lokalen tmp-Verzeichnis aufraeumen
for /d %%D in ("%APP_DIR%\tmp\open-webui-*") do rd /s /q "%%D" 2>nul

:: Portable Pfade dynamisch auf den aktuellen Ordner setzen (inkl. LLAMA_CACHE & TMPDIR)
set "LLAMA_CACHE=%APP_DIR%\cache\llama-cpp"
set "DATA_DIR=%APP_DIR%\data\open-webui"
set "HF_HOME=%APP_DIR%\cache\huggingface"
set "HUGGINGFACE_HUB_CACHE=%APP_DIR%\cache\huggingface\hub"
set "UV_PYTHON_INSTALL_DIR=%APP_DIR%\cache\uv-python"
set "UV_CACHE_DIR=%APP_DIR%\cache\uv-cache"
set "UV_TOOL_DIR=%APP_DIR%\cache\uv-tools"
set "PIP_CACHE_DIR=%APP_DIR%\cache\pip"
set "XDG_CACHE_HOME=%APP_DIR%\cache"
set "TORCH_HOME=%APP_DIR%\cache\torch"
set "SENTENCE_TRANSFORMERS_HOME=%APP_DIR%\cache\sentence-transformers"
set "TIKTOKEN_CACHE_DIR=%APP_DIR%\cache\tiktoken"
set "TMPDIR=%APP_DIR%\tmp"
set "TEMP=%APP_DIR%\tmp"
set "TMP=%APP_DIR%\tmp"

:: Falls der Zielordner verschoben wurde: pyvenv.cfg automatisch auf lokalen Python-Pfad anpassen
powershell -NoProfile -Command "$cfg = [System.IO.Path]::Combine($env:APP_DIR, 'open-webui-venv', 'pyvenv.cfg'); if ([System.IO.File]::Exists($cfg)) { $lines = [System.IO.File]::ReadAllLines($cfg); $homeLine = $lines | Where-Object { $_ -match '^\s*home\s*=' } | Select-Object -First 1; if ($homeLine) { $curHome = ($homeLine -split '=', 2)[1].Trim(); if (-not [System.IO.File]::Exists([System.IO.Path]::Combine($curHome, 'python.exe'))) { $uvPy = [System.IO.Path]::Combine($env:APP_DIR, 'cache', 'uv-python'); $found = Get-ChildItem -Path $uvPy -Filter 'python.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1; if ($found) { $newHome = $found.DirectoryName; $updated = $lines | ForEach-Object { if ($_ -match '^\s*home\s*=') { 'home = ' + $newHome } else { $_ } }; $utf8NoBom = New-Object System.Text.UTF8Encoding($false); [System.IO.File]::WriteAllLines($cfg, $updated, $utf8NoBom); Write-Host '  [INFO] Ordner-Verschiebung erkannt - Python-Umgebung automatisch angepasst.' } } } }"

:: Lokale LAN-IPv4-Adresse ueber Default-Gateway ermitteln (Fallback auf aktive Adapter)
set "LAN_IP="
for /f "usebackq delims=" %%A in (`powershell -NoProfile -Command "$ip = $null; $r = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric, InterfaceMetric | Select-Object -First 1; if ($r) { $ip = Get-NetIPAddress -InterfaceIndex $r.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -notmatch '^169\.254\.' -and $_.IPAddress -ne '127.0.0.1' } | Select-Object -First 1 -ExpandProperty IPAddress }; if (-not $ip) { $ip = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.AddressState -eq 'Preferred' -and $_.InterfaceAlias -notmatch 'Loopback|vEthernet|WSL|VirtualBox|VMware|Tailscale|WireGuard|ZeroTier|Docker' -and $_.IPAddress -notmatch '^169\.254\.' -and $_.IPAddress -ne '127.0.0.1' } | Sort-Object InterfaceMetric | Select-Object -First 1 -ExpandProperty IPAddress }; if ($ip) { $ip }" 2^>nul`) do (
    set "LAN_IP=%%A"
)

echo   [OK] Modell: !LLAMA_MODEL_NAME! (!LLAMA_HF_REPO!)
echo   [OK] Datenverzeichnis (Open WebUI): !DATA_DIR!
echo   [OK] Modell-Cache (llama.cpp): !LLAMA_CACHE!
echo.

:: ------------------------------------------------------------------------
:: 3. LLAMA.CPP SERVER STARTEN (NUR LOKAL AUF 127.0.0.1:LLAMA_PORT)
:: ------------------------------------------------------------------------
echo [2/4] Starte llama.cpp KI-Server (nur lokal: 127.0.0.1:!LLAMA_PORT!)...

set "STARTED_LLAMA=0"
set "LLAMA_PID="

curl -sf http://127.0.0.1:!LLAMA_PORT!/health >nul 2>&1
if not errorlevel 1 (
    echo   [INFO] llama.cpp Server laeuft bereits auf Port !LLAMA_PORT! - ueberspringe Neustart.
    goto START_WEBUI
)

set "LLAMA_DIR=%APP_DIR%\llama-cpp"
set "LLAMA_EXE=%APP_DIR%\llama-cpp\llama-server.exe"
if /i "!LLAMA_API_KEY!"=="none" set "LLAMA_API_KEY="
del "%APP_DIR%\tmp\llama.pid" 2>nul
powershell -NoProfile -Command "$args = @('-hf', $env:LLAMA_HF_REPO, '--host', '127.0.0.1', '--port', $env:LLAMA_PORT, '--ctx-size', $env:LLAMA_CTX, '-ngl', $env:LLAMA_GPU_LAYERS, '--flash-attn', 'on', '--jinja', '--metrics'); if ($env:LLAMA_API_KEY -and $env:LLAMA_API_KEY.Trim().ToLower() -ne 'none') { $args += @('--api-key', $env:LLAMA_API_KEY.Trim()) }; if ($env:LLAMA_EXTRA_ARGS) { $args += ($env:LLAMA_EXTRA_ARGS -split '\s+' | Where-Object { $_ }) }; $p = Start-Process -FilePath $env:LLAMA_EXE -ArgumentList $args -WorkingDirectory $env:LLAMA_DIR -WindowStyle Minimized -PassThru; [System.IO.File]::WriteAllText([System.IO.Path]::Combine($env:APP_DIR, 'tmp', 'llama.pid'), $p.Id.ToString())"
if exist "%APP_DIR%\tmp\llama.pid" (
    set /p LLAMA_PID=<"%APP_DIR%\tmp\llama.pid"
    del "%APP_DIR%\tmp\llama.pid" 2>nul
)
set "STARTED_LLAMA=1"

:: ------------------------------------------------------------------------
:: 4. AUF LLAMA.CPP HEALTH-CHECK WARTEN
:: ------------------------------------------------------------------------
echo [3/4] Warte, bis das KI-Modell in VRAM/RAM geladen ist...
echo   -^> Hinweis: Je nach Modellgroesse dauert dies 10 Sekunden bis 2 Minuten.

set /a "WAIT_SEC=0"
set /a "MAX_WAIT=300"

:WAIT_LLAMA
curl -sf http://127.0.0.1:!LLAMA_PORT!/health >nul 2>&1
if not errorlevel 1 (
    echo.
    echo   [OK] llama.cpp Server ist bereit und antwortet auf Port !LLAMA_PORT!.
    goto START_WEBUI
)

if !WAIT_SEC! GEQ !MAX_WAIT! (
    echo.
    echo [FEHLER] Zeitueberschreitung nach !MAX_WAIT! Sekunden.
    echo [LOESUNG]
    echo   1. Pruefe das minimierte llama-server Fenster auf Fehlermeldungen
    echo      ^(z. B. zu wenig VRAM/RAM oder abweichender Port^).
    echo   2. Schliesse das Fenster und starte "start.bat" erneut.
    echo.
    pause
    exit /b 1
)

timeout /t 3 /nobreak >nul
set /a "WAIT_SEC+=3"
echo   ... lade Modell (!WAIT_SEC! Sek. vergangen)
goto WAIT_LLAMA

:: ------------------------------------------------------------------------
:: 5. OPEN WEBUI STARTEN (LOKAL + LAN) & BROWSER AUTOMATISCH OEFFNEN
:: ------------------------------------------------------------------------
:START_WEBUI
echo.
echo [4/4] Starte Open WebUI auf !HOST!:!PORT! (lokal + Heimnetz)...
echo   -^> Der Browser oeffnet sich automatisch auf diesem PC, sobald Open WebUI bereit ist.
echo.
echo ========================================================================
echo   ERREICHBARKEIT VON OPEN WEBUI:
echo   - Auf diesem PC:              http://localhost:!PORT!
if defined LAN_IP (
    echo   - Auf Tablet/Laptop im WLAN:  http://!LAN_IP!:!PORT!
) else (
    echo   - Auf Tablet/Laptop im WLAN:  http://^<IP-dieses-PCs^>:!PORT!
    echo     ^(IP ermitteln mit: ipconfig^)
)
echo   - llama.cpp Web-UI (lokal):   http://localhost:!LLAMA_PORT!
echo.
echo   HINWEIS FUER HEIMNETZ-ZUGRIFF:
echo   Falls Windows beim ersten Start ein Firewall-Popup zeigt, klicke auf
echo   "Zugriff zulassen" (Haken bei "Private Netzwerke"). Details: README.md
echo.
echo   ZUM BEENDEN: Druecke Strg+C in diesem Fenster.
echo ========================================================================
echo.

:: Browser automatisch oeffnen, sobald Open WebUI antwortet (bis zu 5 Min. beim Erststart)
start "" /min powershell -NoProfile -WindowStyle Hidden -Command "for ($i=0; $i -lt 150; $i++) { try { $r = Invoke-WebRequest -Uri ('http://127.0.0.1:' + $env:PORT) -UseBasicParsing -TimeoutSec 2; Start-Process ('http://localhost:' + $env:PORT); break } catch { Start-Sleep -Seconds 2 } }"

:: Open WebUI ueber relocatable Python starten (lenkt Open WebUIs /tmp-mkdtemp strikt nach %APP_DIR%\tmp um)
set "WEBUI_PY=%APP_DIR%\open-webui-venv\Scripts\python.exe"
set "WEBUI_BOOT=import os, tempfile; _m = tempfile.mkdtemp; tempfile.mkdtemp = lambda suffix=None, prefix=None, dir=None: _m(suffix=suffix, prefix=prefix, dir=(os.environ.get('TMPDIR') or dir) if (str(dir) in ('/tmp', '\tmp') or (prefix and str(prefix).startswith('open-webui-'))) else dir); from open_webui import app; app()"
powershell -NoProfile -Command "$ec = 0; try { & $env:WEBUI_PY -c $env:WEBUI_BOOT serve --host $env:HOST --port $env:PORT; $ec = $LASTEXITCODE } finally { if ($env:STARTED_LLAMA -eq '1') { Write-Host ''; Write-Host '[INFO] Open WebUI wurde beendet. Stoppe llama.cpp Server...'; if ($env:LLAMA_PID) { cmd /c ('taskkill /pid ' + $env:LLAMA_PID + ' /t /f >nul 2>&1') } }; Get-ChildItem -Path (Join-Path $env:APP_DIR 'tmp') -Filter 'open-webui-*' -Directory -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue; Write-Host '[OK] Alle Dienste wurden beendet.' }; exit $ec"
set "WEBUI_EXIT=!errorlevel!"

if not "!WEBUI_EXIT!"=="0" (
    echo.
    echo [FEHLER] Open WebUI wurde unerwartet beendet ^(Exit-Code: !WEBUI_EXIT!^).
    echo [LOESUNG] Pruefe die obige Fehlermeldung ^(z. B. Port !PORT! bereits belegt^).
    echo.
    pause
    exit /b !WEBUI_EXIT!
)

timeout /t 2 /nobreak >nul
exit /b 0
