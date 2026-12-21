#!/usr/bin/env python3
"""LocalAI Portable Control Center (llama.cpp + Open WebUI) - Zero-dependency WebUI.

Runs on the portable Python 3.12 runtime (stdlib only) to start, stop, monitor,
benchmark, and configure llama.cpp, Open WebUI, and extensible user apps (e.g.
DocScan, PicScan) with hidden console windows and live in-browser log streaming.
"""

from __future__ import annotations

import collections
import ctypes
import http.server
import json
import os
import re
import shlex
import shutil
import signal
import socket
import subprocess
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any

APP_DIR = Path(__file__).resolve().parent.parent
LAUNCHER_DIR = Path(__file__).resolve().parent
CONFIG_PATH = APP_DIR / "config.env"
APPS_PATH = APP_DIR / "apps.json"
APPS_EXAMPLE_PATH = APP_DIR / "apps.example.json"
INDEX_HTML_PATH = LAUNCHER_DIR / "index.html"

CREATE_NO_WINDOW = getattr(subprocess, "CREATE_NO_WINDOW", 0x08000000)

MODEL_PRESETS: list[dict[str, Any]] = [
    {
        "id": "gemma4-12b-q4",
        "name": "Gemma 4 12B (UD-Q4_K_XL)",
        "hf_repo": "unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL",
        "default_ctx": 32768,
        "vram_hint": "8-12 GB VRAM",
        "vision": True,
    },
    {
        "id": "gemma4-12b-q8",
        "name": "Gemma 4 12B (Q8_0)",
        "hf_repo": "unsloth/gemma-4-12b-it-GGUF:Q8_0",
        "default_ctx": 32768,
        "vram_hint": "16+ GB VRAM",
        "vision": True,
    },
    {
        "id": "qwen4-35b-q4",
        "name": "Qwen4-35B-A3B (UD-Q4_K_XL)",
        "hf_repo": "unsloth/Qwen4-35B-A3B-GGUF:UD-Q4_K_XL",
        "default_ctx": 65536,
        "vram_hint": "24+ GB VRAM / 32+ GB RAM",
        "vision": True,
    },
    {
        "id": "qwen4-35b-iq3",
        "name": "Qwen4-35B-A3B (UD-IQ3_XXS)",
        "hf_repo": "unsloth/Qwen4-35B-A3B-GGUF:UD-IQ3_XXS",
        "default_ctx": 32768,
        "vram_hint": "12+ GB VRAM / 32 GB RAM",
        "vision": True,
    },
]

DEFAULT_CONFIG: dict[str, str] = {
    "LLAMA_MODEL_NAME": "Gemma 4 12B (UD-Q4_K_XL)",
    "LLAMA_HF_REPO": "unsloth/gemma-4-12b-it-GGUF:UD-Q4_K_XL",
    "LLAMA_CTX": "32768",
    "LLAMA_GPU_LAYERS": "99",
    "LLAMA_PORT": "8080",
    "LLAMA_API_KEY": "none",
    "LLAMA_EXTRA_ARGS": "",
    "OPENAI_API_BASE_URL": "http://127.0.0.1:8080/v1",
    "OPENAI_API_KEY": "sk-local",
    "ENABLE_OLLAMA_API": "False",
    "WEBUI_AUTH": "False",
    "PORT": "3000",
    "HOST": "0.0.0.0",
    "LAUNCHER_PORT": "8888",
    "LAUNCHER_HOST": "127.0.0.1",
}

DEFAULT_APPS: list[dict[str, Any]] = [
    {
        "id": "docscan",
        "name": "DocScan",
        "description": "Local OCR & LLM document auto-filing",
        "icon": "doc",
        "cwd": str(APP_DIR.parent / "docscan"),
        "command": "start.bat",
        "url": "http://localhost:8000",
        "health_url": "http://127.0.0.1:8000/",
        "requires_llm": True,
        "auto_start": False,
        "enabled": True,
        "env": {},
    },
    {
        "id": "picscan",
        "name": "PicScan",
        "description": "Local AI image organizer & vision tagger",
        "icon": "image",
        "cwd": str(APP_DIR.parent / "picscan"),
        "command": "start.bat",
        "url": "http://localhost:8001",
        "health_url": "http://127.0.0.1:8001/",
        "requires_llm": True,
        "auto_start": False,
        "enabled": True,
        "env": {},
    },
]


# ---------------------------------------------------------------------------
# Portable Environment & Config Helpers
# ---------------------------------------------------------------------------

def load_config() -> dict[str, str]:
    cfg = dict(DEFAULT_CONFIG)
    if CONFIG_PATH.is_file():
        for raw in CONFIG_PATH.read_text(encoding="utf-8", errors="replace").splitlines():
            line = raw.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            k = k.strip()
            v = v.strip()
            if k:
                cfg[k] = v
    return cfg


