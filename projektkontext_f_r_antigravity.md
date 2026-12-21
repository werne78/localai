# Projektkontext: Portables Lokales KI-Paket (llama.cpp + Open WebUI)

Dieses Dokument fasst den Stand des **`llama-cpp`-Branches**, alle Architekturentscheidungen, Konfigurationen und gelösten Fallstricke zusammen. *(Der `main`-Branch enthält weiterhin die ursprüngliche Strata-Version.)*

---

## 1. Projektziel & Rahmenbedingungen
* **Ziel:** Ein einfach zu installierendes, 100 % portables lokales KI-Paket für Standard-Windows-10/11-Rechner (64-Bit) **ohne Docker**, **ohne vorinstalliertes Python**, **ohne CUDA Toolkit** und **ohne Git**.
* **Komponenten:**
  * **llama.cpp (`llama-server.exe`, Windows x64 CUDA 12.4 + CUDA DLLs):** Lokale Inference-Engine mit OpenAI-kompatibler API (`/v1`), nativer Vision-Unterstützung (`mmproj`), Flash Attention, Jinja und integrierter Web-UI (`http://localhost:8080`).
  * **Open WebUI:** Web-Frontend für Chat, RAG/Wissensdatenbanken, Bild-Upload und Nutzung im lokalen Netzwerk (`http://0.0.0.0:3000`).
  * **LocalAI Control Center (`launcher.bat`):** Zero-Dependency WebUI (`http://127.0.0.1:8888`) auf Basis der Python-Standardbibliothek zum Starten/Stoppen/Konfigurieren von `llama.cpp`, Open WebUI und erweiterbaren Apps (`DocScan`, `PicScan`) ohne sichtbare Terminalfenster (`CREATE_NO_WINDOW`).
* **Portabilität:** Alle Downloads, `llama-cpp`-Binaries, Modell-Caches (`LLAMA_CACHE=%APP_DIR%\cache\llama-cpp`), Python-Runtimes, ML-Caches (`uv`, `pip`, `huggingface`, `torch`, `sentence-transformers`, `tiktoken`), `tmp` und `data\open-webui` liegen strikt im Zielordner.

---

## 2. Modellauswahl (`install.bat` & Control Center)
`install.bat` ermittelt GPU-VRAM und System-RAM, gibt eine Hardware-Empfehlung aus und bietet 4 Vision-fähige GGUF-Modelle zur Auswahl (inkl. **Gemma 4 12B**):

| Option | Modell | Hugging-Face-Repo (`-hf`) | Größe | Empfohlen für | Standard-Kontext |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `[1]` | **Gemma 4 12B (`UD-Q4_K_XL`)** | `unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL` | ~9 GB | 8–12 GB VRAM, 16+ GB RAM | 16K–64K |
| `[2]` | **Gemma 4 12B (`Q8_0`)** | `unsloth/gemma-4-12b-it-GGUF:Q8_0` | ~14 GB | 16+ GB VRAM, 32+ GB RAM | 32K–64K |
| `[3]` | **Qwen4-35B-A3B (`UD-Q4_K_XL`)** | `unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL` | ~36 GB | 24+ GB VRAM, 32+ GB RAM | 64K–128K |
| `[4]` | **Qwen4-35B-A3B (`UD-IQ3_XXS`)** | `unsloth/Qwen4-35B-A3B-GGUF:UD-IQ3_XXS` | ~26 GB | 12+ GB VRAM, 32+ GB RAM | 32K–64K |

---

## 3. Wichtige Fallstricke (Do Not Regress!)
1. **Batch-Klammern in `if (...)`-Blöcken:** Alle runden Klammern in `echo`-Zeilen innerhalb von `if (...)`-Blöcken müssen mit `^(` und `^)` maskiert sein.
2. **Open WebUI `/tmp`-Bug auf Windows:** Open WebUI hardcodet `tempfile.mkdtemp(prefix='open-webui-', dir='/tmp')`. Sowohl `start.bat` als auch `launcher/server.py` leiten `tempfile.mkdtemp` per Startup-Shim strikt nach `%APP_DIR%\tmp` um.
3. **`launcher.bat` Kaltstart:** `launcher.bat` pollt das leichte `/api/ping`-Endpoint (nicht `/api/status`), damit der Browser bereits beim ersten Start zuverlässig öffnet.
4. **Kodierung:** Alle `.bat`-Dateien müssen als **UTF-8 ohne BOM** mit Windows-Zeilenumbrüchen (CRLF) und `chcp 65001 >nul` gespeichert werden.
5. **Python-Version:** Open WebUI benötigt zwingend **Python 3.12** in einer eigenen, verschiebbaren `.venv` (`--relocatable` + automatische `pyvenv.cfg`-Reparatur beim Start).
