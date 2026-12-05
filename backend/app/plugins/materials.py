import hashlib
import json
import os
from pathlib import Path

from app.plugins import host, manifest

FILE_LIMIT = 1024 * 1024
COUNT_LIMIT = 500
SLUG_LIMIT = 48
CATEGORIES = ("Metal", "Plastic", "Glass", "Paint", "Rubber", "Fabric", "Wood", "Stone", "Ceramic", "Liquid", "Gem", "Emissive")


def _slug(pid: str, raw: str) -> str:
    text = f"{pid}-{raw}"[:SLUG_LIMIT].strip("-")
    while "--" in text:
        text = text.replace("--", "-")
    return text


def collect(folder: Path, rel: str) -> tuple[list[Path], list[str]]:
    root = manifest.inside(folder, rel, "materials", want_dir=True)
    files, warnings = [], []
    for path in sorted(root.rglob("*.json")):
        if path.name == "index.json" or path.name.startswith("."):
            continue
        if path.is_symlink() or not path.is_file() or root not in path.resolve().parents:
            warnings.append(f"{path.name}: skipped, it is a link or leaves the materials folder")
            continue
        if path.stat().st_size > FILE_LIMIT:
            warnings.append(f"{path.name}: skipped, larger than 1 MB")
            continue
        files.append(path)
        if len(files) >= COUNT_LIMIT:
            warnings.append(f"only the first {COUNT_LIMIT} presets were taken")
            break
    return files, warnings


def install(pid: str, folder: Path, rel: str, previous: dict) -> tuple[dict, list[str]]:
    target_root = host.user_materials()
    if target_root is None:
        return {}, ["no user data folder for the library (set FORMSHOT_USER_DATA)"]
    files, warnings = collect(folder, rel)
    written: dict[str, dict] = {}
    for path in files:
        try:
            preset = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, UnicodeDecodeError, ValueError) as error:
            warnings.append(f"{path.name}: not readable JSON ({error})")
            continue
        if not isinstance(preset, dict) or preset.get("category") not in CATEGORIES:
            warnings.append(f"{path.name}: has no known category ({', '.join(CATEGORIES)})")
            continue
        own = str(preset.get("id") or path.stem).rsplit("/", 1)[-1]
        slug = _slug(pid, own)
        if not manifest.ID.match(slug):
            warnings.append(f"{path.name}: {own!r} does not make a valid preset slug")
            continue
        sub = preset["category"].lower()
        preset["id"] = f"user/{slug}"
        body = (json.dumps(preset, indent=1, ensure_ascii=False) + "\n").encode("utf-8")
        target = target_root / sub / f"{slug}.json"
        key = str(target)
        if target.exists() and key not in previous:
            warnings.append(f"{path.name}: user/{slug} already exists and is not this plugin's, so it was left alone")
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        part = target.with_name(f".{slug}.json.part")
        part.write_bytes(body)
        os.replace(part, target)
        written[key] = {"id": f"user/{slug}", "sha256": hashlib.sha256(body).hexdigest()}
    return written, warnings


def remove(record: dict) -> int:
    removed = 0
    for key, info in list(record.items()):
        path = Path(key)
        try:
            if path.is_file() and not path.is_symlink() and hashlib.sha256(path.read_bytes()).hexdigest() == info.get("sha256"):
                path.unlink()
                removed += 1
        except OSError:
            continue
    return removed
