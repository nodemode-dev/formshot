import json
import os
import re
import shutil
import sys
import time
from datetime import datetime, timezone
from pathlib import Path

from app.agent import config

PROJECTS = config.projects_dir()
TRASH = PROJECTS / ".trash"
SETTINGS = PROJECTS / ".home.json"

SAFE = re.compile(r"^[A-Za-z0-9 _.-]{1,80}\Z")
ENTRY = re.compile(r"^([A-Za-z0-9 _.-]{1,80})-(\d{1,12})\Z")
RESERVED = {"trash"}
PROJECT_FILE = "project.fshot"
PROJECT_MAGIC = b"PK\x03\x04"
INFO_FILE = "info.json"
THUMB_FILE = "thumb.webp"
MESH_SUFFIXES = {".glb", ".gltf", ".obj", ".stl", ".ply", ".3mf", ".fbx", ".usd", ".usda", ".usdc", ".usdz", ".3dm", ".ifc", ".abc", ".step", ".stp", ".iges", ".igs"}
MESH_WORDS = "glb, gltf, obj, stl, ply, 3mf, fbx, usd, usda, usdc, usdz, 3dm, ifc, step, stp, iges or igs"
THUMB_LIMIT = 2_000_000
MESH_LIMIT = 1 << 30
PROJECT_LIMIT = 4 << 30
THUMB_TYPES = ((b"RIFF", "image/webp"), (b"\xff\xd8\xff", "image/jpeg"), (b"\x89PNG\r\n\x1a\n", "image/png"))
OUTSIDE = "The project library does not follow a link that leads out of it"

TEMPLATE_CATEGORIES = ["Studio", "Animation", "Demo"]
TEMPLATES = [
    {"id": "empty-studio", "name": "Empty studio", "category": "Studio", "tags": ["studio", "blank", "empty", "sweep"], "description": "A seamless studio with soft light and nothing in it yet.", "sample": "empty-studio"},
    {"id": "product-white", "name": "Product on white", "category": "Studio", "tags": ["white", "packshot", "shadow", "catalogue"], "description": "A bright white sweep with a shadow-catching floor, for clean packshots.", "sample": "product-white"},
    {"id": "dark-studio", "name": "Dark studio", "category": "Studio", "tags": ["dark", "rim light", "hero", "reflections"], "description": "A dark stage with a key light and two rim lights that pick out edges.", "sample": "dark-studio"},
    {"id": "turntable", "name": "Turntable", "category": "Animation", "tags": ["turntable", "orbit", "360", "animation", "spin"], "description": "A round plinth with a camera that orbits once, ready for a 360 render.", "sample": "turntable"},
]
DEFAULT_TEMPLATE = "empty-studio"
DEMOS_ENV = "FORMSHOT_DEMOS"
DEMO_ID = re.compile(r"^[a-z0-9-]{1,40}\Z")
DEMO_PREFIX = "demo:"


class LibraryError(Exception):
    def __init__(self, status: int, detail: str) -> None:
        super().__init__(detail)
        self.status = status
        self.detail = detail


def check_id(name: str) -> str:
    if not isinstance(name, str) or not SAFE.match(name) or name.startswith(".") or name.strip() != name:
        raise LibraryError(400, "Names may use letters, digits, spaces, dot, dash and underscore")
    return name


def inside(path: Path) -> bool:
    try:
        return path.resolve() == PROJECTS.resolve() / path.relative_to(PROJECTS)
    except (OSError, ValueError):
        return False


def project_dir(name: str, need_file: bool = False) -> Path:
    path = PROJECTS / check_id(name)
    if name.lower() in RESERVED or path.is_symlink() or not path.is_dir() or not inside(path):
        raise LibraryError(404, "No such project")
    if need_file and not ((path / PROJECT_FILE).is_file() and inside(path / PROJECT_FILE)):
        raise LibraryError(404, "No such project")
    return path


def trash_dir(entry: str) -> tuple[Path, str, int]:
    match = ENTRY.match(entry) if isinstance(entry, str) else None
    if not match or entry.startswith("."):
        raise LibraryError(404, "That project is no longer in the Trash.")
    path = TRASH / entry
    if path.is_symlink() or not path.is_dir() or not inside(path):
        raise LibraryError(404, "That project is no longer in the Trash.")
    return path, match.group(1), int(match.group(2))


def write_bytes_atomic(target: Path, data: bytes) -> None:
    partial = target.with_name(f"{target.name}.part")
    if not inside(partial):
        raise LibraryError(400, OUTSIDE)
    partial.write_bytes(data)
    partial.replace(target)


def write_json_atomic(target: Path, value) -> None:
    write_bytes_atomic(target, json.dumps(value, indent=2).encode("utf-8"))


