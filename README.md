# LocalAI – Portable Local AI Suite for Windows (Strata + Open WebUI)

A **100% portable, ready-to-use local AI package** for Windows 10/11 (64-bit) — **no Docker**, **no pre-installed Python**, and **no Git** required.

All downloads, Python runtimes, LLM weights, caches (`uv`, `pip`, `huggingface`, `torch`, `sentence-transformers`, `tiktoken`), temporary files (`tmp`), and the Open WebUI database (`data\open-webui`) stay strictly inside your chosen target folder. You can move the entire folder to another drive at any time, or uninstall cleanly by simply deleting the folder.

---

## Architecture & Components

| Component | Address / Port | Purpose |
| :--- | :--- | :--- |
| **LocalAI Control Center** | `http://127.0.0.1:8888` *(local only)* | Zero-dependency WebUI launcher (`launcher.bat`) to start/stop/configure Strata, Open WebUI, and custom apps with hidden terminals, live logs, hardware telemetry, and TTFT/tok/s speed tests. |
| **[Strata](https://github.com/Niko1221/Strata)** | `http://127.0.0.1:8080` *(local only)* | Local GPU/CPU inference engine exposing OpenAI- (`/v1`) and Anthropic-compatible (`/v1/messages`) APIs. |
| **[Open WebUI](https://github.com/open-webui/open-webui)** | `http://0.0.0.0:3000` *(local & LAN)* | Modern chat web UI with RAG/knowledge bases, image uploads, presets, and access from tablets, phones, or laptops on your local network. |
| **[uv](https://github.com/astral-sh/uv)** | `bin\uv.exe` *(auto-downloaded)* | Portable Python 3.12 manager powering the isolated, relocatable Open WebUI virtual environment (`open-webui-venv`). |

---

## System Requirements

* **OS:** Windows 10 (version 1803 or newer) or Windows 11 (64-bit)
* **GPU:** NVIDIA GPU with at least **6 GB VRAM** and up-to-date drivers (e.g., RTX 3060 / 4060 / 4070 / 4080 / 4090 / 5080 / 5090)
* **RAM:** At least **16 GB system RAM** (32 GB+ recommended; 64 GB+ enables larger builds and Q8 PLE table)
* **Disk Space:** 40–65 GB free on the target drive (depending on the detected hardware profile)
* **Internet Connection:** Required once for initial setup (100% offline afterwards)
* **Visual C++ Redistributable (x64):** Automatically installed by `install.bat` if missing (via `winget`, with a direct Microsoft download fallback).

---

## Automatic Hardware & Model Selection

`install.bat` detects GPU VRAM (automatically picking the highest-VRAM GPU on multi-GPU systems) and system RAM, then selects the recommended **Qwen4-35B-A3B** (`--family qwen4-35b-a3b`) Strata build (with Vision & MTP drafting):

| System RAM | GPU / VRAM | Strata Build | Context | Min. Free Space | Mode / Notes |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **64 GB+** (`>= 56 GB`) | **32 GB+** (`>= 30 GB`, e.g., RTX 5090 / Pro) | `Ultra` | `131072` (128K) | 65 GB | Full model in VRAM + PLE in RAM (highest quality) |
| **64 GB+** (`>= 56 GB`) | **24 GB** (`>= 22 GB`, e.g., RTX 3090 / 4090) | `Balanced` | `131072` (128K) | 60 GB | Full model in VRAM + PLE in RAM |
| **64 GB+** (`>= 56 GB`) | **16 GB** (`>= 15 GB`, e.g., RTX 4080 / 5080) | `Balanced` | `131072` (128K) | 60 GB | Hybrid 16 GB VRAM + 64 GB RAM |
| **64 GB+** (`>= 56 GB`) | **6–12 GB** (`< 15 GB`, e.g., RTX 3060 / 4060 / 4070) | `Compact` | `131072` (128K) | 40 GB | Fast hybrid VRAM + RAM, 128K context |
| **32 GB** (`>= 28 GB`) | **32 GB+** (`>= 30 GB`, e.g., RTX 5090 / Pro) | `Ultra` | `131072` (128K) | 55 GB | Full model in VRAM + PLE-Q4 in RAM |
| **32 GB** (`>= 28 GB`) | **24 GB** (`>= 22 GB`, e.g., RTX 3090 / 4090) | `Balanced` | `131072` (128K) | 50 GB | Full model in VRAM + PLE-Q4 in RAM |
| **32 GB** (`>= 28 GB`) | **16 GB** (`>= 15 GB`, e.g., RTX 4080 / 5080) | `Compact` | `131072` (128K) | 40 GB | Full model in VRAM + PLE-Q4 in RAM |
| **32 GB** (`>= 28 GB`) | **12 GB** (`>= 11 GB`, e.g., RTX 4070 / 5070) | `Compact` | `65536` (64K) | 40 GB | Fast hybrid VRAM + RAM, 64K context |
| **32 GB** (`>= 28 GB`) | **6–10 GB** (`>= 5.5 GB`, e.g., RTX 3060 / 4060) | `Compact` | `32768` (32K) | 40 GB | Elastic hybrid VRAM + RAM, 32K context |
| **16 GB** (`>= 14 GB`) | **16 GB+** (`>= 15 GB`, e.g., RTX 4080 / 4090 / 5080) | `Compact` | `65536` (64K) | 40 GB | Model in VRAM, PLE-Q4 streamed from RAM/SSD |
| **16 GB** (`>= 14 GB`) | **6–12 GB** (`>= 5.5 GB`, e.g., RTX 3060 / 4060 / 4070) | `Compact` | `32768` (32K) | 40 GB | Elastic VRAM + RAM + SSD tiering, 32K context |

---

## Installation

1. Download this repository (e.g., **Code → Download ZIP**) and **extract it completely** to any folder (e.g., `D:\LocalAI`) — do not run directly from the ZIP preview.
2. Double-click **`install.bat`** *(or pass a target directory via CLI: `install.bat "D:\LocalAI"`).*
   * If Windows SmartScreen appears, click **More info → Run anyway**.
3. Press `[Enter]` to accept the default target folder, or enter a custom path (relative paths are resolved automatically).
4. The installer automatically performs 6 steps:
   1. Creates the portable directory layout and downloads `bin\uv.exe`
   2. Checks NVIDIA GPU and driver version
   3. Reads system RAM and selects the matching model profile
   4. Checks free disk space and installs Visual C++ Redistributable (x64) if needed
   5. Downloads and configures Strata and fetches the selected LLM *(~15–60 min depending on connection speed)*
   6. Creates an isolated, relocatable Python 3.12 environment (`open-webui-venv`), installs Open WebUI, and writes `config.env`

---

## Starting & Stopping

### Option A: LocalAI Control Center WebUI (Recommended — Hidden Terminals)
Double-click **`launcher.bat`** to open the built-in Control Center at **`http://localhost:8888`** with **zero visible terminal windows**:

* **Start / Stop / Configure** Strata, Open WebUI, and your own apps with one click.
* **Live Status & Telemetry:** GPU VRAM, utilization, temperature, system RAM, available & active models, and direct links to every Web UI (including your LAN URL).
* **Performance Metrics:** Built-in 1-click **Speed Test** measuring exact **Time-to-First-Token (TTFT)**, **decode tokens/sec**, and **prompt tokens/sec**, plus benchmark history.
* **Extensible Custom Apps (`apps.json`):** Pre-configured templates for **DocScan** and **PicScan** — add, edit, start, stop, view logs, and open the Web UI of any local app right from the dashboard.
* **Live In-Browser Logs:** Inspect stdout/stderr of any hidden service directly in the **Live Logs** tab.
* **Clean Shutdown:** Click **Shut Down** in the header to stop all managed services and close the Control Center.

### Option B: Classic Console Launcher (`start.bat`)
1. Double-click **`start.bat`** inside the installation folder.
2. Strata launches in a separate console window (`Strata KI-Server`, without opening its own browser tab) and loads the model into RAM/VRAM *(~1–3 minutes)*.
3. Once Strata's `/health` endpoint responds, Open WebUI starts and automatically opens your browser at **`http://localhost:3000`**.
4. Passwordless single-user mode (`WEBUI_AUTH=False`) is enabled by default — you land straight in the chat without registration or login.
5. **Stopping:** Press **`Ctrl+C`** in the main console window *(the Windows `Terminate batch job (Y/N)?` prompt can be answered with either `Y` or `N`)*. Open WebUI, the Strata instance started by `start.bat`, and any temporary `tmp\open-webui-*` directories are always shut down and cleaned up cleanly.

---

## Local Network Access (Tablet, Phone, Laptop)

All inference runs on the NVIDIA PC; other devices on the same Wi-Fi/LAN simply open Open WebUI in their browser.

1. Run **`start.bat`** on the NVIDIA PC — the launcher automatically detects and displays your LAN URL (e.g., `http://192.168.178.42:3000`).
2. **Allow port 3000 through Windows Firewall (one-time):**
   * **Automatic:** When the Windows Firewall prompt appears on first launch, keep **Private networks** checked and click **Allow access**.
   * **Manual** *(if no popup appears — run in an elevated PowerShell)*:
     ```powershell
     New-NetFirewallRule -DisplayName "Open WebUI (LAN)" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -Profile Private
     ```
   * Make sure your Wi-Fi/Ethernet network profile is set to **Private** under *Windows Settings → Network & internet*.
3. Open the displayed URL (`http://<PC-IP>:3000`) on your tablet, phone, or laptop.

### LAN Tips
* **Static Local IP:** Configure a DHCP reservation in your router for the NVIDIA PC so bookmarks on other devices stay valid.
* **Without Firewall / Admin Rights:** Alternatively, install a free mesh VPN like **Tailscale** on your PC and client devices.
* **Security:** Strata remains bound strictly to `127.0.0.1:8080` and is not directly reachable from the network.
* **HTTP Note:** Chat, image uploads, and PDF knowledge bases work over `http://`. Browser microphone voice input on remote devices typically requires `https://`.

---

## Configuration (`config.env`)

`install.bat` generates a central `config.env` in the target folder. Data, cache, and temp paths are always resolved dynamically relative to the folder by `start.bat`.

```env
STRATA_FAMILY=qwen4-35b-a3b
STRATA_MODEL=Compact
STRATA_CONTEXT=65536
STRATA_PORT=8080
STRATA_API_KEY=none
OPENAI_API_BASE_URL=http://127.0.0.1:8080/v1
OPENAI_API_KEY=sk-local
ENABLE_OLLAMA_API=False
WEBUI_AUTH=False
PORT=3000
HOST=0.0.0.0
```

* **Enable Login / Multi-User Mode:** Set `WEBUI_AUTH=True` in `config.env` and restart.
  * *Note:* When switching back from `True` to `False`, delete or rename `data\open-webui\webui.db` once, as `WEBUI_AUTH=False` only takes effect on a fresh database with no existing user accounts.
* **Direct API Access for External Apps:** Local tools (IDE plugins, scripts, etc.) can call Strata directly at `http://127.0.0.1:8080/v1` (OpenAI API) or `http://127.0.0.1:8080/v1/messages` (Anthropic API) using `STRATA_API_KEY`, even when Open WebUI is not running.

---

## Upgrading, Moving & Tips

### Upgrading Strata, Models, or Open WebUI (Preserving Chats & Settings)
All chats, RAG knowledge bases, and presets live in `data\open-webui\` and are **100% independent** of Strata and the active model.

To upgrade an existing portable folder, copy the latest `install.bat` and `start.bat` into your folder, stop `start.bat`, and run **`install.bat`** on the same folder. It automatically detects the existing installation and offers three upgrade modes *(also scriptable via CLI flags)*:

1. **Full Upgrade (`--update-strata`)**: Backs up `strata` → `strata_backup`, downloads the latest Strata, installs the recommended model for your hardware, backs up `data\open-webui\webui.db` → `data\backups\webui-YYYYMMDD-HHMMSS.db`, upgrades Open WebUI, and updates **only** `STRATA_FAMILY`, `STRATA_MODEL`, and `STRATA_CONTEXT` in `config.env` *(keeping `WEBUI_AUTH`, `PORT`, `HOST`, and API keys untouched)*.
2. **Switch / Update Model Only (`--update-model`)**: Keeps your existing Strata & Open WebUI, installs the recommended model, and updates the `STRATA_*` entries in `config.env`.
3. **Update Open WebUI Only (`--update-webui`)**: Backs up `webui.db` and upgrades Open WebUI in ~1 minute without touching Strata or models.

* **Reclaiming Disk Space:** After a Full Upgrade, verify that `start.bat` runs cleanly, then delete `strata_backup` (and any old `models--*` folders inside `cache\huggingface\hub`).
* **Seamless Model Continuity in Open WebUI:** Past chats remain readable after any model change — simply pick the new model in the top dropdown to continue a conversation. For zero-friction upgrades across future models, create a single custom alias under *Workspace → Models* (e.g., `Local AI`) with your system prompt and RAG collections, and just point it to the new base model after an upgrade.

### Moving & Uninstalling
* **Moving the Folder:** You can move the entire folder to any other drive or path at any time. `start.bat` detects the move automatically and updates `open-webui-venv\pyvenv.cfg` to match the new location.
* **Uninstall:** Simply delete the folder — no global Python packages, Docker images, or caches are left behind.
* **Faster Responses in Open WebUI:** Under *Admin Panel → Settings → Interface*, you can disable automatic generation of chat titles, tags, and follow-up suggestions to eliminate brief pauses between replies.
* **Built-in Strata UI (`http://localhost:8080`):** Works out-of-the-box without a key when `STRATA_API_KEY=none` (default, localhost-only). If you set a custom `STRATA_API_KEY` in `config.env`, enter that same key under *About → Settings*.

---

## Repository Structure

```text
localai/
├── install.bat                      # Portable 6-step Windows installer & 3-mode upgrader
├── launcher.bat                     # Windowless 1-click launcher for the Control Center WebUI
├── start.bat                        # Classic CLI launcher for Strata + Open WebUI
├── launcher/
│   ├── server.py                    # Zero-dependency Python stdlib backend & process manager
│   └── index.html                   # 100% offline dark-mode Control Center UI
├── apps.example.json                # Extensible app registry templates (DocScan, PicScan)
├── README.md                        # Documentation
├── projektkontext_f_r_antigravity.md # Technical project context & architecture notes
└── .gitattributes                   # Enforces CRLF line endings for Windows batch files
```
