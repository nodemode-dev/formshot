"""Final renders: the queue's output folders for the render window (list with thumbnails, open in the file browser)."""

import base64
import hashlib
import os
import subprocess
import sys
from pathlib import Path
from typing import Any
from urllib.parse import urlencode

from fastapi import APIRouter, HTTPException, Query
from fastapi.responses import Response
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from app import android
from app.engine import EngineError, EngineUnavailable, engine
from app.routers.cad import cache_dir

router = APIRouter(prefix="/api/output", tags=["output"])

EXTENSIONS = {".png": "png", ".jpg": "jpeg", ".jpeg": "jpeg", ".exr": "exr", ".psd": "psd", ".tif": "tiff", ".tiff": "tiff"}
MIN_SIZE, MAX_SIZE, DEFAULT_SIZE = 16, 1024, 256
MAX_FILES = 2000
BREAKAWAY = 0x01000000
THUMB_KEEP = 4000


def thumbs_dir() -> Path:
    return cache_dir() / "formshot" / "output" / "thumbs"


def absolute_folder(folder: str) -> Path:
    path = Path(folder).expanduser()
    if not path.is_absolute():
        raise HTTPException(400, "folder must be an absolute path")
    if not path.is_dir():
        raise HTTPException(404, f"{path} is not a folder")
    return path


def output_file(path: str) -> Path:
    p = Path(path).expanduser()
    if not p.is_absolute():
        raise HTTPException(400, "path must be an absolute path")
    if p.suffix.lower() not in EXTENSIONS:
        raise HTTPException(400, f"{p.name} is not an output picture ({', '.join(sorted(EXTENSIONS))})")
    if not p.is_file():
        raise HTTPException(404, f"{p} does not exist")
    return p


def listing(folder: Path, limit: int) -> list[dict[str, Any]]:
    found = []
    try:
        entries = list(os.scandir(folder))
    except OSError as error:
        raise HTTPException(403, f"{folder} cannot be read: {error.strerror or error}") from None
    for entry in entries:
        suffix = Path(entry.name).suffix.lower()
        if suffix not in EXTENSIONS or entry.name.startswith("."):
            continue
        try:
            if not entry.is_file():
                continue
            st = entry.stat()
        except OSError:
            continue
        found.append((st.st_mtime_ns, entry, st))
    found.sort(key=lambda f: (-f[0], f[1].name))
    out = []
    for _, entry, st in found[:limit]:
        path = str(Path(folder) / entry.name)
        out.append({
            "name": entry.name,
            "path": path,
            "format": EXTENSIONS[Path(entry.name).suffix.lower()],
            "bytes": st.st_size,
            "modified_ms": st.st_mtime_ns // 1_000_000,
            "thumbnail": "/api/output/thumbnail?" + urlencode({"path": path}),
        })
    return out


@router.get("/files")
async def files(folder: str = Query(..., min_length=1, max_length=4096), limit: int = Query(500, ge=1, le=MAX_FILES)):
    path = absolute_folder(folder)
    return {"folder": str(path), "files": await run_in_threadpool(listing, path, limit)}


def cache_key(path: Path, size: int) -> str:
    st = path.stat()
    text = f"{path.resolve()}|{size}|{st.st_size}|{st.st_mtime_ns}"
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


def trim_cache(folder: Path) -> None:
    try:
        entries = sorted(folder.glob("*.png"), key=lambda p: p.stat().st_mtime)
    except OSError:
        return
    for old in entries[:-THUMB_KEEP] if len(entries) > THUMB_KEEP else []:
        try:
            old.unlink()
        except OSError:
            pass


def make_thumbnail(path: Path, size: int) -> tuple[bytes, str]:
    key = cache_key(path, size)
    cached = thumbs_dir() / f"{key}.png"
    if cached.is_file():
        return cached.read_bytes(), key
    reply = engine.dispatch("render.output_thumbnail", {"path": str(path), "size": size})
    data = base64.b64decode(str(reply.get("png_base64") or "")) if isinstance(reply, dict) else b""
    if not data:
        raise EngineError("the engine answered render.output_thumbnail without a picture")
    folder = thumbs_dir()
    folder.mkdir(parents=True, exist_ok=True)
    part = folder / f"{key}.png.part"
    part.write_bytes(data)
    os.replace(part, cached)
    trim_cache(folder)
    return data, key


@router.get("/thumbnail")
async def thumbnail(path: str = Query(..., min_length=1, max_length=4096), size: int = Query(DEFAULT_SIZE, ge=MIN_SIZE, le=MAX_SIZE)):
    file = output_file(path)
    try:
        data, key = await run_in_threadpool(make_thumbnail, file, size)
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        raise HTTPException(422, f"{file.name}: {error}") from None
    return Response(data, media_type="image/png", headers={"ETag": f'"{key}"', "Cache-Control": "no-cache"})


class OpenFolder(BaseModel):
    folder: str = Field(min_length=1, max_length=4096)


def reveal(folder: Path) -> None:
    quiet = {"stdin": subprocess.DEVNULL, "stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL, "start_new_session": True}
    if sys.platform.startswith("win"):
        command = f'explorer "{folder}"'
        try:
            subprocess.Popen(command, creationflags=BREAKAWAY, **quiet)
        except OSError:
            subprocess.Popen(command, **quiet)
        return
    program = "open" if sys.platform == "darwin" else "xdg-open"
    subprocess.Popen([program, str(folder)], **quiet)


@router.post("/open")
async def open_folder(body: OpenFolder):
    android.refuse_http(android.FOLDERS)
    folder = absolute_folder(body.folder)
    try:
        await run_in_threadpool(reveal, folder)
    except OSError as error:
        raise HTTPException(500, f"The file browser could not be started: {error.strerror or error}") from None
    return {"ok": True, "folder": str(folder)}
