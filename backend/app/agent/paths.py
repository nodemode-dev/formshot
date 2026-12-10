import os
import stat
import tempfile
import time
from pathlib import Path

from app.agent import config
from app.engine import EngineError, EngineUnavailable, engine

OUTPUT_NAME = "agent-output"
PATH_KEYS = ("path", "folder", "out", "project")
PRESET_PATHS = ("studio.apply", "formshot_studio_apply")
OCIO = "ocio:"
MEMBER = "fshot:"
STAMP = "%Y%m%d-%H%M%S"
FILE_DEFAULTS = {
    "render.still": ("path", "render", "png"),
    "file.export_image": ("path", "image", "png"),
    "file.export_model": ("path", "model", "glb"),
    "export.model": ("path", "model", "glb"),
    "video.encode": ("out", "movie", "mp4"),
}
FOLDER_DEFAULTS = {
    "render.queue_add": None,
    "shot.render": None,
    "config.render_all": None,
    "measure.render": None,
    "anim.render": "frames",
    "export.web": "web",
    "export.spin": "spin",
}
_library: list[Path] = []


def headless() -> bool:
    return config.env("HEADLESS") == "1"


def home() -> Path:
    raw = os.environ.get("FORMSHOT_HOME", "").strip()
    return Path(raw).expanduser() if raw else Path.home()


def formshot_dir() -> Path:
    return home() / ".formshot"


def output_dir() -> Path:
    folder = formshot_dir() / OUTPUT_NAME
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    for made in (formshot_dir(), folder):
        try:
            os.chmod(made, 0o700)
        except OSError:
            continue
    return folder


def listed() -> list[Path]:
    raw = os.environ.get("FORMSHOT_AGENT_PATHS", "") or os.environ.get("FSH_AGENT_PATHS", "")
    return [Path(p).expanduser() for p in raw.split(os.pathsep) if p.strip()]


def library() -> list[Path]:
    if not _library:
        try:
            found = engine.dispatch("studio.list", {})
        except (EngineUnavailable, EngineError):
            return []
        found = found.get("result", found) if isinstance(found, dict) else {}
        for key in ("library", "user_folder"):
            value = found.get(key) if isinstance(found, dict) else None
            if isinstance(value, str) and os.path.isabs(value):
                _library.append(Path(value).parent if key == "user_folder" else Path(value))
    return list(_library)


def allowed() -> list[Path]:
    folders = [config.projects_dir(), output_dir(), Path(tempfile.gettempdir()), *listed(), *library()]
    out: list[Path] = []
    for folder in folders:
        real = Path(os.path.realpath(folder))
        if real not in out:
            out.append(real)
    return out


def inside(value: str, folders: list[Path]) -> bool:
    real = Path(os.path.realpath(value))
    return any(real == folder or folder in real.parents for folder in folders)


def _preset_path(command: str, value: str) -> bool:
    if command == "studio.apply":
        return True
    return command == "formshot_studio_apply" and (os.path.isabs(value) or value.lower().endswith(".json"))


def _found(args, parent: str = "", command: str = "") -> list[str]:
    out: list[str] = []
    if isinstance(args, dict):
        inner = args.get("name") if isinstance(args.get("name"), str) and isinstance(args.get("args"), dict) else None
        for key, value in args.items():
            if isinstance(value, str) and (key in PATH_KEYS or (key == "config" and parent == "ocio")
                                           or (key == "preset" and _preset_path(command, value))):
                out.append(value)
            else:
                out.extend(_found(value, key, inner if key == "args" and inner else command))
    elif isinstance(args, list):
        for value in args:
            out.extend(_found(value, parent, command))
    elif isinstance(args, str) and args.startswith(OCIO):
        config_part = args[len(OCIO):].split("#", 1)[0]
        if config_part:
            out.append(config_part)
    return out


def _hard_linked(value: str) -> bool:
    try:
        st = os.stat(os.path.realpath(value))
    except OSError:
        return False
    return stat.S_ISREG(st.st_mode) and st.st_nlink > 1


def refusal(name: str, args: dict) -> str | None:
    folders = allowed()
    for value in _found(args, command=name):
        if not value or value.startswith(MEMBER):
            continue
        if not os.path.isabs(value):
            return (f"{name} was refused: give an absolute path instead of {value!r}. "
                    f"Agents may use files only in these folders: {', '.join(str(f) for f in folders)}.")
        if not inside(value, folders):
            return (f"{name} was refused: {value} is outside the folders agents may use ({', '.join(str(f) for f in folders)}). "
                    "Use one of them, or ask the person to add the folder to FORMSHOT_AGENT_PATHS.")
        if _hard_linked(value):
            return (f"{name} was refused: {value} has other names (a hard link), so FormShot cannot tell where it really lives. "
                    "Copy the file into one of the folders agents may use instead.")
    return None


def _fresh(folder: Path, stem: str, ext: str) -> Path:
    base = f"{stem}-{time.strftime(STAMP)}"
    target = folder / (f"{base}.{ext}" if ext else base)
    n = 2
    while target.exists():
        target = folder / (f"{base}-{n}.{ext}" if ext else f"{base}-{n}")
        n += 1
    return target


def prepare(name: str, args: dict) -> dict:
    if not isinstance(args, dict):
        return args
    if name in FILE_DEFAULTS:
        key, stem, ext = FILE_DEFAULTS[name]
        if not args.get(key):
            fmt = args.get("format")
            ext = fmt if isinstance(fmt, str) and fmt.isalnum() else ext
            return {**args, key: str(_fresh(output_dir(), stem, ext))}
    if name in FOLDER_DEFAULTS and not args.get("folder"):
        stem = FOLDER_DEFAULTS[name]
        folder = output_dir() if stem is None else _fresh(output_dir(), stem, "")
        return {**args, "folder": str(folder)}
    return args


def _carried(command):
    if isinstance(command, dict) and isinstance(command.get("name"), str) and isinstance(command.get("args", {}), dict):
        return {**command, "args": prepare(command["name"], command.get("args") or {})}
    return command


def person_only(name: str, args) -> str | None:
    if name == "farm.token" and not (isinstance(args, dict) and args.get("action") == "status"):
        return ("farm.token was refused: only the person creates, imports or exports the farm token, in the Render Farm window "
                "or with formshot-engine farm token. Agents may ask for its status.")
    return None


def person_only_curated(name: str, args: dict) -> str | None:
    if name == "formshot_run":
        return person_only(str(args.get("name") or ""), args.get("args") or {})
    if name == "formshot_batch" and isinstance(args.get("commands"), list):
        for command in args["commands"]:
            if isinstance(command, dict):
                refused = person_only(str(command.get("name") or ""), command.get("args") or {})
                if refused:
                    return refused
    return None


def prepare_curated(name: str, args: dict) -> dict:
    if name == "formshot_run":
        return _carried(args)
    if name == "formshot_batch" and isinstance(args.get("commands"), list):
        return {**args, "commands": [_carried(c) for c in args["commands"]]}
    return args
