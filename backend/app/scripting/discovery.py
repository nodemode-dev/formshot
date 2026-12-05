import json
import os
import secrets
from datetime import datetime, timezone
from pathlib import Path

from app import __version__
from app.agent import config

PROTOCOL = 1
FOLDER = ".formshot"
FILE = "scripting.json"


def home() -> Path:
    raw = os.environ.get("FORMSHOT_HOME", "").strip()
    return Path(raw).expanduser() if raw else Path.home()


def folder() -> Path:
    return home() / FOLDER


def path() -> Path:
    return folder() / FILE


def headless() -> bool:
    return config.env("HEADLESS").lower() in ("1", "true", "yes", "on")


def new_token() -> str:
    return secrets.token_hex(32)


def record(port: int, token: str) -> dict:
    return {"protocol": PROTOCOL, "port": port, "token": token, "pid": os.getpid(), "version": __version__,
            "headless": headless(), "started": datetime.now(timezone.utc).isoformat(timespec="seconds")}


def private_folder() -> Path:
    place = folder()
    place.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(place, 0o700)
    except OSError:
        pass
    return place


def write(port: int, token: str) -> Path:
    place = private_folder()
    target = place / FILE
    part = place / f".{FILE}.{os.getpid()}.part"
    data = json.dumps(record(port, token), indent=2).encode("utf-8")
    handle = os.open(part, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    try:
        os.write(handle, data)
    finally:
        os.close(handle)
    os.chmod(part, 0o600)
    os.replace(part, target)
    return target


def read(target: Path | None = None) -> dict | None:
    try:
        found = json.loads((target or path()).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return found if isinstance(found, dict) else None


def remove_own(target: Path, token: str) -> bool:
    found = read(target)
    if not found or found.get("pid") != os.getpid() or not secrets.compare_digest(str(found.get("token", "")), token):
        return False
    try:
        target.unlink()
    except OSError:
        return False
    return True
