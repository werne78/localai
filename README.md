# LocalAI – Portables Lokales KI-Paket für Windows (Strata + Open WebUI)

Ein **100 % portables, sofort einsatzbereites lokales KI-Paket** für Windows 10/11 (64-Bit) – **ohne Docker**, **ohne vorinstalliertes Python** und **ohne Git**.

Alle Downloads, Python-Runtimes, KI-Modelle, Caches (`uv`, `pip`, `huggingface`, `torch`, `sentence-transformers`, `tiktoken`), temporäre Dateien (`tmp`) sowie die Open-WebUI-Datenbank (`data\open-webui`) bleiben strikt im gewählten Zielordner. Der gesamte Ordner lässt sich jederzeit auf ein anderes Laufwerk verschieben oder durch einfaches Löschen rückstandslos entfernen.

---

## Architektur & Komponenten

| Komponente | Adresse / Port | Aufgabe |
| :--- | :--- | :--- |
| **[Strata](https://github.com/Niko1221/Strata)** | `http://127.0.0.1:8080` *(nur lokal)* | Lokale Inference-Engine für GPU/CPU mit OpenAI- (`/v1`) und Anthropic-kompatibler API (`/v1/messages`). |
| **[Open WebUI](https://github.com/open-webui/open-webui)** | `http://0.0.0.0:3000` *(lokal & Heimnetz)* | Moderne Chat-Oberfläche mit RAG/Wissensdatenbanken, Bild-Upload, Presets und Zugriff von Tablet/Smartphone/Laptop im WLAN. |
| **[uv](https://github.com/astral-sh/uv)** | `bin\uv.exe` *(automatisch geladen)* | Portable Python-3.12-Verwaltung für die isolierte, verschiebbare Open-WebUI-Umgebung (`open-webui-venv`). |

---

## Systemvoraussetzungen

* **Betriebssystem:** Windows 10 (ab Version 1803) oder Windows 11 (64-Bit)
* **Grafikkarte:** NVIDIA-GPU mit aktuellem Treiber (z. B. RTX 4070 / 4080 / 5080)
* **Arbeitsspeicher:** Mindestens **32 GB RAM** (ab 64 GB RAM wird automatisch ein größeres 125B-MoE-Modell gewählt)
* **Freier Speicherplatz:** 45–80 GB auf dem Ziellaufwerk (je nach erkanntem Hardware-Profil)
* **Internetverbindung:** Nur einmalig für die Einrichtung (danach 100 % offline nutzbar)
* **Visual C++ Redistributable (x64):** Falls noch nicht vorhanden, installiert `install.bat` es automatisch (per `winget` mit direktem Microsoft-Download-Fallback).

---

## Automatische Hardware- & Modellauswahl

`install.bat` erkennt VRAM (bei Multi-GPU automatisch die Karte mit dem meisten VRAM) sowie System-RAM und wählt das passende Modell automatisch aus:

| System-RAM | GPU / VRAM | Strata-Familie & Modell | Kontext | Min. freier Speicher |
| :--- | :--- | :--- | :--- | :--- |
| **64 GB** (`>= 56 GB`) | `>= 15 GB` (z. B. RTX 4080/5080) | `qwen` / `IQ3_S` *(Qwen3.8-Flash-Next 125B MoE)* | `32768` | 80 GB |
| **64 GB** (`>= 56 GB`) | `< 15 GB` (z. B. RTX 4070) | `qwen` / `IQ3_XXS` *(Qwen3.8-Flash-Next 125B MoE)* | `32768` | 70 GB |
| **32 GB** (`>= 28 GB`) | `>= 15 GB` (z. B. RTX 4080/5080) | `qwen36` / `UD-Q4_K_XL` *(Qwen3.6-35B-A3B, Vision)* | `65536` | 45 GB |
| **32 GB** (`>= 28 GB`) | `< 15 GB` (z. B. RTX 4070) | `qwen36` / `UD-Q4_K_XL` *(Qwen3.6-35B-A3B, Vision)* | `32768` | 45 GB |

---

## Installation

1. Repository herunterladen (z. B. über **Code → Download ZIP**) und **vollständig** in einen beliebigen Ordner entpacken (z. B. `D:\Lokale-KI`) – nicht direkt aus der ZIP-Vorschau starten.
2. Doppelklick auf **`install.bat`** *(alternativ per Parameter: `install.bat "D:\Lokale-KI"`).*
   * Bei einer Windows-SmartScreen-Warnung: **„Weitere Informationen“ → „Trotzdem ausführen“**.
3. Zielordner mit `[Enter]` bestätigen oder einen eigenen Pfad eingeben (relative Pfade werden automatisch aufgelöst).
4. Das Skript erledigt alle 6 Schritte vollautomatisch:
   1. Portable Ordnerstruktur anlegen & `bin\uv.exe` laden
   2. NVIDIA-GPU & Treiber prüfen
   3. System-RAM auslesen & optimales Modell bestimmen
   4. Freien Speicherplatz & Visual C++ Redistributable (x64) prüfen
   5. Strata herunterladen, einrichten und das KI-Modell laden *(je nach Leitung ca. 15–60 Min.)*
   6. Isolierte, verschiebbare Python-3.12-Umgebung (`open-webui-venv`) mit Open WebUI einrichten und `config.env` generieren

---

## Starten & Beenden

### Starten
1. Doppelklick auf **`start.bat`** im Zielordner.
2. Strata startet in einem separaten Fenster (`Strata KI-Server`, ohne eigenen Browser-Tab) und lädt das Modell in RAM/VRAM *(ca. 1–3 Minuten)*.
3. Sobald der `/health`-Check erfolgreich ist, startet Open WebUI und öffnet automatisch den Browser unter **`http://localhost:3000`**.
4. Im Standard ist der anmeldefreie Single-User-Modus aktiv (`WEBUI_AUTH=False`) – du landest direkt im Chat ohne Registrierung oder Login.

### Beenden
* Im schwarzen Hauptfenster **`Strg+C`** drücken *(die anschließende Windows-Rückfrage „Batchvorgang abbrechen (J/N)?“ kann beliebig mit `J` oder `N` bestätigt werden)*.
* Open WebUI, das selbst gestartete Strata-Fenster (über gespeicherte PID) sowie temporäre `tmp\open-webui-*`-Ordner werden dabei immer sauber beendet bzw. aufgeräumt.

---

## Nutzung im lokalen Netzwerk (Tablet, Smartphone, weiterer Laptop)

Die KI-Berechnung läuft komplett auf dem NVIDIA-PC; andere Geräte im selben WLAN/LAN nutzen Open WebUI einfach im Browser.

1. **`start.bat`** auf dem NVIDIA-PC starten – die passende Netzwerk-URL (z. B. `http://192.168.178.42:3000`) wird direkt im Startfenster angezeigt.
2. **Windows-Firewall einmalig freigeben:**
   * **Automatisch:** Beim ersten Start im Windows-Firewall-Popup den Haken bei **„Private Netzwerke“** lassen und **„Zugriff zulassen“** klicken.
   * **Manuell** *(falls kein Popup erscheint – PowerShell als Administrator)*:
     ```powershell
     New-NetFirewallRule -DisplayName "Open WebUI (LAN)" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -Profile Private
     ```
   * Prüfen, dass das WLAN/LAN unter *Windows-Einstellungen → Netzwerk und Internet* als **„Privates Netzwerk“** eingestuft ist.
3. Angezeigte URL (`http://<PC-IP>:3000`) auf Tablet, Smartphone oder Laptop im Browser öffnen.

### Tipps für den Heimnetz-Betrieb
* **Feste IP:** Im Router (z. B. Fritz!Box) für den NVIDIA-PC *„Diesem Netzwerkgerät immer die gleiche IPv4-Adresse zuweisen“* aktivieren, damit Lesezeichen dauerhaft gültig bleiben.
* **Ohne Firewall-Freigabe:** Alternativ lässt sich ein kostenloses Mesh-VPN wie **Tailscale** auf PC und Tablet nutzen.
* **Sicherheit:** Strata bleibt strikt auf `127.0.0.1:8080` gebunden und ist aus dem Netzwerk nicht direkt erreichbar.
* **HTTP-Hinweis:** Chat, Bild-Upload und PDF-Wissensdatenbanken funktionieren über `http://` problemlos. Nur Mikrofon-Spracheingabe wird von Browsern auf fremden Geräten meist erst über `https://` erlaubt.

---

## Konfiguration (`config.env`)

`install.bat` erstellt eine zentrale `config.env` im Zielordner. Daten-, Cache- und Temp-Pfade werden von `start.bat` immer automatisch relativ zum aktuellen Ordner gesetzt.

```env
STRATA_FAMILY=qwen36
STRATA_MODEL=UD-Q4_K_XL
STRATA_CONTEXT=32768
STRATA_PORT=8080
STRATA_API_KEY=sk-strata-lokal-geheim
OPENAI_API_BASE_URL=http://127.0.0.1:8080/v1
OPENAI_API_KEY=sk-strata-lokal-geheim
ENABLE_OLLAMA_API=False
WEBUI_AUTH=False
PORT=3000
HOST=0.0.0.0
```

* **Mehrbenutzer-Modus / Login aktivieren:** Setze `WEBUI_AUTH=True` in `config.env` und starte neu.
  * *Hinweis:* Beim späteren Zurückwechseln von `True` auf `False` muss `data\open-webui\webui.db` einmalig entfernt oder umbenannt werden, da `WEBUI_AUTH=False` nur bei einer frischen Datenbank ohne Nutzerkonten greift.
* **Direkte API-Nutzung für externe Apps:** Lokale Tools (z. B. IDE-Plugins, Skripte) können Strata direkt unter `http://127.0.0.1:8080/v1` (OpenAI-API) oder `http://127.0.0.1:8080/v1/messages` (Anthropic-API) mit dem Key aus `STRATA_API_KEY` ansprechen – auch ohne Open WebUI.

---

## Wartung, Verschieben & Praxis-Tipps

* **Ordner verschieben:** Du kannst den gesamten Zielordner jederzeit auf ein anderes Laufwerk oder in einen anderen Pfad verschieben. `start.bat` erkennt die Verschiebung automatisch und passt `open-webui-venv\pyvenv.cfg` selbstständig an.
* **Reparatur / Update:** Führe `install.bat` einfach erneut auf demselben Zielordner aus. Eine vorhandene `config.env` bleibt dabei unangetastet und bereits geladene Modelle werden weiterverwendet.
* **Deinstallation:** Einfach den Zielordner löschen – es verbleiben keine globalen Python-Pakete, Docker-Images oder Caches.
* **Schnellere Reaktionszeit in Open WebUI:** Unter *Admin-Panel → Einstellungen → Oberfläche (Interface)* lässt sich die automatische Generierung von Chat-Titeln, Tags und Folgefragen deaktivieren, um kurze Wartezeiten zwischen Antworten zu vermeiden.
* **Eingebaute Strata-UI (`http://localhost:8080`):** Falls ein API-Key abgefragt wird, unter *About → Settings* den Wert von `STRATA_API_KEY` aus `config.env` eintragen.

---

## Ordnerstruktur im Repository

```text
localai/
├── install.bat                      # Portabler 6-Schritt-Installer
├── start.bat                        # Launcher für Strata + Open WebUI mit Auto-Repair & Cleanup
├── README.md                        # Diese Dokumentation
├── projektkontext_f_r_antigravity.md # Technischer Projektkontext & Architektur-Notizen
└── .gitattributes                   # Erzwingt CRLF-Zeilenumbrüche für Windows-Batchdateien
```
