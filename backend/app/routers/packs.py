"""The character packs of formai-binaries: listed, downloaded when the person asks, checked, removable (0.33.0)."""

import json
import os
import re
import shutil
import tarfile
import tempfile
import threading
import time
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse
from starlette.concurrency import run_in_threadpool

from app import window_key
from app.routers.cad import FetchError, cache_dir, download, sha256_file

RECORDS = Path(__file__).resolve().parent.parent / "characterpacks"
STAMP = ".pack.json"
ABOUT = {
    "basemeshes": ("Human base meshes", "The realistic and stylized bodies, heads with their shapes, skull, skeleton, hands, feet, eyes and jaws."),
    "bodies": ("Slider bodies", "Momentum Human Rig and MakeHuman, with body sliders."),
    "ellie": ("Ellie", "Blender Studio's Ellie with her textures, clothes, faces and clips."),
    "groom": ("Hair, brows and lashes", "The hairstyles, brows and lashes every body wears."),
    "looks": ("Skin detail", "Pores and fine lines for close-ups."),
    "poses": ("Pose library", "Full, hand, face, eye and mouth poses."),
}

router = APIRouter(prefix="/api/packs", tags=["packs"])

_lock = threading.Lock()
_job = {"state": "idle", "name": "", "stage": "", "fraction": 0.0, "message": ""}


def packs_dir() -> Path:
    return cache_dir() / "formshot" / "packs"


def record(name: str) -> dict:
    found = sorted(RECORDS.glob(f"form3d-{name}-*.json")) if name in ABOUT else []
    if not found:
        raise FetchError(f"There is no character pack called {name}.")
    return json.loads(found[-1].read_text(encoding="utf-8"))


def installed_version(name: str) -> str:
    try:
        stamp = json.loads((packs_dir() / name / STAMP).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return ""
    return str(stamp.get("version") or "")


def rows() -> list[dict]:
    out = []
    for name, (title, about) in ABOUT.items():
        kept = record(name)
        have = installed_version(name)
        out.append({"name": name, "title": title, "about": about, "version": kept["version"], "bytes": kept["bytes"], "url": kept["url"],
                    "installed": bool(have), "current": have == kept["version"]})
    return out


def unpack(archive: Path, kept: dict, into: Path) -> Path:
    top = f"{kept['library']}-{kept['version']}"
    try:
        with tarfile.open(archive, "r:") as tar:
            for member in tar.getmembers():
                parts = member.name.split("/")
                if parts[0] != top or ".." in parts or not (member.isfile() or member.isdir()):
                    raise FetchError(f"{member.name} does not belong in {kept['asset']}. Nothing was installed.")
            tar.extractall(into, filter="data")
    except (tarfile.TarError, OSError) as error:
        raise FetchError(f"{kept['asset']} could not be unpacked ({error}). Nothing was installed.") from None
    tree = into / top
    present = {p.relative_to(tree).as_posix() for p in tree.rglob("*") if p.is_file()}
    if present != set(kept["files"]):
        raise FetchError(f"{kept['asset']} does not hold the files its record lists. Nothing was installed.")
    return tree


def install(name: str, report) -> None:
    kept = record(name)
    root = packs_dir()
    root.mkdir(parents=True, exist_ok=True)
    for stale in root.glob(".fetch-*"):
        if stale.is_dir() and time.time() - stale.stat().st_mtime > 3600:
            shutil.rmtree(stale, ignore_errors=True)
    work = Path(tempfile.mkdtemp(prefix=".fetch-", dir=root))
    try:
        local = os.environ.get(f"FORM3D_{name.upper()}_ARCHIVE", "").strip()
        archive = Path(local) if local else work / kept["asset"]
        if local:
            report("verify", 0.0, f"Checking {archive.name}.")
            if not archive.is_file():
                raise FetchError(f"{local} is not a file.")
            found = sha256_file(archive)
        else:
            report("download", 0.0, f"Downloading {kept['asset']}.")
            _, found = download(kept["url"], archive, lambda done, total: report("download", done / (total or kept["bytes"]), f"Downloading {kept['asset']}."), timeout=120.0)
        if found != kept["sha256"]:
            raise FetchError(f"{kept['asset']} does not match the SHA-256 this FormShot carries for it. Nothing was installed.")
        report("unpack", 0.0, "Unpacking.")
        tree = unpack(archive, kept, work / "u")
        (tree / STAMP).write_text(json.dumps({"version": kept["version"], "sha256": kept["sha256"]}), encoding="utf-8")
        target = root / name
        if target.exists():
            os.replace(target, work / "old")
        os.replace(tree, target)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    report("done", 1.0, f"{ABOUT[name][0]} {kept['version']} is installed.")


def _set(state: str, name: str, stage: str, fraction: float, message: str) -> None:
    with _lock:
        _job.update(state=state, name=name, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 4), message=message)
        snapshot = dict(_job)
    try:
        from app.agent import events

        events.publish("packs.fetch", **snapshot)
    except Exception:
        pass


def _run(names: list[str]) -> None:
    last = {"at": 0.0, "stage": ""}
    name = ""
    try:
        for name in names:
            def report(stage: str, fraction: float, message: str, name: str = name) -> None:
                now = time.monotonic()
                if stage != last["stage"] or now - last["at"] > 0.25:
                    last.update(at=now, stage=stage)
                    _set("running", name, stage, fraction, message)

            install(name, report)
        _set("done", name, "done", 1.0, "")
    except FetchError as error:
        _set("failed", name, "", 0.0, str(error))
    except Exception as error:
        _set("failed", name, "", 0.0, f"The pack could not be installed ({error}). Nothing was installed.")


def status() -> dict:
    with _lock:
        job = dict(_job)
    return {"packs": rows(), "folder": str(packs_dir()), "fetch": job}


@router.get("")
async def packs() -> dict:
    return await run_in_threadpool(status)


@router.get("/thumb/{model}")
async def thumb(model: str) -> FileResponse:
    if not re.fullmatch(r"[a-z0-9-]{1,80}", model):
        raise HTTPException(404, "There is no such base mesh.")
    path = packs_dir() / "basemeshes" / "thumbnails" / f"{model}.png"
    if not path.is_file():
        raise HTTPException(404, "There is no such base mesh.")
    return FileResponse(path, media_type="image/png")


@router.post("/install")
async def install_packs(request: Request) -> dict:
    window_key.require(request)
    body = await request.json()
    names = body.get("names") if isinstance(body, dict) else None
    if not isinstance(names, list) or not names or any(n not in ABOUT for n in names):
        raise HTTPException(400, f"names is a list of {', '.join(ABOUT)}")
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}
        _job.update(state="running", name=names[0], stage="download", fraction=0.0, message="Starting.")
    wanted = [n for n in dict.fromkeys(names) if installed_version(n) != record(n)["version"]]
    threading.Thread(target=_run, args=(wanted or [names[0]],), name="character-packs", daemon=True).start()
    with _lock:
        return {"started": True, "fetch": dict(_job)}


@router.post("/remove")
async def remove_pack(request: Request) -> dict:
    window_key.require(request)
    body = await request.json()
    name = body.get("name") if isinstance(body, dict) else None
    if name not in ABOUT:
        raise HTTPException(400, f"name is one of {', '.join(ABOUT)}")
    with _lock:
        if _job["state"] == "running":
            raise HTTPException(409, "A pack is being installed. Try again when it is done.")
    await run_in_threadpool(shutil.rmtree, packs_dir() / name, True)
    return await run_in_threadpool(status)