def read_json(path: Path) -> dict:
    if not inside(path):
        return {}
    try:
        value = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def iso(seconds: float) -> str:
    return datetime.fromtimestamp(seconds, timezone.utc).isoformat(timespec="seconds").replace("+00:00", "Z")


def stored_mesh(path: Path) -> Path | None:
    name = read_json(path / INFO_FILE).get("meshFile")
    if not isinstance(name, str) or not re.fullmatch(r"mesh\.[a-z0-9]{2,5}", name):
        return None
    file = path / name
    return file if file.is_file() and not file.is_symlink() else None


def summary(path: Path) -> dict:
    info = read_json(path / INFO_FILE)
    file = path / PROJECT_FILE
    saved = file.is_file()
    modified = file.stat().st_mtime if saved else path.stat().st_mtime
    opened = info.get("opened") if isinstance(info.get("opened"), (int, float)) else 0
    title = info.get("title") if isinstance(info.get("title"), str) and info.get("title").strip() else path.name
    return {
        "id": path.name,
        "title": title,
        "mesh": info.get("mesh") if isinstance(info.get("mesh"), str) else "",
        "parts": info.get("parts") if isinstance(info.get("parts"), int) else None,
        "materials": info.get("materials") if isinstance(info.get("materials"), int) else None,
        "template": info.get("template") if isinstance(info.get("template"), str) else "",
        "bytes": file.stat().st_size if saved else 0,
        "modified": iso(modified),
        "recent": iso(max(modified, opened)),
        "saved": saved,
        "thumb": (path / THUMB_FILE).is_file(),
        "meshStored": stored_mesh(path) is not None,
    }


def list_projects() -> list[dict]:
    if not PROJECTS.is_dir():
        return []
    found = []
    for path in PROJECTS.iterdir():
        if path.name.startswith(".") or path.name.lower() in RESERVED or path.is_symlink() or not SAFE.match(path.name):
            continue
        if (path / PROJECT_FILE).is_file():
            info = read_json(path / INFO_FILE)
            opened = info.get("opened") if isinstance(info.get("opened"), (int, float)) else 0
            found.append((max((path / PROJECT_FILE).stat().st_mtime, opened), path.name, summary(path)))
    found.sort(key=lambda item: (item[0], item[1]), reverse=True)
    return [item[2] for item in found]


def sweep_unsaved() -> None:
    if not PROJECTS.is_dir():
        return
    cutoff = time.time() - 86400
    for path in PROJECTS.iterdir():
        if path.name.startswith(".") or path.is_symlink() or not path.is_dir() or not inside(path):
            continue
        if [p.name for p in path.iterdir()] == [INFO_FILE] and "created" in read_json(path / INFO_FILE) and path.stat().st_mtime < cutoff:
            shutil.rmtree(path, ignore_errors=True)


def unique_id(base: str) -> str:
    stem = re.sub(r"[^A-Za-z0-9 _.-]", "_", base)[:60].strip(" .") or "untitled"
    taken = {p.name.lower() for p in PROJECTS.iterdir()} if PROJECTS.is_dir() else set()
    taken |= RESERVED
    if stem.lower() not in taken:
        return stem
    for n in range(2, 10000):
        candidate = f"{stem} {n}"
        if candidate.lower() not in taken:
            return candidate
    raise LibraryError(409, "Too many projects share that name")


def demos_dir() -> Path | None:
    places = []
    chosen = os.environ.get(DEMOS_ENV, "").strip()
    if chosen:
        places.append(Path(chosen))
    if getattr(sys, "frozen", False):
        from app.routers.library import bundled_library
        bundled = bundled_library()
        if bundled is not None:
            places.append(bundled.parent / "demos")
    places.append(Path(__file__).resolve().parents[2] / "assets" / "demos")
    return next((p for p in places if (p / "index.json").is_file()), None)


def clip(value, limit: int) -> str:
    return value[:limit] if isinstance(value, str) else ""


def demos() -> list[dict]:
    root = demos_dir()
    if root is None:
        return []
    try:
        listed = json.loads((root / "index.json").read_text(encoding="utf-8")).get("demos")
    except (OSError, ValueError, AttributeError):
        return []
    found = []
    for item in listed if isinstance(listed, list) else []:
        did = item.get("id") if isinstance(item, dict) else None
        if not isinstance(did, str) or not DEMO_ID.match(did) or not (root / did / PROJECT_FILE).is_file():
            continue
        tags = item.get("tags") if isinstance(item.get("tags"), list) else []
        found.append({
            "id": DEMO_PREFIX + did,
            "name": clip(item.get("name"), 80) or did,
            "category": "Demo",
            "tags": [x[:40] for x in tags if isinstance(x, str)][:12],
            "description": clip(item.get("description"), 300),
            "sample": "",
            "demo": did,
            "credit": clip(item.get("credit"), 300),
            "thumb": (root / did / THUMB_FILE).is_file(),
        })
    return found


