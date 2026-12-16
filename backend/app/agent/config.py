import json
import os
import sys
import threading
from pathlib import Path

REPO_DIR = Path(__file__).resolve().parents[3]
FROZEN = bool(getattr(sys, "frozen", False))
PORT = 8300
UI_PORTS = (5300, 5301)
_lock = threading.Lock()


def env(key: str, default: str = "") -> str:
    for name in (f"FORMSHOT_{key}", f"FSH_{key}"):
        value = os.environ.get(name, "").strip()
        if value:
            return value
    return default


def env_names(key: str) -> tuple[str, str]:
    return f"FORMSHOT_{key}", f"FSH_{key}"


def port() -> int:
    raw = env("PORT")
    return int(raw) if raw.isdigit() and int(raw) > 0 else PORT


def service_url() -> str:
    return f"http://127.0.0.1:{port()}"


def mcp_env() -> dict:
    return {"FORMSHOT_SERVICE": service_url(), "FSH_MCP_URL": service_url() + "/mcp"}


def window_origins() -> list[str]:
    return [f"http://{host}:{ui}" for ui in UI_PORTS for host in ("localhost", "127.0.0.1")] + ["tauri://localhost", "http://tauri.localhost"]


def data_dir() -> Path:
    raw = env("DATA")
    if raw:
        path = Path(raw).expanduser()
    elif FROZEN:
        path = Path.home() / "FormShot"
    else:
        path = REPO_DIR / "workspace"
    path.mkdir(parents=True, exist_ok=True)
    return path


def projects_dir() -> Path:
    raw = env("PROJECTS") or str(load_prefs().get("projectsFolder") or "").strip()
    return Path(raw).expanduser() if raw else Path.home() / "Documents" / "FormShot"


def _prefs_path() -> Path:
    return data_dir() / "prefs.json"


def load_prefs() -> dict:
    try:
        value = json.loads(_prefs_path().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def _write_prefs(values: dict) -> None:
    part = _prefs_path().with_name("prefs.json.part")
    part.write_text(json.dumps(values, indent=1), encoding="utf-8")
    part.replace(_prefs_path())


def save_prefs(values: dict) -> dict:
    with _lock:
        merged = load_prefs() | {k: v for k, v in values.items() if isinstance(v, (str, int, float, bool))}
        _write_prefs(merged)
    return merged


def save_tree(key: str, value: dict) -> None:
    with _lock:
        _write_prefs(load_prefs() | {key: value})


def drop_prefs(keys: tuple | list) -> None:
    with _lock:
        values = load_prefs()
        if not any(k in values for k in keys):
            return
        for k in keys:
            values.pop(k, None)
        _write_prefs(values)


def android() -> bool:
    return env("PLATFORM") == "android"
