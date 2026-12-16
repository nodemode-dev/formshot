import sys
from pathlib import Path

from app.agent import config, providers
from app.agent.commands import CommandError, command

KEYS = {"claudeBin", "claudeFolder", "claudeFirstMessage", "externalEditor", "projectsFolder", "chatEngine"}
ENGINES = ("claude", "local")
FILE_LIMIT = 1_048_576
PROBE = ".formshot-write-test"


def _projects_folder(raw) -> str:
    """Checks a chosen projects folder can be made and written before it is kept; empty means the default."""
    text = str(raw or "").strip()
    if not text:
        return ""
    target = Path(text).expanduser()
    if not target.is_absolute():
        raise CommandError("Choose the projects folder by its full path")
    probe = target / PROBE
    try:
        target.mkdir(parents=True, exist_ok=True)
        probe.write_bytes(b"")
        probe.unlink()
    except OSError as exc:
        hint = " On a Mac, allow FormShot to use it in System Settings > Privacy & Security > Files & Folders." if sys.platform == "darwin" else ""
        raise CommandError(f"FormShot cannot write in {target}: {exc.strerror or exc}.{hint}") from None
    return str(target)


def _file(path: str) -> Path:
    target = Path(path or "").expanduser()
    if not target.is_absolute() or target.suffix.lower() != ".json":
        raise CommandError("Choose a .json file by its full path")
    return target


@command("prefs.write_file", "Write a Preferences File", {"path": {"type": "string"}, "text": {"type": "string"}}, description="Writes an exported preferences file where the window's save panel chose; only .json files, at most 1 MB.")
def write_file(path: str = "", text: str = "") -> dict:
    target = _file(path)
    data = (text or "").encode("utf-8")
    if len(data) > FILE_LIMIT:
        raise CommandError("The preferences file is larger than 1 MB")
    part = target.with_name(target.name + ".part")
    try:
        part.write_bytes(data)
        part.replace(target)
    except OSError as exc:
        raise CommandError(f"Could not write {target.name}: {exc.strerror or exc}") from None
    return {"path": str(target), "bytes": len(data)}


@command("prefs.read_file", "Read a Preferences File", {"path": {"type": "string"}}, description="Reads a preferences file the window's open panel chose; only .json files, at most 1 MB.")
def read_file(path: str = "") -> dict:
    target = _file(path)
    try:
        if target.stat().st_size > FILE_LIMIT:
            raise CommandError("The preferences file is larger than 1 MB")
        text = target.read_text(encoding="utf-8")
    except OSError as exc:
        raise CommandError(f"Could not read {target.name}: {exc.strerror or exc}", 404) from None
    except UnicodeDecodeError:
        raise CommandError(f"{target.name} is not a text file") from None
    return {"path": str(target), "text": text}


@command("prefs.get", "Preferences", description="The saved preferences: the Claude Code program, its starting folder and first message, the external image editor, and the projects folder (used from the next start; empty for Documents/FormShot).")
def get() -> dict:
    chat = "local" if providers.load()[1]["enabled"] else "claude"
    return {k: v for k, v in config.load_prefs().items() if k in KEYS} | {"chatEngine": chat}


@command("prefs.set", "Save Preferences", {"values": {"type": "object"}}, description="Saves preferences; unknown keys are refused.")
def set_(values: dict | None = None) -> dict:
    values = values or {}
    unknown = set(values) - KEYS
    if unknown:
        raise CommandError(f"Unknown preference {', '.join(sorted(unknown))}")
    if "projectsFolder" in values:
        values = values | {"projectsFolder": _projects_folder(values["projectsFolder"])}
    if "chatEngine" in values:
        chat = str(values.pop("chatEngine") or "claude")
        if chat not in ENGINES:
            raise CommandError("Chat answers with claude or local")
        providers.set_assistant(chat == "local")
    config.save_prefs(values)
    return get()
