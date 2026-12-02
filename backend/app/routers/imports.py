"""Model files sent by the window for import (0.5.0)."""

import asyncio
import re
import secrets
import shutil
import time
import unicodedata
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import project_library as library
from app import window_key

KEEP_SECONDS = 24 * 3600
SWEEP_EVERY = 3600


def newest(folder: Path) -> float:
    stamp = folder.stat().st_mtime
    try:
        for child in folder.rglob("*"):
            stamp = max(stamp, child.lstat().st_mtime)
    except OSError:
        pass
    return stamp


def sweep(now: float | None = None) -> int:
    base = library.PROJECTS / FOLDER
    if base.is_symlink() or not base.is_dir():
        return 0
    cutoff = (time.time() if now is None else now) - KEEP_SECONDS
    removed = 0
    for entry in base.iterdir():
        try:
            if entry.is_symlink() or not entry.is_dir() or not ID.match(entry.name):
                continue
            if newest(entry) < cutoff:
                shutil.rmtree(entry, ignore_errors=True)
                removed += 1
        except OSError:
            continue
    return removed


async def sweep_forever() -> None:
    while True:
        try:
            await run_in_threadpool(sweep)
        except Exception:
            pass
        await asyncio.sleep(SWEEP_EVERY)


@asynccontextmanager
async def lifespan(_app):
    task = asyncio.create_task(sweep_forever())
    try:
        yield
    finally:
        task.cancel()


router = APIRouter(lifespan=lifespan)

FOLDER = ".imports"
ID = re.compile(r"^[a-f0-9]{16}\Z")
BAD = re.compile(r'[\x00-\x1f\x7f<>:"|?*]')
WINDOWS_NAMES = {"con", "prn", "aux", "nul", *(f"com{i}" for i in range(1, 10)), *(f"lpt{i}" for i in range(1, 10))}
MODEL_SUFFIXES = library.MESH_SUFFIXES
SIBLING_SUFFIXES = {".bin", ".mtl", ".png", ".jpg", ".jpeg", ".webp", ".ktx2", ".tga", ".bmp", ".tif", ".tiff", ".exr", ".hdr", ".dds", ".gif"}
NAME_LIMIT = 120
DEPTH_LIMIT = 4
FILE_LIMIT = library.MESH_LIMIT
TOTAL_LIMIT = 2 * library.MESH_LIMIT
FILE_COUNT = 256
HEADER_LIMIT = 16 * 1024
FIELD_LIMIT = 4096
SCAN_DEPTH = 6
SCAN_LIMIT = 500
TOO_BIG = "The upload is too large: one file may be at most 1 GB and one import at most 2 GB"
NOT_MULTIPART = "Send the model as multipart/form-data with a file part named main and any sibling files named files"


def root() -> Path:
    return library.PROJECTS / FOLDER


def clean_segment(raw: str) -> str:
    text = unicodedata.normalize("NFC", raw)
    text = BAD.sub("_", text).strip().lstrip(".").rstrip(". ")
    if not text:
        raise HTTPException(400, "A file name is empty after removing characters that cannot be in a file name")
    if len(text) > NAME_LIMIT:
        stem, dot, ext = text.rpartition(".")
        keep = f".{ext}" if dot and len(ext) <= 10 else ""
        text = text[: NAME_LIMIT - len(keep)].rstrip(". ") + keep
    if text.split(".")[0].lower() in WINDOWS_NAMES:
        text = f"_{text}"
    return text


def clean_name(raw: str, nested: bool) -> str:
    parts = [p for p in re.split(r"[\\/]+", raw or "") if p not in ("", ".")]
    if not parts:
        raise HTTPException(400, "A file has no name")
    if ".." in parts:
        raise HTTPException(400, f"The file name {raw!r} climbs out of its folder")
    if not nested:
        parts = parts[-1:]
    if len(parts) > DEPTH_LIMIT:
        parts = parts[-DEPTH_LIMIT:]
    return "/".join(clean_segment(p) for p in parts)


def suffix(name: str) -> str:
    return Path(name).suffix.lower()


def folder_for(entry: str) -> Path:
    if not isinstance(entry, str) or not ID.match(entry):
        raise HTTPException(404, "No such upload")
    path = root() / entry
    if path.is_symlink() or not path.is_dir() or not library.inside(path):
        raise HTTPException(404, "No such upload")
    return path


def disposition(headers: bytes) -> tuple[str, str | None]:
    text = headers.decode("utf-8", "replace")
    line = next((l for l in text.split("\r\n") if l.lower().startswith("content-disposition:")), "")
    name = re.search(r'\bname="((?:[^"\\]|\\.)*)"', line)
    filename = re.search(r'\bfilename="((?:[^"\\]|\\.)*)"', line)
    unquote = lambda s: s.replace('\\"', '"').replace("%22", '"')
    return (unquote(name.group(1)) if name else ""), (unquote(filename.group(1)) if filename else None)