def save_config(updates: dict[str, Any]) -> dict[str, str]:
    allowed = set(DEFAULT_CONFIG.keys())
    clean: dict[str, str] = {}
    for k, v in updates.items():
        if k in allowed and v is not None:
            clean[k] = str(v).strip()

    if "LLAMA_PORT" in clean and "OPENAI_API_BASE_URL" not in clean:
        clean["OPENAI_API_BASE_URL"] = f"http://127.0.0.1:{clean['LLAMA_PORT']}/v1"
    if "LLAMA_API_KEY" in clean and "OPENAI_API_KEY" not in clean:
        key_val = clean["LLAMA_API_KEY"]
        clean["OPENAI_API_KEY"] = "sk-local" if (not key_val or key_val.lower() == "none") else key_val

    lines: list[str] = []
    if CONFIG_PATH.is_file():
        lines = CONFIG_PATH.read_text(encoding="utf-8", errors="replace").splitlines()
    else:
        lines = [
            "# Lokales KI-Paket (llama.cpp + Open WebUI) - Zentrale Konfiguration",
            "# Hinweis: Daten-, Cache- und Temp-Pfade werden beim Start automatisch relativ zum Ordner gesetzt.",
        ]

    seen: set[str] = set()
    out: list[str] = []
    for line in lines:
        stripped = line.strip()
        if stripped and not stripped.startswith("#") and "=" in stripped:
            k = stripped.split("=", 1)[0].strip()
            if k in clean:
                out.append(f"{k}={clean[k]}")
                seen.add(k)
                continue
        out.append(line)

    for k, v in clean.items():
        if k not in seen:
            out.append(f"{k}={v}")

    CONFIG_PATH.write_text("\r\n".join(out) + "\r\n", encoding="utf-8")
    return load_config()


def build_portable_env(cfg: dict[str, str], extra: dict[str, str] | None = None) -> dict[str, str]:
    env = os.environ.copy()
    for sub in (
        "data/open-webui",
        "cache/llama-cpp",
        "cache/huggingface",
        "cache/uv-python",
        "cache/uv-cache",
        "cache/uv-tools",
        "cache/pip",
        "cache/torch",
        "cache/sentence-transformers",
        "cache/tiktoken",
        "tmp",
    ):
        (APP_DIR / sub).mkdir(parents=True, exist_ok=True)

    llama_port = cfg.get("LLAMA_PORT", "8080")
    env.update(cfg)
    # llama-server reads LLAMA_API_KEY directly from the environment; remove it when disabled ("none" / empty)
    if not str(env.get("LLAMA_API_KEY", "")).strip() or str(env.get("LLAMA_API_KEY", "")).strip().lower() == "none":
        env.pop("LLAMA_API_KEY", None)
    env.update(
        {
            "APP_DIR": str(APP_DIR),
            "LLAMA_CACHE": str(APP_DIR / "cache" / "llama-cpp"),
            "DATA_DIR": str(APP_DIR / "data" / "open-webui"),
            "HF_HOME": str(APP_DIR / "cache" / "huggingface"),
            "HUGGINGFACE_HUB_CACHE": str(APP_DIR / "cache" / "huggingface" / "hub"),
            "UV_PYTHON_INSTALL_DIR": str(APP_DIR / "cache" / "uv-python"),
            "UV_CACHE_DIR": str(APP_DIR / "cache" / "uv-cache"),
            "UV_TOOL_DIR": str(APP_DIR / "cache" / "uv-tools"),
            "PIP_CACHE_DIR": str(APP_DIR / "cache" / "pip"),
            "XDG_CACHE_HOME": str(APP_DIR / "cache"),
            "TORCH_HOME": str(APP_DIR / "cache" / "torch"),
            "SENTENCE_TRANSFORMERS_HOME": str(APP_DIR / "cache" / "sentence-transformers"),
            "TIKTOKEN_CACHE_DIR": str(APP_DIR / "cache" / "tiktoken"),
            "TMPDIR": str(APP_DIR / "tmp"),
            "TEMP": str(APP_DIR / "tmp"),
            "TMP": str(APP_DIR / "tmp"),
            "LLM_API_BASE_URL": f"http://127.0.0.1:{llama_port}/v1",
            "OPENAI_API_BASE_URL": f"http://127.0.0.1:{llama_port}/v1",
            "PYTHONUNBUFFERED": "1",
        }
    )
    if extra:
        for k, v in extra.items():
            if k:
                env[str(k)] = str(v)
    return env


def repair_pyvenv_if_moved() -> bool:
    cfg_file = APP_DIR / "open-webui-venv" / "pyvenv.cfg"
    if not cfg_file.is_file():
        return False
    lines = cfg_file.read_text(encoding="utf-8", errors="replace").splitlines()
    for line in lines:
        if re.match(r"^\s*home\s*=", line):
            cur_home = line.split("=", 1)[1].strip()
            if (Path(cur_home) / "python.exe").is_file():
                return False
            uv_py = APP_DIR / "cache" / "uv-python"
            if uv_py.is_dir():
                for py in uv_py.glob("*/python.exe"):
                    new_home = str(py.parent)
                    updated = [
                        f"home = {new_home}" if re.match(r"^\s*home\s*=", l) else l
                        for l in lines
                    ]
                    cfg_file.write_text("\r\n".join(updated) + "\r\n", encoding="utf-8")
                    return True
    return False


def cleanup_open_webui_tmp() -> None:
    tmp_dir = APP_DIR / "tmp"
    if not tmp_dir.is_dir():
        return
    for entry in tmp_dir.glob("open-webui-*"):
        if entry.is_dir():
            shutil.rmtree(entry, ignore_errors=True)


# ---------------------------------------------------------------------------
# Apps Registry (apps.json)
# ---------------------------------------------------------------------------

def load_apps() -> list[dict[str, Any]]:
    if not APPS_PATH.is_file():
        if APPS_EXAMPLE_PATH.is_file():
            try:
                data = json.loads(APPS_EXAMPLE_PATH.read_text(encoding="utf-8"))
                if isinstance(data, list):
                    save_apps(data)
                    return data
            except Exception:
                pass
        save_apps(DEFAULT_APPS)
        return [dict(a) for a in DEFAULT_APPS]
    try:
        data = json.loads(APPS_PATH.read_text(encoding="utf-8"))
        if isinstance(data, list):
            return data
    except Exception:
        pass
    return []


