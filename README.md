# LocalAI – Portable Local AI Suite for Windows (llama.cpp + Open WebUI)

A **100% portable, ready-to-use local AI package** for Windows 10/11 (64-bit) — **no Docker**, **no pre-installed Python**, **no CUDA Toolkit**, and **no Git** required.

All downloads, `llama.cpp` Windows CUDA binaries + runtime DLLs, Python 3.12 runtimes, GGUF models + Vision projectors (`mmproj`), caches (`llama-cpp`, `uv`, `pip`, `huggingface`, `torch`, `sentence-transformers`, `tiktoken`), temporary files (`tmp`), and the Open WebUI database (`data\open-webui`) stay strictly inside your chosen target folder. You can move the entire folder to another drive at any time, or uninstall cleanly by simply deleting the folder.

---

## Architecture & Components

| Component | Address / Port | Purpose |
| :--- | :--- | :--- |
| **LocalAI Control Center** | `http://127.0.0.1:8888` *(local only)* | Zero-dependency WebUI launcher (`launcher.bat`) to start/stop/configure `llama.cpp`, Open WebUI, and custom apps with hidden terminals, quick model switching, live logs, hardware telemetry, and TTFT/tok/s speed tests. |
| **[llama.cpp](https://github.com/ggml-org/llama.cpp)** | `http://127.0.0.1:8080` *(local only)* | Official Windows x64 CUDA 12.4 `llama-server.exe` with OpenAI-compatible API (`/v1`), native Vision (`mmproj`), Flash Attention, Jinja templates, and built-in web UI. |
| **[Open WebUI](https://github.com/open-webui/open-webui)** | `http://0.0.0.0:3000` *(local & LAN)* | Modern chat web UI with RAG/knowledge bases, image uploads, presets, and access from tablets, phones, or laptops on your local network. |
| **[uv](https://github.com/astral-sh/uv)** | `bin\uv.exe` *(auto-downloaded)* | Portable Python 3.12 manager powering the isolated, relocatable Open WebUI virtual environment (`open-webui-venv`). |

---

## System Requirements

* **OS:** Windows 10 (version 1803 or newer) or Windows 11 (64-bit)
* **GPU:** NVIDIA GPU with at least **6 GB VRAM** and up-to-date drivers (CUDA 12.4 runtime DLLs are bundled automatically)
* **RAM:** At least **16 GB system RAM** (32 GB+ recommended for 35B MoE models)
* **Disk Space:** 16–45 GB free on the target drive (depending on the chosen model)
* **Internet Connection:** Required once for initial setup (100% offline afterwards)
* **Visual C++ Redistributable (x64):** Automatically installed by `install.bat` if missing (via `winget`, with a direct Microsoft download fallback).

---

## Model Selection (Including Gemma 4 12B)

`install.bat` detects your NVIDIA GPU VRAM (picking the highest-VRAM GPU on multi-GPU systems) and system RAM, recommends the best fit, and lets you choose from four Vision-enabled GGUF presets *(all downloaded with their matching `mmproj` vision projector into `cache\llama-cpp\`)*:

| Option | Model | Hugging Face Repo (`-hf`) | Size | Recommended Hardware | Default Context |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`[1]`** | **Gemma 4 12B (`UD-Q4_K_XL`)** | `unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL` | ~9 GB | **8–12 GB VRAM**, 16+ GB RAM | 16K–64K |
| **`[2]`** | **Gemma 4 12B (`Q8_0`)** | `unsloth/gemma-4-12b-it-GGUF:Q8_0` | ~14 GB | **16+ GB VRAM**, 32+ GB RAM | 32K–64K |
| **`[3]`** | **Qwen4-35B-A3B MoE (`UD-Q4_K_XL`)** | `unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL` | ~36 GB | **24+ GB VRAM**, 32+ GB RAM | 64K–128K |
| **`[4]`** | **Qwen4-35B-A3B MoE (`UD-IQ3_XXS`)** | `unsloth/Qwen4-35B-A3B-GGUF:UD-IQ3_XXS` | ~26 GB | **12+ GB VRAM**, 32+ GB RAM | 32K–64K |

You can also switch between these models anytime directly in the **LocalAI Control Center** (`Quick Model Switch`) or edit `LLAMA_HF_REPO` in `config.env` to use any GGUF repository on Hugging Face.

---

## Installation

1. Download this repository (from the `llama-cpp` branch: **Code → Download ZIP**) and **extract it completely** to any folder (e.g., `D:\LocalAI`) — do not run directly from the ZIP preview.
2. Double-click **`install.bat`** *(or pass CLI arguments: `install.bat "D:\LocalAI"`).*
   * If Windows SmartScreen appears, click **More info → Run anyway**.
3. Press `[Enter]` to accept the default target folder, or enter a custom path.
4. Pick your preferred model (`[1]`–`[4]`, or press `[Enter]` for the hardware recommendation).
5. The installer automatically performs 6 steps:
   1. Creates the portable directory layout and downloads `bin\uv.exe`
   2. Checks NVIDIA GPU and driver version
   3. Reads system RAM and lets you select a model (including **Gemma 4 12B**)
   4. Checks free disk space and installs Visual C++ Redistributable (x64) if needed
   5. Downloads the latest official `ggml-org/llama.cpp` Windows x64 CUDA 12.4 binaries + CUDA DLLs into `llama-cpp\` and pre-downloads + verifies your chosen GGUF model & Vision `mmproj` in `cache\llama-cpp\`
   6. Creates an isolated, relocatable Python 3.12 environment (`open-webui-venv`), installs Open WebUI, and writes `config.env`

---

## Starting & Stopping

### Option A: LocalAI Control Center WebUI (Recommended — Hidden Terminals)
Double-click **`launcher.bat`** to open the built-in Control Center at **`http://localhost:8888`** with **zero visible terminal windows**:

* **Start / Stop / Configure** `llama.cpp`, Open WebUI, and your own apps with one click.
* **Quick Model Switch:** Switch between **Gemma 4 12B** (`UD-Q4_K_XL` / `Q8_0`) and **Qwen4-35B-A3B** (`UD-Q4_K_XL` / `UD-IQ3_XXS`) and restart `llama.cpp` directly from the UI.
* **Live Status & Telemetry:** GPU VRAM, utilization, temperature, system RAM, loaded & cached GGUF models, and direct links to every Web UI (including your LAN URL).
* **Performance Metrics:** Built-in 1-click **Speed Test** measuring exact **Time-to-First-Token (TTFT)**, **decode tokens/sec**, and **prompt tokens/sec**, plus benchmark history.
* **Extensible Custom Apps (`apps.json`):** Pre-configured templates for **DocScan** and **PicScan** — add, edit, start, stop, view logs, and open the Web UI of any local app right from the dashboard.
* **Live In-Browser Logs:** Inspect stdout/stderr of any hidden service directly in the **Live Logs** tab.
* **Clean Shutdown:** Click **Shut Down** in the header to stop all managed services and close the Control Center.

### Option B: Classic Console Launcher (`start.bat`)
1. Double-click **`start.bat`** inside the installation folder.
2. `llama-server.exe` starts minimized on `127.0.0.1:8080` and loads your model into VRAM/RAM.
3. Once `/health` responds, Open WebUI starts on `0.0.0.0:3000` and automatically opens **`http://localhost:3000`**.
4. **Stopping:** Press **`Ctrl+C`** in the main console window *(answering `Y` or `N` to the Windows batch prompt both trigger clean shutdown of `llama-server.exe` and `tmp\open-webui-*` cleanup)*.

---

## Local Network Access (Tablet, Phone, Laptop)

1. Start Open WebUI via `launcher.bat` or `start.bat` — your local LAN URL (e.g., `http://192.168.178.42:3000`) is displayed automatically.
2. **Allow port 3000 through Windows Firewall (one-time):**
   * Click **Allow access** (Private networks) on the Windows Firewall prompt, or run in an elevated PowerShell:
     ```powershell
     New-NetFirewallRule -DisplayName "Open WebUI (LAN)" -Direction Inbound -Protocol TCP -LocalPort 3000 -Action Allow -Profile Private
     ```
3. Open `http://<PC-IP>:3000` on your tablet, phone, or laptop. `llama-server.exe` remains bound strictly to `127.0.0.1:8080`.

---

## Configuration (`config.env`)

```env
LLAMA_MODEL_NAME=Gemma 4 12B (UD-Q4_K_XL)
LLAMA_HF_REPO=unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL
LLAMA_CTX=32768
LLAMA_GPU_LAYERS=99
LLAMA_PORT=8080
LLAMA_API_KEY=none
LLAMA_EXTRA_ARGS=
OPENAI_API_BASE_URL=http://127.0.0.1:8080/v1
OPENAI_API_KEY=sk-local
ENABLE_OLLAMA_API=False
WEBUI_AUTH=False
PORT=3000
HOST=0.0.0.0
```

* **Optional KV-Cache Quantization:** Add `-ctk q8_0 -ctv q8_0` to `LLAMA_EXTRA_ARGS` to cut KV-cache VRAM usage in half for long contexts.
* **Direct API Access:** Local apps (DocScan, PicScan, IDE plugins) can call `http://127.0.0.1:8080/v1` directly (OpenAI-compatible, Vision supported via `mmproj`, no API key required while `LLAMA_API_KEY=none`).
* **Built-in llama.cpp Web UI:** Available directly at `http://localhost:8080` whenever `llama.cpp` is running.

---

## Upgrading, Moving & Uninstalling

* **Upgrading (`install.bat`):** Run `install.bat` on an existing folder to choose between **`[1]` Full Upgrade** (`--update-llama`, backs up `llama-cpp` → `llama-cpp_backup` and `webui.db` → `data\backups\`), **`[2]` Switch / Download Model Only** (`--update-model`), or **`[3]` Update Open WebUI Only** (`--update-webui`). All chats (`data\open-webui\`), cached models (`cache\llama-cpp\`), and custom `config.env` settings are preserved.
* **Moving the Folder:** Move the entire folder to any drive or path at any time — `start.bat` and `launcher/server.py` automatically update `open-webui-venv\pyvenv.cfg` and all cache paths dynamically.
* **Uninstall:** Delete the folder — nothing is left behind on the system.

---

## Repository Structure

```text
localai/
├── install.bat                      # Portable 6-step Windows installer & 3-mode upgrader (llama.cpp + Open WebUI)
├── launcher.bat                     # Windowless 1-click launcher for the Control Center WebUI
├── start.bat                        # Classic CLI launcher for llama.cpp + Open WebUI
├── launcher/
│   ├── server.py                    # Zero-dependency Python stdlib backend & hidden process manager
│   └── index.html                   # 100% offline dark-mode Control Center UI
├── apps.example.json                # Extensible app registry templates (DocScan, PicScan)
├── README.md                        # Documentation
├── projektkontext_f_r_antigravity.md # Technical project context & architecture notes
└── .gitattributes                   # Enforces CRLF line endings for Windows batch files
```
