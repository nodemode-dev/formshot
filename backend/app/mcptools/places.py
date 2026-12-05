import os
import re
import tempfile
from pathlib import Path

from app.agent import config

OUTPUT = "agent-output"


def home() -> Path:
    raw = os.environ.get("FORMSHOT_HOME", "").strip()
    return Path(raw).expanduser() if raw else Path.home()


def agent_output() -> Path:
    base = home() / ".formshot"
    base.mkdir(mode=0o700, parents=True, exist_ok=True)
    folder = base / OUTPUT
    folder.mkdir(mode=0o700, exist_ok=True)
    os.chmod(folder, 0o700)
    return folder


def roots() -> list[Path]:
    return [config.projects_dir(), agent_output(), Path(tempfile.gettempdir())]


def inside(path: Path, places: list[Path]) -> bool:
    try:
        target = path.expanduser().resolve()
    except (OSError, RuntimeError):
        return False
    for place in places:
        try:
            root = place.expanduser().resolve()
        except (OSError, RuntimeError):
            continue
        if target == root or root in target.parents:
            return True
    return False


def stem(title: str, fallback: str = "formshot") -> str:
    cleaned = re.sub(r"[^\w.-]+", "-", str(title or "")).strip("-.")
    return cleaned[:80] or fallback


def free(folder: Path, name: str, suffix: str) -> Path:
    candidate = folder / f"{name}{suffix}"
    count = 2
    while candidate.exists():
        candidate = folder / f"{name}_{count}{suffix}"
        count += 1
    return candidate
