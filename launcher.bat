@echo off
chcp 65001 >nul
setlocal EnableDelayedExpansion
title LocalAI Control Center

set "APP_DIR=%~dp0"
if "%APP_DIR:~-1%"=="\" set "APP_DIR=%APP_DIR:~0,-1%"

set "LAUNCHER_PORT=8888"
if exist "%APP_DIR%\config.env" (
    for /f "usebackq eol=# tokens=1,* delims==" %%A in ("%APP_DIR%\config.env") do (
        if /i "%%A"=="LAUNCHER_PORT" set "LAUNCHER_PORT=%%B"
    )
)

:: Falls Control Center bereits laeuft, direkt Browser oeffnen
curl -sf http://127.0.0.1:!LAUNCHER_PORT!/api/ping >nul 2>&1
if not errorlevel 1 (
    start "" "http://localhost:!LAUNCHER_PORT!"
    exit /b 0
)

:: Portables Python finden (bevorzugt pythonw.exe ohne Konsolenfenster)
set "PY_EXE="
if exist "%APP_DIR%\open-webui-venv\Scripts\pythonw.exe" (
    set "PY_EXE=%APP_DIR%\open-webui-venv\Scripts\pythonw.exe"
) else if exist "%APP_DIR%\open-webui-venv\Scripts\python.exe" (
    set "PY_EXE=%APP_DIR%\open-webui-venv\Scripts\python.exe"
) else (
    for /f "usebackq delims=" %%P in (`powershell -NoProfile -Command "$p = Get-ChildItem -Path ([System.IO.Path]::Combine($env:APP_DIR, 'cache', 'uv-python')) -Filter 'pythonw.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName; if (-not $p) { $p = Get-ChildItem -Path ([System.IO.Path]::Combine($env:APP_DIR, 'cache', 'uv-python')) -Filter 'python.exe' -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty FullName }; if ($p) { $p }"`) do (
        set "PY_EXE=%%P"
    )
)

if "!PY_EXE!"=="" (
    where pythonw >nul 2>&1
    if not errorlevel 1 (
        set "PY_EXE=pythonw"
    ) else (
        where python >nul 2>&1
        if not errorlevel 1 set "PY_EXE=python"
    )
)

if "!PY_EXE!"=="" (
    echo [FEHLER] Keine portable Python-Runtime gefunden.
    echo [LOESUNG] Bitte fuehre zuerst "install.bat" aus.
    echo.
    pause
    exit /b 1
)

if not exist "%APP_DIR%\launcher\server.py" (
    echo [FEHLER] "%APP_DIR%\launcher\server.py" wurde nicht gefunden.
    echo.
    pause
    exit /b 1
)

:: Control Center komplett ohne sichtbares Terminal-Fenster starten
set "SERVER_PY=%APP_DIR%\launcher\server.py"
powershell -NoProfile -Command "Start-Process -FilePath $env:PY_EXE -ArgumentList ([char]34 + $env:SERVER_PY + [char]34) -WorkingDirectory $env:APP_DIR -WindowStyle Hidden"

:: Kurz warten, bis /api/ping antwortet, und Browser direkt oeffnen
powershell -NoProfile -Command "for ($i=0; $i -lt 40; $i++) { try { $r = Invoke-WebRequest -Uri ('http://127.0.0.1:' + $env:LAUNCHER_PORT + '/api/ping') -UseBasicParsing -TimeoutSec 2; Start-Process ('http://localhost:' + $env:LAUNCHER_PORT); break } catch { Start-Sleep -Milliseconds 250 } }"

exit /b 0