class Upload:
    def __init__(self, folder: Path) -> None:
        self.folder = folder
        self.files: list[str] = []
        self.main: str | None = None
        self.total = 0
        self.handle = None
        self.size = 0
        self.field: str | None = None
        self.value = b""
        self.fields: dict[str, str] = {}

    def begin(self, field: str, filename: str | None) -> None:
        if filename is None:
            self.field = field
            self.value = b""
            return
        if len(self.files) >= FILE_COUNT:
            raise HTTPException(400, f"One import may hold at most {FILE_COUNT} files")
        is_main = field == "main" or (self.main is None and field != "files" and not self.files)
        name = clean_name(filename, nested=not is_main)
        kind = suffix(name)
        if is_main and kind not in MODEL_SUFFIXES:
            raise HTTPException(400, f"FormShot does not import {kind or 'files without an extension'}; it reads {library.MESH_WORDS}")
        if not is_main and kind not in MODEL_SUFFIXES | SIBLING_SUFFIXES:
            raise HTTPException(400, f"The file {name} is not a model, buffer, material or texture file")
        if is_main and self.main is not None:
            raise HTTPException(400, "Send one main model per import")
        if name in self.files:
            raise HTTPException(400, f"The file {name} was sent twice")
        target = self.folder / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if not library.inside(target.parent):
            raise HTTPException(400, library.OUTSIDE)
        self.handle = target.open("wb")
        self.size = 0
        self.files.append(name)
        if is_main:
            self.main = name

    def write(self, data: bytes) -> None:
        if not data:
            return
        if self.handle is None:
            if self.field is not None:
                self.value += data
                if len(self.value) > FIELD_LIMIT:
                    raise HTTPException(400, "A form field is too long")
            return
        self.size += len(data)
        self.total += len(data)
        if self.size > FILE_LIMIT or self.total > TOTAL_LIMIT:
            raise HTTPException(413, TOO_BIG)
        self.handle.write(data)

    def end(self) -> None:
        if self.handle is not None:
            self.handle.close()
            self.handle = None
        elif self.field is not None:
            self.fields[self.field] = self.value.decode("utf-8", "replace")
        self.field = None

    def close(self) -> None:
        if self.handle is not None:
            self.handle.close()
            self.handle = None


async def receive(request: Request, upload: Upload, boundary: bytes) -> None:
    delimiter = b"\r\n--" + boundary
    buffer = b"\r\n"
    state = "preamble"
    async for chunk in request.stream():
        buffer += chunk
        while True:
            if state == "preamble":
                at = buffer.find(delimiter)
                if at < 0:
                    buffer = buffer[-len(delimiter):]
                    break
                buffer = buffer[at + len(delimiter):]
                state = "boundary"
            if state == "boundary":
                if len(buffer) < 2:
                    break
                if buffer.startswith(b"--"):
                    return
                if not buffer.startswith(b"\r\n"):
                    raise HTTPException(400, NOT_MULTIPART)
                buffer = buffer[2:]
                state = "headers"
            if state == "headers":
                at = buffer.find(b"\r\n\r\n")
                if at < 0:
                    if len(buffer) > HEADER_LIMIT:
                        raise HTTPException(400, NOT_MULTIPART)
                    break
                field, filename = disposition(buffer[:at])
                buffer = buffer[at + 4:]
                upload.begin(field, filename)
                state = "body"
            if state == "body":
                at = buffer.find(delimiter)
                if at < 0:
                    keep = len(delimiter) - 1
                    if len(buffer) > keep:
                        upload.write(buffer[:-keep])
                        buffer = buffer[-keep:]
                    break
                upload.write(buffer[:at])
                upload.end()
                buffer = buffer[at + len(delimiter):]
                state = "boundary"
    raise HTTPException(400, "The upload ended before its last part")


@router.post("/api/imports")
async def create_upload(request: Request):
    window_key.require(request)
    kind = request.headers.get("content-type", "")
    found = re.search(r'boundary="?([^";]+)"?', kind)
    if not kind.lower().startswith("multipart/form-data") or not found:
        raise HTTPException(400, NOT_MULTIPART)
    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > TOTAL_LIMIT + 1_000_000:
        raise HTTPException(413, TOO_BIG)
    base = root()
    base.mkdir(parents=True, exist_ok=True)
    if base.is_symlink() or not library.inside(base):
        raise HTTPException(400, library.OUTSIDE)
    entry = secrets.token_hex(8)
    folder = base / entry
    folder.mkdir()
    upload = Upload(folder)
    try:
        await receive(request, upload, found.group(1).encode("latin-1"))
        if upload.main is None:
            raise HTTPException(400, "The upload holds no model file")
    except BaseException:
        upload.close()
        shutil.rmtree(folder, ignore_errors=True)
        raise
    main = (folder / upload.main).resolve()
    return {"id": entry, "path": str(main), "folder": str(folder.resolve()), "name": upload.main, "files": upload.files, "bytes": upload.total}


@router.delete("/api/imports/{entry}")
def delete_upload(entry: str, request: Request):
    window_key.require(request)
    shutil.rmtree(folder_for(entry))
    return {"ok": True}


def walk(path: Path, depth: int, out: list[Path]) -> None:
    if len(out) >= SCAN_LIMIT:
        return
    if path.is_file():
        if suffix(path.name) in MODEL_SUFFIXES and not path.name.startswith("."):
            out.append(path)
        return
    if depth <= 0 or not path.is_dir() or path.is_symlink():
        return
    try:
        children = sorted(path.iterdir(), key=lambda p: (p.is_dir(), p.name.lower()))
    except OSError:
        return
    for child in children:
        if not child.name.startswith("."):
            walk(child, depth - 1, out)


@router.post("/api/imports/scan")
async def scan_paths(request: Request):
    window_key.require(request)
    try:
        body = await request.json()
    except ValueError as error:
        raise HTTPException(400, "Send a JSON object with paths") from error
    paths = body.get("paths") if isinstance(body, dict) else None
    if not isinstance(paths, list) or not all(isinstance(p, str) for p in paths):
        raise HTTPException(400, "Send a JSON object with paths, a list of absolute paths")
    found: list[Path] = []
    missing = 0
    for raw in paths[:SCAN_LIMIT]:
        path = Path(raw).expanduser()
        if not path.is_absolute() or not path.exists():
            missing += 1
            continue
        walk(path, SCAN_DEPTH, found)
    return {"files": [{"path": str(p), "name": p.name} for p in found], "missing": missing, "capped": len(found) >= SCAN_LIMIT}