def demo_folder(did: str) -> Path:
    root = demos_dir()
    if root is None or not isinstance(did, str) or not DEMO_ID.match(did) or not (root / did / PROJECT_FILE).is_file():
        raise LibraryError(404, "No such demo")
    return root / did


def demo_thumb(did: str) -> Path:
    file = demo_folder(did) / THUMB_FILE
    if not file.is_file():
        raise LibraryError(404, "No preview")
    return file


def template(tid: str) -> dict | None:
    if isinstance(tid, str) and tid.startswith(DEMO_PREFIX):
        return next((t for t in demos() if t["id"] == tid), None)
    return next((t for t in TEMPLATES if t["id"] == tid), None)


def create(title: str | None, template_id: str | None, mesh: str | None) -> dict:
    chosen = None
    if template_id:
        chosen = template(template_id)
        if chosen is None:
            raise LibraryError(404, "No such template")
    name = (title or "").strip()[:120] or (chosen["name"] if chosen else "Untitled project")
    PROJECTS.mkdir(parents=True, exist_ok=True)
    sweep_unsaved()
    path = PROJECTS / unique_id(name)
    path.mkdir()
    info = {"title": name, "created": time.time()}
    if chosen:
        info["template"] = chosen["id"]
    elif isinstance(mesh, str) and mesh:
        info["mesh"] = mesh[:200]
    write_json_atomic(path / INFO_FILE, info)
    if chosen and chosen.get("demo"):
        source = demo_folder(chosen["demo"])
        for file in (PROJECT_FILE, THUMB_FILE):
            if (source / file).is_file():
                partial = path / f"{file}.part"
                if not inside(partial):
                    raise LibraryError(400, OUTSIDE)
                shutil.copyfile(source / file, partial)
                partial.replace(path / file)
    return {**summary(path), "sample": chosen["sample"] if chosen else "", "demo": chosen.get("demo", "") if chosen else ""}


def put_info(name: str, patch: dict) -> dict:
    path = project_dir(name)
    info = read_json(path / INFO_FILE)
    for key, kind, limit in (("title", str, 120), ("mesh", str, 200), ("template", str, 80)):
        value = patch.get(key)
        if isinstance(value, kind) and value.strip():
            info[key] = value.strip()[:limit]
    for key in ("parts", "materials"):
        value = patch.get(key)
        if isinstance(value, int) and not isinstance(value, bool) and 0 <= value < 10_000_000:
            info[key] = value
    write_json_atomic(path / INFO_FILE, info)
    return summary(path)


def mark_opened(name: str) -> dict:
    path = project_dir(name, need_file=True)
    info = read_json(path / INFO_FILE)
    info["opened"] = time.time()
    write_json_atomic(path / INFO_FILE, info)
    return summary(path)


def duplicate(name: str) -> dict:
    source = project_dir(name, need_file=True)
    info = read_json(source / INFO_FILE)
    title = f"{info.get('title') if isinstance(info.get('title'), str) and info.get('title').strip() else source.name} copy"[:120]
    target = PROJECTS / unique_id(f"{source.name} copy")
    staging = PROJECTS / f".copy-{target.name}"
    if not inside(staging):
        raise LibraryError(400, OUTSIDE)
    if staging.exists():
        shutil.rmtree(staging)
    shutil.copytree(source, staging, symlinks=True, ignore=shutil.ignore_patterns("*.part"))
    info["title"] = title
    info.pop("opened", None)
    info["created"] = time.time()
    write_json_atomic(staging / INFO_FILE, info)
    staging.replace(target)
    os.utime(target / PROJECT_FILE)
    return summary(target)


def move_to_trash(name: str) -> dict:
    source = project_dir(name)
    if not inside(TRASH):
        raise LibraryError(400, OUTSIDE)
    TRASH.mkdir(parents=True, exist_ok=True)
    stamp = int(time.time())
    while (TRASH / f"{source.name}-{stamp}").exists():
        stamp += 1
    entry = f"{source.name}-{stamp}"
    source.replace(TRASH / entry)
    settings = read_settings()
    changed = {key: [x for x in settings[key] if x != name] for key in ("pinned", "recentHidden")}
    if changed != settings:
        write_json_atomic(SETTINGS, changed)
    return {"ok": True, "entry": entry}