def save_apps(apps: list[dict[str, Any]]) -> list[dict[str, Any]]:
    APPS_PATH.write_text(json.dumps(apps, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return apps


def slugify_app_id(raw: str) -> str:
    slug = re.sub(r"[^a-z0-9_-]+", "-", raw.strip().lower()).strip("-")
    if not slug or slug in ("llama", "open-webui", "launcher"):
        slug = f"app-{int(time.time())}"
    return slug[:32]


def parse_int_port(val: Any) -> int | None:
    if val is None:
        return None
    s = str(val).strip()
    if not s.isdigit():
        return None
    p = int(s)
    return p if 1 <= p <= 65535 else None


def extract_port_from_url(url: str) -> int | None:
    raw = str(url or "").strip()
    if not raw:
        return None
    if "://" not in raw:
        raw = "http://" + raw
    try:
        parsed = urllib.parse.urlparse(raw)
        if parsed.port is not None:
            return parsed.port
        if parsed.hostname:
            if parsed.scheme == "http":
                return 80
            if parsed.scheme == "https":
                return 443
    except ValueError:
        return None
    return None


def get_app_port(app: dict[str, Any]) -> int | None:
    for key in ("url", "health_url"):
        p = extract_port_from_url(str(app.get(key) or ""))
        if p is not None:
            return p
    env = app.get("env")
    if isinstance(env, dict):
        for ek in ("PORT", "APP_PORT", "SERVER_PORT"):
            p = parse_int_port(env.get(ek))
            if p is not None:
                return p
    return None


def detect_port_conflicts(cfg: dict[str, str], apps: list[dict[str, Any]]) -> dict[str, Any]:
    entries: list[dict[str, Any]] = []
    ports_by_id: dict[str, int | None] = {}

    core_defs = [
        ("llama", "llama.cpp", parse_int_port(cfg.get("LLAMA_PORT", "8080"))),
        ("open-webui", "Open WebUI", parse_int_port(cfg.get("PORT", "3000"))),
        ("launcher", "Control Center", parse_int_port(os.environ.get("LAUNCHER_PORT") or cfg.get("LAUNCHER_PORT", "8888"))),
    ]
    for cid, cname, cport in core_defs:
        ports_by_id[cid] = cport
        if cport is not None:
            entries.append({"id": cid, "name": cname, "kind": "core", "port": cport})

    for app in apps:
        aid = str(app.get("id") or "").strip()
        if not aid or not app.get("enabled", True):
            continue
        aport = get_app_port(app)
        ports_by_id[aid] = aport
        if aport is not None:
            entries.append({"id": aid, "name": str(app.get("name") or aid), "kind": "app", "port": aport})

    grouped: dict[int, list[dict[str, Any]]] = {}
    for item in entries:
        grouped.setdefault(item["port"], []).append(item)

    conflicts: list[dict[str, Any]] = []
    by_id: dict[str, dict[str, Any]] = {}
    for port in sorted(grouped.keys()):
        group = grouped[port]
        if len(group) > 1:
            conflicts.append(
                {
                    "port": port,
                    "services": [{"id": g["id"], "name": g["name"], "kind": g["kind"]} for g in group],
                }
            )
            for g in group:
                others = [o["name"] for o in group if o["id"] != g["id"]]
                by_id[g["id"]] = {
                    "port": port,
                    "others": others,
                    "other_ids": [o["id"] for o in group if o["id"] != g["id"]],
                }

    return {"conflicts": conflicts, "by_id": by_id, "ports_by_id": ports_by_id}


# ---------------------------------------------------------------------------
# System & Hardware Telemetry
# ---------------------------------------------------------------------------

def get_lan_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.settimeout(0.5)
            s.connect(("8.8.8.8", 80))
            ip = s.getsockname()[0]
            if ip and not ip.startswith("127.") and not ip.startswith("169.254."):
                return ip
    except Exception:
        pass
    return ""


def get_ram_info() -> dict[str, Any]:
    if os.name == "nt":
        class MEMORYSTATUSEX(ctypes.Structure):
            _fields_ = [
                ("dwLength", ctypes.c_ulong),
                ("dwMemoryLoad", ctypes.c_ulong),
                ("ullTotalPhys", ctypes.c_ulonglong),
                ("ullAvailPhys", ctypes.c_ulonglong),
                ("ullTotalPageFile", ctypes.c_ulonglong),
                ("ullAvailPageFile", ctypes.c_ulonglong),
                ("ullTotalVirtual", ctypes.c_ulonglong),
                ("ullAvailVirtual", ctypes.c_ulonglong),
                ("ullAvailExtendedVirtual", ctypes.c_ulonglong),
            ]
        stat = MEMORYSTATUSEX()
        stat.dwLength = ctypes.sizeof(MEMORYSTATUSEX)
        if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(stat)):
            total_gb = round(stat.ullTotalPhys / (1024 ** 3), 1)
            used_gb = round((stat.ullTotalPhys - stat.ullAvailPhys) / (1024 ** 3), 1)
            return {
                "total_gb": total_gb,
                "used_gb": used_gb,
                "percent": stat.dwMemoryLoad,
            }
    return {"total_gb": 0, "used_gb": 0, "percent": 0}


_gpu_cache: dict[str, Any] = {"ts": 0.0, "data": None}


def get_gpu_info() -> dict[str, Any] | None:
    now = time.time()
    if now - _gpu_cache["ts"] < 3.0:
        return _gpu_cache["data"]
    result = None
    try:
        out = subprocess.check_output(
            [
                "nvidia-smi",
                "--query-gpu=name,memory.used,memory.total,utilization.gpu,temperature.gpu,driver_version",
                "--format=csv,noheader,nounits",
            ],
            stderr=subprocess.DEVNULL,
            creationflags=CREATE_NO_WINDOW if os.name == "nt" else 0,
            timeout=3,
            text=True,
        )
        best = None
        for line in out.strip().splitlines():
            parts = [p.strip() for p in line.split(",")]
            if len(parts) >= 6:
                try:
                    vram_used = int(float(parts[1]))
                    vram_total = int(float(parts[2]))
                    util = int(float(parts[3])) if parts[3].replace(".", "", 1).isdigit() else 0
                    temp = int(float(parts[4])) if parts[4].replace(".", "", 1).isdigit() else 0
                except ValueError:
                    continue
                item = {
                    "name": parts[0],
                    "vram_used_mb": vram_used,
                    "vram_total_mb": vram_total,
                    "vram_percent": round((vram_used / vram_total) * 100, 1) if vram_total else 0,
                    "utilization": util,
                    "temp_c": temp,
                    "driver": parts[5],
                }
                if best is None or item["vram_total_mb"] > best["vram_total_mb"]:
                    best = item
        result = best
    except Exception:
        result = None
    _gpu_cache["ts"] = now
    _gpu_cache["data"] = result
    return result


def http_probe(url: str, timeout: float = 1.2) -> bool:
    if not url:
        return False
    try:
        req = urllib.request.Request(url, method="GET")
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return 200 <= resp.status < 500
    except urllib.error.HTTPError as exc:
        return exc.code < 500
    except Exception:
        return False


def fetch_llama_models(cfg: dict[str, str]) -> dict[str, Any]:
    port = cfg.get("LLAMA_PORT", "8080")
    api_key = cfg.get("LLAMA_API_KEY", "").strip()
    use_key = bool(api_key and api_key.lower() != "none")
    live_models: list[str] = []
    try:
        req = urllib.request.Request(
            f"http://127.0.0.1:{port}/v1/models",
            headers={"Authorization": f"Bearer {api_key}"} if use_key else {},
        )
        with urllib.request.urlopen(req, timeout=1.5) as resp:
            payload = json.loads(resp.read().decode("utf-8", errors="replace"))
            for item in payload.get("data", []):
                mid = item.get("id")
                if mid:
                    live_models.append(mid)
    except Exception:
        pass

    # Discover cached .gguf files inside cache\llama-cpp
    cached_files: list[dict[str, Any]] = []
    cache_dir = APP_DIR / "cache" / "llama-cpp"
    if cache_dir.is_dir():
        for gf in sorted(cache_dir.glob("*.gguf")):
            if "mmproj" in gf.name.lower():
                continue
            cached_files.append(
                {
                    "name": gf.name,
                    "size_gb": round(gf.stat().st_size / (1024 ** 3), 2),
                }
            )

    return {
        "configured": {
            "name": cfg.get("LLAMA_MODEL_NAME", ""),
            "hf_repo": cfg.get("LLAMA_HF_REPO", ""),
            "context": cfg.get("LLAMA_CTX", ""),
            "gpu_layers": cfg.get("LLAMA_GPU_LAYERS", "99"),
        },
        "live": live_models,
        "cached_gguf": cached_files,
        "presets": MODEL_PRESETS,
    }


# ---------------------------------------------------------------------------
# Managed Hidden Process Runner
# ---------------------------------------------------------------------------

class ManagedService:
    def __init__(self, service_id: str) -> None:
        self.service_id = service_id
        self.proc: subprocess.Popen[str] | None = None
        self.started_at: float | None = None
        self.logs: collections.deque[str] = collections.deque(maxlen=400)
        self.lock = threading.Lock()
        self.last_exit_code: int | None = None
        self.metrics: dict[str, Any] = {}

    def is_proc_alive(self) -> bool:
        return self.proc is not None and self.proc.poll() is None

    def append_log(self, line: str) -> None:
        ts = time.strftime("%H:%M:%S")
        clean = line.rstrip("\r\n")
        if not clean:
            return
        with self.lock:
            self.logs.append(f"[{ts}] {clean}")
        if self.service_id == "llama":
            self._parse_llama_metrics(clean)

    def _parse_llama_metrics(self, line: str) -> None:
        m = re.search(r"([0-9]+(?:\.[0-9]+)?)\s*(?:tokens per second|tok/s|tokens/s)", line, re.IGNORECASE)
        if m:
            val = float(m.group(1))
            if "prompt" in line.lower() or "prefill" in line.lower():
                self.metrics["last_log_prompt_tps"] = round(val, 1)
            else:
                self.metrics["last_log_decode_tps"] = round(val, 1)
            self.metrics["last_log_ts"] = time.strftime("%H:%M:%S")

    def start(self, cmd: list[str] | str, cwd: Path, env: dict[str, str], shell: bool = False) -> None:
        with self.lock:
            if self.is_proc_alive():
                return
            self.logs.clear()
            self.last_exit_code = None
            self.started_at = time.time()
            kwargs: dict[str, Any] = {
                "cwd": str(cwd),
                "env": env,
                "stdout": subprocess.PIPE,
                "stderr": subprocess.STDOUT,
                "stdin": subprocess.DEVNULL,
                "text": True,
                "encoding": "utf-8",
                "errors": "replace",
                "bufsize": 1,
                "shell": shell,
            }
            if os.name == "nt":
                kwargs["creationflags"] = CREATE_NO_WINDOW
            self.proc = subprocess.Popen(cmd, **kwargs)
            self.logs.append(f"[{time.strftime('%H:%M:%S')}] [launcher] Started PID {self.proc.pid} in {cwd}")

            t = threading.Thread(target=self._reader_loop, args=(self.proc,), daemon=True)
            t.start()

    def _reader_loop(self, proc: subprocess.Popen[str]) -> None:
        try:
            assert proc.stdout is not None
            for line in proc.stdout:
                self.append_log(line)
        except Exception as exc:
            self.append_log(f"[launcher] log reader ended: {exc}")
        finally:
            rc = proc.wait()
            with self.lock:
                self.last_exit_code = rc
                self.logs.append(f"[{time.strftime('%H:%M:%S')}] [launcher] Process exited with code {rc}")
                if self.service_id == "open-webui":
                    cleanup_open_webui_tmp()

    def stop(self) -> None:
        with self.lock:
            proc = self.proc
        if proc is None:
            return
        if proc.poll() is None:
            self.append_log(f"[launcher] Stopping PID {proc.pid}...")
            if os.name == "nt":
                try:
                    subprocess.run(
                        ["taskkill", "/pid", str(proc.pid), "/t", "/f"],
                        stdout=subprocess.DEVNULL,
                        stderr=subprocess.DEVNULL,
                        creationflags=CREATE_NO_WINDOW,
                        timeout=5,
                    )
                except Exception:
                    pass
            if proc.poll() is None:
                try:
                    proc.terminate()
                    proc.wait(timeout=3)
                except Exception:
                    try:
                        proc.kill()
                    except Exception:
                        pass
        with self.lock:
            self.proc = None
            self.started_at = None
        if self.service_id == "open-webui":
            cleanup_open_webui_tmp()

    def get_logs(self) -> list[str]:
        with self.lock:
            return list(self.logs)


class ProcessManager:
    def __init__(self) -> None:
        self.services: dict[str, ManagedService] = {
            "llama": ManagedService("llama"),
            "open-webui": ManagedService("open-webui"),
        }
        self.benchmarks: collections.deque[dict[str, Any]] = collections.deque(maxlen=10)
        self.lock = threading.Lock()

    def _get_or_create(self, sid: str) -> ManagedService:
        with self.lock:
            if sid not in self.services:
                self.services[sid] = ManagedService(sid)
            return self.services[sid]

    def start_llama(self) -> dict[str, Any]:
        cfg = load_config()
        port = cfg.get("LLAMA_PORT", "8080")
        if http_probe(f"http://127.0.0.1:{port}/health"):
            return {"ok": True, "message": f"llama.cpp server is already running on port {port}."}

        llama_dir = APP_DIR / "llama-cpp"
        llama_exe = llama_dir / "llama-server.exe"
        if not llama_exe.is_file():
            return {"ok": False, "error": f"llama.cpp not installed ({llama_exe} missing). Run install.bat first."}

        hf_repo = cfg.get("LLAMA_HF_REPO", "").strip()
        if not hf_repo:
            return {"ok": False, "error": "LLAMA_HF_REPO is not configured in config.env."}

        cmd = [
            str(llama_exe),
            "-hf",
            hf_repo,
            "--host",
            "127.0.0.1",
            "--port",
            port,
            "--ctx-size",
            cfg.get("LLAMA_CTX", "32768"),
            "-ngl",
            cfg.get("LLAMA_GPU_LAYERS", "99"),
            "--flash-attn",
            "on",
            "--jinja",
            "--metrics",
        ]
        api_key = cfg.get("LLAMA_API_KEY", "").strip()
        if api_key and api_key.lower() != "none":
            cmd += ["--api-key", api_key]

        extra_args = cfg.get("LLAMA_EXTRA_ARGS", "").strip()
        if extra_args:
            try:
                cmd += shlex.split(extra_args, posix=False)
            except ValueError:
                cmd += extra_args.split()

        env = build_portable_env(cfg)
        svc = self._get_or_create("llama")
        svc.start(cmd, cwd=llama_dir, env=env)
        return {"ok": True, "message": f"llama.cpp starting ({cfg.get('LLAMA_MODEL_NAME', hf_repo)}) in hidden background process."}

    def stop_llama(self) -> dict[str, Any]:
        self._get_or_create("llama").stop()
        return {"ok": True, "message": "llama.cpp server stopped."}

    def start_open_webui(self) -> dict[str, Any]:
        cfg = load_config()
        port = cfg.get("PORT", "3000")
        host = cfg.get("HOST", "0.0.0.0")
        if http_probe(f"http://127.0.0.1:{port}/"):
            return {"ok": True, "message": f"Open WebUI is already running on port {port}."}

        py_exe = APP_DIR / "open-webui-venv" / "Scripts" / "python.exe"
        if not py_exe.is_file():
            return {"ok": False, "error": f"Open WebUI venv not found ({py_exe} missing). Run install.bat first."}

        repair_pyvenv_if_moved()
        cleanup_open_webui_tmp()
        env = build_portable_env(cfg)
        svc = self._get_or_create("open-webui")
        svc.start(
            [
                str(py_exe),
                "-c",
                (
                    "import os, tempfile; _m = tempfile.mkdtemp; "
                    "tempfile.mkdtemp = lambda suffix=None, prefix=None, dir=None: "
                    "_m(suffix=suffix, prefix=prefix, dir=(os.environ.get('TMPDIR') or dir) "
                    "if (str(dir) in ('/tmp', '\\\\tmp') or (prefix and str(prefix).startswith('open-webui-'))) else dir); "
                    "from open_webui import app; app()"
                ),
                "serve",
                "--host",
                host,
                "--port",
                port,
            ],
            cwd=APP_DIR,
            env=env,
        )
        return {"ok": True, "message": f"Open WebUI starting on {host}:{port}."}

    def stop_open_webui(self) -> dict[str, Any]:
        self._get_or_create("open-webui").stop()
        return {"ok": True, "message": "Open WebUI stopped."}

    def start_app(self, app_id: str) -> dict[str, Any]:
        apps = load_apps()
        app = next((a for a in apps if a.get("id") == app_id), None)
        if not app:
            return {"ok": False, "error": f"App '{app_id}' not found."}

        cwd_str = str(app.get("cwd", "")).strip()
        cmd_str = str(app.get("command", "")).strip()
        if not cmd_str:
            return {"ok": False, "error": f"App '{app_id}' has no command configured."}

        cwd = Path(cwd_str) if cwd_str else APP_DIR
        if not cwd.is_absolute():
            cwd = (APP_DIR / cwd).resolve()
        if not cwd.is_dir():
            return {"ok": False, "error": f"Working directory not found: {cwd}"}

        cfg = load_config()

        # Check for active port conflicts before starting
        port_info = detect_port_conflicts(cfg, apps)
        conflict = port_info["by_id"].get(app_id)
        if conflict:
            active_peers: list[str] = []
            for peer_id, peer_name in zip(conflict["other_ids"], conflict["others"]):
                if peer_id == "launcher":
                    active_peers.append(peer_name)
                elif self._get_or_create(peer_id).is_proc_alive():
                    active_peers.append(peer_name)
            if active_peers:
                return {
                    "ok": False,
                    "error": (
                        f"Port {conflict['port']} is already in use by {', '.join(active_peers)}. "
                        f"Stop {', '.join(active_peers)} or change the port in Edit."
                    ),
                }

        if app.get("requires_llm") or app.get("requires_strata"):
            llama_port = cfg.get("LLAMA_PORT", "8080")
            if not http_probe(f"http://127.0.0.1:{llama_port}/health") and not self._get_or_create("llama").is_proc_alive():
                self.start_llama()

        extra_env = app.get("env") if isinstance(app.get("env"), dict) else {}
        env = build_portable_env(cfg, extra_env)
        svc = self._get_or_create(app_id)
        svc.start(["cmd.exe", "/c", cmd_str], cwd=cwd, env=env)
        return {"ok": True, "message": f"{app.get('name', app_id)} starting in hidden background process."}

    def stop_app(self, app_id: str) -> dict[str, Any]:
        self._get_or_create(app_id).stop()
        return {"ok": True, "message": f"{app_id} stopped."}

    def stop_all(self) -> dict[str, Any]:
        with self.lock:
            ids = list(self.services.keys())
        for sid in ids:
            self.services[sid].stop()
        return {"ok": True, "message": "All managed services stopped."}

    def run_benchmark(self, prompt: str = "Explain in two short sentences why local AI is useful.") -> dict[str, Any]:
        cfg = load_config()
        port = cfg.get("LLAMA_PORT", "8080")
        api_key = cfg.get("LLAMA_API_KEY", "").strip()
        models_info = fetch_llama_models(cfg)
        model_id = (
            models_info["live"][0]
            if models_info["live"]
            else cfg.get("LLAMA_MODEL_NAME", "local-model")
        )

        body = json.dumps(
            {
                "model": model_id,
                "messages": [{"role": "user", "content": prompt}],
                "max_tokens": 64,
                "temperature": 0.2,
                "stream": True,
                "stream_options": {"include_usage": True},
            }
        ).encode("utf-8")

        headers = {"Content-Type": "application/json"}
        if api_key and api_key.lower() != "none":
            headers["Authorization"] = f"Bearer {api_key}"
        req = urllib.request.Request(
            f"http://127.0.0.1:{port}/v1/chat/completions",
            data=body,
            headers=headers,
            method="POST",
        )

        t_start = time.perf_counter()
        t_first: float | None = None
        chunk_tokens = 0
        completion_tokens: int | None = None
        prompt_tokens: int | None = None
        prompt_tps: float | None = None
        decode_tps_server: float | None = None
        preview_parts: list[str] = []

        try:
            with urllib.request.urlopen(req, timeout=120) as resp:
                for raw_line in resp:
                    line = raw_line.decode("utf-8", errors="replace").strip()
                    if not line.startswith("data:"):
                        continue
                    data_str = line[5:].strip()
                    if data_str == "[DONE]":
                        break
                    try:
                        chunk = json.loads(data_str)
                    except json.JSONDecodeError:
                        continue

                    usage = chunk.get("usage")
                    if isinstance(usage, dict):
                        if usage.get("completion_tokens"):
                            completion_tokens = int(usage["completion_tokens"])
                        if usage.get("prompt_tokens"):
                            prompt_tokens = int(usage["prompt_tokens"])

                    timings = chunk.get("timings")
                    if isinstance(timings, dict):
                        if timings.get("prompt_per_second"):
                            prompt_tps = round(float(timings["prompt_per_second"]), 1)
                        if timings.get("predicted_per_second"):
                            decode_tps_server = round(float(timings["predicted_per_second"]), 1)

                    choices = chunk.get("choices") or []
                    if choices:
                        delta = choices[0].get("delta") or {}
                        text = delta.get("content") or delta.get("reasoning_content") or ""
                        if text:
                            if t_first is None:
                                t_first = time.perf_counter()
                            chunk_tokens += 1
                            if len(preview_parts) < 40:
                                preview_parts.append(text)
        except Exception as exc:
            return {"ok": False, "error": f"Benchmark failed (is llama.cpp ready on port {port}?): {exc}"}

        t_end = time.perf_counter()
        total_s = max(t_end - t_start, 0.001)
        ttft_s = (t_first - t_start) if t_first is not None else total_s
        gen_s = max(t_end - (t_first if t_first is not None else t_start), 0.001)
        tokens = completion_tokens if completion_tokens is not None else chunk_tokens
        decode_tps = decode_tps_server if decode_tps_server is not None else (
            round(max(tokens - 1, 1) / gen_s, 1) if tokens > 0 else 0.0
        )
        overall_tps = round(tokens / total_s, 1) if tokens > 0 else 0.0

        result = {
            "ok": True,
            "timestamp": time.strftime("%H:%M:%S"),
            "model": model_id,
            "ttft_ms": round(ttft_s * 1000, 1),
            "decode_tps": decode_tps,
            "overall_tps": overall_tps,
            "prompt_tps": prompt_tps,
            "tokens": tokens,
            "prompt_tokens": prompt_tokens,
            "total_ms": round(total_s * 1000, 1),
            "preview": "".join(preview_parts).strip()[:160],
        }
        self.benchmarks.appendleft(result)
        return result

    def _service_status(self, sid: str, health_url: str, ui_url: str, lan_url: str = "") -> dict[str, Any]:
        svc = self._get_or_create(sid)
        alive = svc.is_proc_alive()
        healthy = http_probe(health_url) if health_url else alive
        if healthy:
            state = "running" if alive else "external"
        elif alive:
            state = "starting"
        else:
            state = "stopped"
        uptime = int(time.time() - svc.started_at) if (alive and svc.started_at) else 0
        return {
            "id": sid,
            "state": state,
            "managed": alive,
            "pid": svc.proc.pid if (alive and svc.proc) else None,
            "uptime_sec": uptime,
            "last_exit_code": svc.last_exit_code,
            "url": ui_url,
            "lan_url": lan_url,
            "log_metrics": svc.metrics,
        }

    def get_full_status(self) -> dict[str, Any]:
        cfg = load_config()
        lan_ip = get_lan_ip()
        llama_port = cfg.get("LLAMA_PORT", "8080")
        webui_port = cfg.get("PORT", "3000")

        llama_st = self._service_status(
            "llama",
            f"http://127.0.0.1:{llama_port}/health",
            f"http://localhost:{llama_port}",
        )
        webui_st = self._service_status(
            "open-webui",
            f"http://127.0.0.1:{webui_port}/",
            f"http://localhost:{webui_port}",
            f"http://{lan_ip}:{webui_port}" if lan_ip else "",
        )

        apps = load_apps()
        port_info = detect_port_conflicts(cfg, apps)
        llama_st["port"] = port_info["ports_by_id"].get("llama")
        llama_st["port_conflict"] = port_info["by_id"].get("llama")
        webui_st["port"] = port_info["ports_by_id"].get("open-webui")
        webui_st["port_conflict"] = port_info["by_id"].get("open-webui")

        apps_status: list[dict[str, Any]] = []
        for app in apps:
            aid = app.get("id", "")
            if not aid:
                continue
            st = self._service_status(
                aid,
                str(app.get("health_url", "")).strip(),
                str(app.get("url", "")).strip(),
            )
            cwd_path = Path(str(app.get("cwd", "")))
            if not cwd_path.is_absolute():
                cwd_path = (APP_DIR / cwd_path).resolve()
            apps_status.append(
                {
                    **app,
                    **st,
                    "cwd_exists": cwd_path.is_dir(),
                    "port": port_info["ports_by_id"].get(aid),
                    "port_conflict": port_info["by_id"].get(aid),
                }
            )

        return {
            "app_dir": str(APP_DIR),
            "lan_ip": lan_ip,
            "system": {
                "ram": get_ram_info(),
                "gpu": get_gpu_info(),
            },
            "services": {
                "llama": llama_st,
                "open_webui": webui_st,
            },
            "models": fetch_llama_models(cfg),
            "benchmarks": list(self.benchmarks),
            "apps": apps_status,
            "port_conflicts": port_info["conflicts"],
            "config": cfg,
        }


PM = ProcessManager()
SERVER_REF: http.server.ThreadingHTTPServer | None = None


# ---------------------------------------------------------------------------
# HTTP Request Handler
# ---------------------------------------------------------------------------

class ControlCenterHandler(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, format: str, *args: Any) -> None:
        return

    def _send_json(self, payload: Any, status: int = 200) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def _read_json_body(self) -> dict[str, Any]:
        length = int(self.headers.get("Content-Length", "0") or "0")
        if length <= 0:
            return {}
        raw = self.rfile.read(length).decode("utf-8", errors="replace")
        try:
            data = json.loads(raw)
            return data if isinstance(data, dict) else {}
        except json.JSONDecodeError:
            return {}

    def do_GET(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path

        if path in ("/", "/index.html"):
            if not INDEX_HTML_PATH.is_file():
                self._send_json({"error": "index.html not found"}, 404)
                return
            html = INDEX_HTML_PATH.read_bytes()
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(html)))
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(html)
            return

        if path == "/api/ping":
            self._send_json({"ok": True})
            return

        if path == "/api/status":
            self._send_json(PM.get_full_status())
            return

        if path == "/api/config":
            self._send_json({"ok": True, "config": load_config()})
            return

        if path == "/api/apps":
            self._send_json({"ok": True, "apps": load_apps()})
            return

        if path.startswith("/api/logs/"):
            sid = urllib.parse.unquote(path[len("/api/logs/"):]).strip("/")
            svc = PM._get_or_create(sid)
            self._send_json({"ok": True, "id": sid, "lines": svc.get_logs()})
            return

        self._send_json({"error": "Not found"}, 404)

    def do_POST(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        path = parsed.path
        body = self._read_json_body()

        if path == "/api/service/llama/start":
            self._send_json(PM.start_llama())
            return
        if path == "/api/service/llama/stop":
            self._send_json(PM.stop_llama())
            return
        if path == "/api/service/llama/restart":
            PM.stop_llama()
            time.sleep(0.4)
            self._send_json(PM.start_llama())
            return
        if path == "/api/service/open-webui/start":
            self._send_json(PM.start_open_webui())
            return
        if path == "/api/service/open-webui/stop":
            self._send_json(PM.stop_open_webui())
            return
        if path == "/api/service/all/start":
            r1 = PM.start_llama()
            r2 = PM.start_open_webui()
            self._send_json({"ok": r1.get("ok") and r2.get("ok"), "llama": r1, "open_webui": r2})
            return
        if path == "/api/service/all/stop":
            self._send_json(PM.stop_all())
            return

        if path == "/api/model/select":
            preset_id = str(body.get("preset_id") or "").strip()
            restart = bool(body.get("restart", False))
            preset = next((p for p in MODEL_PRESETS if p["id"] == preset_id), None)
            if not preset:
                self._send_json({"ok": False, "error": f"Unknown preset '{preset_id}'."}, 400)
                return
            cfg = save_config(
                {
                    "LLAMA_MODEL_NAME": preset["name"],
                    "LLAMA_HF_REPO": preset["hf_repo"],
                    "LLAMA_CTX": str(preset["default_ctx"]),
                }
            )
            if restart:
                PM.stop_llama()
                time.sleep(0.4)
                PM.start_llama()
            self._send_json({"ok": True, "message": f"Selected {preset['name']}.", "config": cfg})
            return

        if path == "/api/config":
            cfg = save_config(body)
            self._send_json({"ok": True, "config": cfg})
            return

        if path == "/api/benchmark":
            prompt = str(body.get("prompt") or "Explain in two short sentences why local AI is useful.")
            self._send_json(PM.run_benchmark(prompt))
            return

        if path == "/api/apps":
            apps = load_apps()
            app_id = str(body.get("id") or "").strip()
            name = str(body.get("name") or "").strip()
            if not name:
                self._send_json({"ok": False, "error": "App name is required."}, 400)
                return
            if not app_id:
                app_id = slugify_app_id(name)
            entry = {
                "id": app_id,
                "name": name,
                "description": str(body.get("description") or "").strip(),
                "icon": str(body.get("icon") or "app").strip(),
                "cwd": str(body.get("cwd") or "").strip(),
                "command": str(body.get("command") or "start.bat").strip(),
                "url": str(body.get("url") or "").strip(),
                "health_url": str(body.get("health_url") or "").strip(),
                "requires_llm": bool(body.get("requires_llm", False)),
                "auto_start": bool(body.get("auto_start", False)),
                "enabled": bool(body.get("enabled", True)),
                "env": body.get("env") if isinstance(body.get("env"), dict) else {},
            }
            replaced = False
            for idx, existing in enumerate(apps):
                if existing.get("id") == app_id:
                    apps[idx] = entry
                    replaced = True
                    break
            if not replaced:
                apps.append(entry)
            save_apps(apps)
            port_info = detect_port_conflicts(load_config(), apps)
            conflict = port_info["by_id"].get(app_id)
            resp: dict[str, Any] = {"ok": True, "app": entry, "apps": apps}
            if conflict:
                resp["warning"] = f"Port {conflict['port']} is also used by {', '.join(conflict['others'])}."
            self._send_json(resp)
            return

        m_start = re.match(r"^/api/apps/([^/]+)/start$", path)
        if m_start:
            self._send_json(PM.start_app(urllib.parse.unquote(m_start.group(1))))
            return

        m_stop = re.match(r"^/api/apps/([^/]+)/stop$", path)
        if m_stop:
            self._send_json(PM.stop_app(urllib.parse.unquote(m_stop.group(1))))
            return

        if path == "/api/shutdown":
            self._send_json({"ok": True, "message": "Shutting down Control Center and all managed services..."})

            def _shutdown() -> None:
                time.sleep(0.25)
                PM.stop_all()
                if SERVER_REF is not None:
                    SERVER_REF.shutdown()

            threading.Thread(target=_shutdown, daemon=True).start()
            return

        self._send_json({"error": "Not found"}, 404)

    def do_DELETE(self) -> None:
        parsed = urllib.parse.urlparse(self.path)
        m_del = re.match(r"^/api/apps/([^/]+)$", parsed.path)
        if m_del:
            aid = urllib.parse.unquote(m_del.group(1))
            PM.stop_app(aid)
            apps = [a for a in load_apps() if a.get("id") != aid]
            save_apps(apps)
            self._send_json({"ok": True, "apps": apps})
            return
        self._send_json({"error": "Not found"}, 404)


def main() -> None:
    global SERVER_REF
    cfg = load_config()
    host = os.environ.get("LAUNCHER_HOST") or cfg.get("LAUNCHER_HOST", "127.0.0.1")
    port = int(os.environ.get("LAUNCHER_PORT") or cfg.get("LAUNCHER_PORT", "8888"))

    for app in load_apps():
        if app.get("enabled", True) and app.get("auto_start", False):
            PM.start_app(app["id"])

    server = http.server.ThreadingHTTPServer((host, port), ControlCenterHandler)
    SERVER_REF = server

    def _sig_handler(_signum: int, _frame: Any) -> None:
        PM.stop_all()
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGINT, _sig_handler)
    signal.signal(signal.SIGTERM, _sig_handler)

    try:
        server.serve_forever()
    finally:
        PM.stop_all()
        server.server_close()


if __name__ == "__main__":
    main()
