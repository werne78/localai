# Projektkontext: Portables Lokales KI-Paket (Strata + Open WebUI)

Dieses Dokument fasst den aktuellen Stand, alle Architekturentscheidungen, Konfigurationen und bereits gelösten Probleme zusammen, damit die Weiterentwicklung nahtlos in **Google Antigravity** fortgesetzt werden kann.

---

## 1. Projektziel & Rahmenbedingungen
* **Ziel:** Ein einfach zu installierendes, 100 % portables lokales KI-Paket für Standard-Windows-10/11-Rechner (64-Bit) **ohne Docker** und **ohne vorinstalliertes Python oder Git**.
* **Komponenten:**
  * **Strata** (lokale Inference-Engine mit OpenAI- und Anthropic-kompatibler API).
  * **Open WebUI** (Web-Frontend für Chat, RAG/Wissensdatenbanken, Presets und Nutzung im lokalen Netzwerk).
* **Portabilität:** Alle Downloads, Python-Runtimes, Caches (`uv`, `pip`, `huggingface`), Modelle, temporäre Dateien (`tmp`) und die Open-WebUI-Datenbank (`DATA_DIR`) liegen strikt im konfigurierbaren Zielordner (`INSTALL_DIR`, Standard: Ordner des Installers).
* **Systemvoraussetzungen auf Ziel-PCs:** Windows 10 (ab 1803) / Windows 11 (wegen nativem `curl.exe` und `tar.exe`), aktueller NVIDIA-Treiber, mind. 32 GB RAM, ausreichend freier Speicherplatz. Fehlendes Visual C++ Redistributable (x64) wird per `winget` nachinstalliert.

---

## 2. Aktueller Paketstand (v6)
Im Zielordner (bzw. im verteilten ZIP `lokales-ki-paket-v6.zip`) liegen folgende Dateien:
* `install.bat`: Prüft Hardware & Voraussetzungen (Multi-GPU: wählt GPU mit größtem VRAM, löst relative Zielpfade absolut auf, sichert leeres `FREE_GB` ab, `winget` + `curl`-Fallback für VC++ Redistributable), erkennt bestehende Installationen und bietet 3 Upgrade-Modi (`[1]` Voll-Upgrade inkl. `strata_backup` & `data\backups\webui-*.db`, `[2]` Nur Modell, `[3]` Nur Open WebUI; auch per CLI-Flags `--update-strata`, `--update-model`, `--update-webui`), lädt `bin\uv.exe` automatisch herunter, lädt Strata als ZIP von GitHub, richtet Qwen4-35B-A3B ein, erstellt eine verschiebbare Python-3.12-Umgebung (`open-webui-venv` mit `--relocatable`) für Open WebUI und aktualisiert bei Upgrades gezielt nur `STRATA_FAMILY`/`STRATA_MODEL`/`STRATA_CONTEXT` in `config.env` (alle Nutzer-Settings & `data\open-webui` bleiben erhalten).
* `start.bat`: Klassischer Konsolen-Launcher. Liest `config.env`, setzt alle Pfade inkl. ML-Caches (`XDG_CACHE_HOME`, `TORCH_HOME`, `SENTENCE_TRANSFORMERS_HOME`, `TIKTOKEN_CACHE_DIR`) dynamisch auf `%~dp0`, repariert `pyvenv.cfg` automatisch nach Ordner-Verschiebung, räumt `tmp\open-webui-*` auf, startet Strata ohne Browser-Tab mit PID-Tracking (`STARTED_STRATA` + `STRATA_PID`), wartet auf `/health`, ermittelt LAN-IPv4 über Default-Gateway, startet Open WebUI portabel via `python.exe -c "from open_webui import app; app()"` im PowerShell-`try/finally`-Wrapper (garantiert Strata-Stopp & `tmp`-Cleanup auch bei `Strg+C` + `J`), pausiert bei unerwartetem Absturz und öffnet den Browser (300s Timeout für Erststart).
* `launcher.bat` + `launcher/server.py` + `launcher/index.html` + `apps.example.json`: Zero-Dependency LocalAI Control Center WebUI (`http://127.0.0.1:8888`, Python-stdlib, 100 % offline). Startet/stoppt/konfiguriert Strata, Open WebUI und erweiterbare Nutzer-Apps (z. B. `DocScan`, `PicScan` über `apps.json`) komplett ohne sichtbare Terminalfenster (`CREATE_NO_WINDOW`), zeigt Live-Logs im Browser, Hardware-Telemetrie (GPU/VRAM/RAM), verfügbare/aktive Modelle sowie 1-Klick-Benchmarks (TTFT, Decode tok/s, Prompt tok/s).
* `config.env`: Zentrale Konfiguration (Ports inkl. `STRATA_PORT`, API-Keys, Modell-Parameter, `WEBUI_AUTH=False`, `HOST=0.0.0.0`, ohne redundante absolute Pfade).
* `README.md`: Endnutzer-Dokumentation inkl. Heimnetz-Nutzung, Firewall-Hinweisen, Verschieben/Reparatur und Praxis-Tipps.

---

## 3. Hardware-Profile & Modellauswahl (`install.bat`)
Die Modellauswahl erfolgt dynamisch über `nvidia-smi` (VRAM, mind. 6 GB) und PowerShell `Win32_ComputerSystem` (RAM, mind. 16 GB) für **Qwen4-35B-A3B** (`--family qwen4-35b-a3b`, Strata `.strata`-Builds inkl. Vision & MTP):

