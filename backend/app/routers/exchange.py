"""Exchange: exported files for the browser window to download, and model and material uploads of the 0.12.0 formats."""

import os
import re
import secrets
import shutil
import tempfile
import time
import zipfile
from pathlib import Path

from fastapi import APIRouter, HTTPException, Query, Request
from fastapi.responses import FileResponse
from starlette.background import BackgroundTask
from starlette.concurrency import run_in_threadpool

from app import project_library as library
from app import window_key
from app.routers import imports

router = APIRouter(prefix="/api/exchange", tags=["exchange"])

FOLDER = ".exports"
ID = re.compile(r"^[a-f0-9]{16}\Z")
KEEP_SECONDS = 24 * 3600
MATERIAL_SUFFIXES = {".mtlx", ".zip", ".json", ".png", ".jpg", ".jpeg", ".exr", ".hdr", ".tif", ".tiff", ".tga", ".bmp", ".webp"}
MATERIAL_WORDS = "MaterialX documents (.mtlx), ZIP archives of maps, and PNG, JPEG, OpenEXR, HDR, TIFF, TGA, BMP or WebP maps"
STORED = {".png", ".jpg", ".jpeg", ".zip", ".usdz", ".glb", ".webp"}
NOT_MULTIPART = "Send the material files as multipart/form-data with file parts named files"


def root() -> Path:
    return library.PROJECTS / FOLDER


def sweep(now: float | None = None) -> int:
    base = root()
    if base.is_symlink() or not base.is_dir():
        return 0
    cutoff = (time.time() if now is None else now) - KEEP_SECONDS
    removed = 0
    for entry in base.iterdir():
        try:
            if entry.is_symlink() or not entry.is_dir() or not ID.match(entry.name):
                continue
            if imports.newest(entry) < cutoff:
                shutil.rmtree(entry, ignore_errors=True)
                removed += 1
        except OSError:
            continue
    return removed


def folder_for(entry: str) -> Path:
    if not isinstance(entry, str) or not ID.match(entry):
        raise HTTPException(404, "No such export")
    path = root() / entry
    if path.is_symlink() or not path.is_dir() or not library.inside(path):
        raise HTTPException(404, "No such export")
    return path


def target(entry: str, rel: str) -> Path:
    folder = folder_for(entry).resolve()
    parts = [p for p in re.split(r"[\\/]+", rel or "") if p not in ("", ".")]
    if ".." in parts:
        raise HTTPException(400, "The path climbs out of the export folder")
    path = folder.joinpath(*parts).resolve() if parts else folder
    if path != folder and folder not in path.parents:
        raise HTTPException(400, "The path leads out of the export folder")
    if not path.exists():
        raise HTTPException(404, f"{'/'.join(parts) or 'The export'} does not exist")
    return path


def hidden(path: Path, top: Path) -> bool:
    return any(part.startswith(".") or part.endswith(".part") for part in path.relative_to(top).parts)


def pack(path: Path, top: Path) -> Path:
    handle, name = tempfile.mkstemp(prefix=".download-", suffix=".zip", dir=root())
    os.close(handle)
    out = Path(name)
    try:
        with zipfile.ZipFile(out, "w", allowZip64=True) as archive:
            files = [path] if path.is_file() else sorted(p for p in path.rglob("*") if p.is_file() and not p.is_symlink())
            for file in files:
                if hidden(file, top):
                    continue
                method = zipfile.ZIP_STORED if file.suffix.lower() in STORED else zipfile.ZIP_DEFLATED
                archive.write(file, file.relative_to(top).as_posix(), compress_type=method)
    except BaseException:
        out.unlink(missing_ok=True)
        raise
    return out


def download_name(raw: str, fallback: str) -> str:
    text = imports.clean_segment(raw) if raw and raw.strip(" ._") else fallback
    return text if text.lower().endswith(".zip") else f"{text}.zip"


@router.post("/exports")
def create_export(request: Request):
    window_key.require(request)
    base = root()
    base.mkdir(parents=True, exist_ok=True)
    if base.is_symlink() or not library.inside(base):
        raise HTTPException(400, library.OUTSIDE)
    sweep()
    entry = secrets.token_hex(8)
    folder = base / entry
    folder.mkdir()
    return {"id": entry, "folder": str(folder.resolve())}


@router.delete("/exports/{entry}")
def delete_export(entry: str, request: Request):
    window_key.require(request)
    shutil.rmtree(folder_for(entry))
    return {"ok": True}


@router.get("/exports/{entry}/download")
async def download(entry: str, request: Request, path: str = Query("", max_length=4096), zip: bool = False, name: str = Query("", max_length=200)):
    window_key.held_or_ticket(request)
    found = target(entry, path)
    folder = folder_for(entry).resolve()
    if found.is_file() and not zip:
        if hidden(found, folder):
            raise HTTPException(404, "That file is not part of the export")
        return FileResponse(found, filename=found.name, headers={"Cache-Control": "no-store"})
    top = found.parent if found != folder else folder
    archive = await run_in_threadpool(pack, found, top)
    fallback = found.stem if found != folder else "export"
    return FileResponse(archive, media_type="application/zip", filename=download_name(name, fallback),
                        headers={"Cache-Control": "no-store"}, background=BackgroundTask(archive.unlink, missing_ok=True))


class MaterialUpload(imports.Upload):
    def begin(self, field: str, filename: str | None) -> None:
        if filename is None:
            super().begin(field, filename)
            return
        if len(self.files) >= imports.FILE_COUNT:
            raise HTTPException(400, f"One material import may hold at most {imports.FILE_COUNT} files")
        name = imports.clean_name(filename, nested=True)
        kind = imports.suffix(name)
        if kind not in MATERIAL_SUFFIXES:
            raise HTTPException(400, f"FormShot does not import {kind or 'files without an extension'} as a material; it reads {MATERIAL_WORDS}")
        if name in self.files:
            raise HTTPException(400, f"The file {name} was sent twice")
        target_path = self.folder / name
        target_path.parent.mkdir(parents=True, exist_ok=True)
        if not library.inside(target_path.parent):
            raise HTTPException(400, library.OUTSIDE)
        self.handle = target_path.open("wb")
        self.size = 0
        self.files.append(name)


@router.post("/materials")
async def upload_materials(request: Request):
    window_key.require(request)
    kind = request.headers.get("content-type", "")
    found = re.search(r'boundary="?([^";]+)"?', kind)
    if not kind.lower().startswith("multipart/form-data") or not found:
        raise HTTPException(400, NOT_MULTIPART)
    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > imports.TOTAL_LIMIT + 1_000_000:
        raise HTTPException(413, imports.TOO_BIG)
    base = imports.root()
    base.mkdir(parents=True, exist_ok=True)
    if base.is_symlink() or not library.inside(base):
        raise HTTPException(400, library.OUTSIDE)
    entry = secrets.token_hex(8)
    folder = base / entry
    folder.mkdir()
    upload = MaterialUpload(folder)
    try:
        await imports.receive(request, upload, found.group(1).encode("latin-1"))
        if not upload.files:
            raise HTTPException(400, "The upload holds no file")
    except BaseException:
        upload.close()
        shutil.rmtree(folder, ignore_errors=True)
        raise
    return {"id": entry, "folder": str(folder.resolve()), "files": upload.files, "bytes": upload.total}