def list_trash() -> list[dict]:
    if not TRASH.is_dir() or not inside(TRASH):
        return []
    found = []
    for path in TRASH.iterdir():
        match = ENTRY.match(path.name)
        if not match or path.is_symlink() or not path.is_dir():
            continue
        info = read_json(path / INFO_FILE)
        title = info.get("title") if isinstance(info.get("title"), str) and info.get("title").strip() else match.group(1)
        found.append({
            "entry": path.name,
            "id": match.group(1),
            "title": title,
            "parts": info.get("parts") if isinstance(info.get("parts"), int) else None,
            "deletedAt": int(match.group(2)),
            "thumb": (path / THUMB_FILE).is_file(),
        })
    found.sort(key=lambda item: (item["deletedAt"], item["entry"]), reverse=True)
    return found


def restore(entry: str) -> dict:
    source, name, _ = trash_dir(entry)
    target = PROJECTS / name
    if target.exists() or name.lower() in RESERVED:
        target = PROJECTS / unique_id(name)
    source.replace(target)
    return summary(target)


def purge(entry: str) -> None:
    path, _, _ = trash_dir(entry)
    shutil.rmtree(path)


def empty_trash() -> int:
    removed = 0
    for item in list_trash():
        try:
            purge(item["entry"])
            removed += 1
        except (LibraryError, OSError):
            continue
    return removed


def put_thumb(name: str, data: bytes) -> None:
    path = project_dir(name)
    if not data or len(data) > THUMB_LIMIT:
        raise LibraryError(400, "A preview is an image of at most 2 MB")
    if not any(data.startswith(magic) for magic, _ in THUMB_TYPES):
        raise LibraryError(400, "A preview is a WebP, JPEG or PNG image")
    write_bytes_atomic(path / THUMB_FILE, data)


def thumb(name: str) -> tuple[Path, str]:
    file = project_dir(name) / THUMB_FILE
    if not file.is_file() or file.is_symlink():
        raise LibraryError(404, "No preview")
    with file.open("rb") as handle:
        head = handle.read(12)
    kind = next((media for magic, media in THUMB_TYPES if head.startswith(magic)), "image/webp")
    return file, kind


def project_target(name: str) -> tuple[Path, Path]:
    path = project_dir(name)
    target = path / PROJECT_FILE
    if not inside(target):
        raise LibraryError(400, OUTSIDE)
    return path, target


def finish_project(path: Path, target: Path, partial: Path) -> dict:
    with partial.open("rb") as handle:
        head = handle.read(len(PROJECT_MAGIC))
    if head != PROJECT_MAGIC:
        raise LibraryError(400, "Not a FormShot project file")
    partial.replace(target)
    return {"folder": str(path), "file": str(target), "bytes": target.stat().st_size}


def project_file(name: str) -> Path:
    return project_dir(name, need_file=True) / PROJECT_FILE


def mesh_target(name: str, filename: str) -> tuple[Path, Path, str]:
    path = project_dir(name)
    original = Path(filename or "").name
    suffix = Path(original).suffix.lower()
    if suffix not in MESH_SUFFIXES or not original or len(original) > 200:
        raise LibraryError(400, f"A model is a {MESH_WORDS} file")
    return path, path / f"mesh{suffix}", original


def finish_mesh(path: Path, target: Path, partial: Path, original: str) -> dict:
    partial.replace(target)
    for other in path.glob("mesh.*"):
        if other != target and other.suffix.lower() in MESH_SUFFIXES:
            other.unlink(missing_ok=True)
    info = read_json(path / INFO_FILE)
    info["meshFile"] = target.name
    info["mesh"] = original
    write_json_atomic(path / INFO_FILE, info)
    return {"ok": True, "bytes": target.stat().st_size}


def mesh(name: str) -> tuple[Path, str]:
    path = project_dir(name)
    file = stored_mesh(path)
    if file is None:
        raise LibraryError(404, "This project has no stored model")
    original = read_json(path / INFO_FILE).get("mesh")
    return file, original if isinstance(original, str) and original else file.name


def clean_ids(value) -> list[str]:
    if not isinstance(value, list):
        return []
    seen: list[str] = []
    for item in value:
        if isinstance(item, str) and SAFE.match(item) and not item.startswith(".") and item not in seen:
            seen.append(item)
    return seen[:500]


def read_settings() -> dict:
    raw = read_json(SETTINGS)
    return {"pinned": clean_ids(raw.get("pinned")), "recentHidden": clean_ids(raw.get("recentHidden"))}


def write_settings(patch: dict) -> dict:
    settings = read_settings()
    for key in ("pinned", "recentHidden"):
        if key in patch:
            settings[key] = clean_ids(patch[key])
    PROJECTS.mkdir(parents=True, exist_ok=True)
    write_json_atomic(SETTINGS, settings)
    return settings


def counts() -> dict:
    return {"projects": len(list_projects()), "templates": len(TEMPLATES) + len(demos()), "trash": len(list_trash()), "folder": str(PROJECTS)}