| System-RAM | GPU / VRAM | Strata-Parameter | Kontext | Min. freier Speicher |
| :--- | :--- | :--- | :--- | :--- |
| **64 GB+** (`>= 56 GB`) | 32 GB+ (`>= 30000 MB`) | `--family qwen4-35b-a3b --model Ultra` | `131072` | 65 GB |
| **64 GB+** (`>= 56 GB`) | 24 GB (`>= 22000 MB`) | `--family qwen4-35b-a3b --model Balanced` | `131072` | 60 GB |
| **64 GB+** (`>= 56 GB`) | 16 GB (`>= 15000 MB`) | `--family qwen4-35b-a3b --model Balanced` | `131072` | 60 GB |
| **64 GB+** (`>= 56 GB`) | 6–12 GB (`< 15000 MB`) | `--family qwen4-35b-a3b --model Compact` | `131072` | 40 GB |
| **32 GB** (`>= 28 GB`) | 32 GB+ (`>= 30000 MB`) | `--family qwen4-35b-a3b --model Ultra` | `131072` | 55 GB |
| **32 GB** (`>= 28 GB`) | 24 GB (`>= 22000 MB`) | `--family qwen4-35b-a3b --model Balanced` | `131072` | 50 GB |
| **32 GB** (`>= 28 GB`) | 16 GB (`>= 15000 MB`) | `--family qwen4-35b-a3b --model Compact` | `131072` | 40 GB |
| **32 GB** (`>= 28 GB`) | 12 GB (`>= 11000 MB`) | `--family qwen4-35b-a3b --model Compact` | `65536` | 40 GB |
| **32 GB** (`>= 28 GB`) | 6–10 GB (`>= 5500 MB`) | `--family qwen4-35b-a3b --model Compact` | `32768` | 40 GB |
| **16 GB** (`>= 14 GB`) | 16 GB+ (`>= 15000 MB`) | `--family qwen4-35b-a3b --model Compact` | `65536` | 40 GB |
| **16 GB** (`>= 14 GB`) | 6–12 GB (`>= 5500 MB`) | `--family qwen4-35b-a3b --model Compact` | `32768` | 40 GB |

---

## 4. Netzwerk, Ports & API-Anbindung
* **Strata:** Läuft lokal auf `http://127.0.0.1:8080` (Health-Check: `/health`, OpenAI-API: `/v1`, Anthropic-API: `/v1/messages`).
* **API-Key:** Standardmäßig `STRATA_API_KEY=none` (offizieller Strata-Wert für lokalen Betrieb ohne Key-Abfrage in der Strata-UI) und `OPENAI_API_KEY=sk-local` (Dummy-Key für Open WebUI).
  * Externe Apps auf demselben PC können Strata direkt über `http://127.0.0.1:8080/v1` ansprechen (Open WebUI muss dafür nicht laufen). Bei Bedarf kann in `config.env` ein eigener `STRATA_API_KEY` gesetzt werden.
* **Open WebUI:** Läuft auf `0.0.0.0:3000` (`HOST=0.0.0.0`, `PORT=3000`, `ENABLE_OLLAMA_API=False`).
  * Im lokalen Heimnetz für Tablets/Laptops über `http://<PC-IP>:3000` erreichbar (erfordert einmalige Windows-Firewall-Freigabe für Private Netzwerke).
  * `WEBUI_AUTH=False` ist aktiviert (anmeldefreier Single-User-Modus). **Wichtig:** Greift nur bei einer frischen `data\open-webui\webui.db` ohne bestehende Nutzerkonten.

---

## 5. Bereits gelöste Bugs & wichtige Fallstricke (Do Not Regress!)
1. **Batch-Klammern in `if (...)`-Blöcken:** Unmaskierte runde Klammern `)` in `echo`-Befehlen innerhalb von `if (...)`-Blöcken führen in `cmd.exe` zu Syntaxfehlern. Alle Klammern dort müssen mit `^(` und `^)` maskiert sein.
2. **Strata-Start & Browser-Tab:** Strata wird über `start "Strata KI-Server" /D "%APP_DIR%\strata" cmd /k "set BROWSER=none && START-HERE.bat --no-browser"` gestartet. Dadurch wird `/D` sauber ohne verschachtelte Anführungszeichen genutzt und Strata öffnet keinen eigenen Browser-Tab mehr.
3. **Verwaiste `tmp\open-webui-*`-Ordner außerhalb des Zielordners:** Open WebUI nutzt Pythons `tempfile`-Modul. Wenn `TMPDIR` nicht gesetzt ist oder `%APP_DIR%\tmp` nicht existiert, legt Windows Ordner direkt unter `<Laufwerk>:\tmp\open-webui-*` an. `start.bat` und `install.bat` setzen daher zwingend `TMPDIR`, `TEMP` und `TMP` auf `%APP_DIR%\tmp`, erstellen den Ordner vorab und bereinigen verwaiste `open-webui-*`-Ordner beim Start/Beenden.
4. **Kodierung:** Alle `.bat`-Dateien müssen als **UTF-8 ohne BOM** mit Windows-Zeilenumbrüchen (CRLF) und `chcp 65001 >nul` gespeichert werden.
5. **Python-Version:** Open WebUI benötigt zwingend **Python 3.12** (nicht 3.13+) und eine eigene, von Strata getrennte `.venv`.
