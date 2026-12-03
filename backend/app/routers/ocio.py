"""OpenColorIO configs from the window: a config folder or a zip kept in the project library, and its files read back."""

import re
import secrets
import shutil
import stat
import zipfile
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request, Response
from starlette.concurrency import run_in_threadpool

from app import project_library as library
from app import window_key
from app.routers.imports import FIELD_LIMIT, clean_segment, receive

router = APIRouter()

FOLDER = ".ocio"
CONFIG_SUFFIX = ".ocio"
ZIP_SUFFIX = ".zip"
DEPTH_LIMIT = 8
FILE_COUNT = 4000
TOTAL_LIMIT = 1 << 30
FILE_LIMIT = 512 << 20
PATH_CHARS = 4096
CHUNK = 1 << 20
TOO_BIG = "The config is too large: one upload may be at most 1 GB and one file at most 512 MB"
NOT_MULTIPART = "Send the config folder's files, or one zip, as multipart/form-data file parts"
NO_CONFIG = "The upload holds no .ocio config file"
NOT_HERE = "The service serves OpenColorIO files from the project library only"


def root() -> Path:
    return library.PROJECTS / FOLDER


def relative_name(raw: str) -> str:
    parts = [p for p in re.split(r"[\\/]+", raw or "") if p not in ("", ".")]
    if not parts:
        raise HTTPException(400, "A file has no name")
    if ".." in parts:
        raise HTTPException(400, f"The file name {raw!r} climbs out of its folder")
    if len(parts) > DEPTH_LIMIT:
        raise HTTPException(400, f"The file {raw!r} is nested deeper than {DEPTH_LIMIT} folders")
    return "/".join(clean_segment(p) for p in parts)


def target_in(folder: Path, name: str) -> Path:
    target = folder / name
    target.parent.mkdir(parents=True, exist_ok=True)
    if not library.inside(target.parent) or target.exists():
        raise HTTPException(400, f"The file {name!r} cannot be written twice or outside its folder")
    return target


class Upload:
    def __init__(self, folder: Path) -> None:
        self.folder = folder
        self.names: list[str] = []
        self.total = 0
        self.size = 0
        self.handle = None
        self.field: str | None = None
        self.value = b""

    def begin(self, field: str, filename: str | None) -> None:
        if filename is None:
            self.field = field
            self.value = b""
            return
        if len(self.names) >= FILE_COUNT:
            raise HTTPException(400, f"A config upload may hold at most {FILE_COUNT} files")
        name = relative_name(filename)
        self.handle = target_in(self.folder, name).open("wb")
        self.names.append(name)
        self.size = 0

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
        self.close()
        self.field = None

    def close(self) -> None:
        if self.handle is not None:
            self.handle.close()
            self.handle = None


def unpack(folder: Path, archive: Path) -> list[str]:
    names: list[str] = []
    total = 0
    try:
        with zipfile.ZipFile(archive) as z:
            members = [m for m in z.infolist() if not m.is_dir()]
            if len(members) > FILE_COUNT:
                raise HTTPException(400, f"A config upload may hold at most {FILE_COUNT} files")
            for m in members:
                if stat.S_ISLNK(m.external_attr >> 16):
                    continue
                name = relative_name(m.filename)
                with z.open(m) as source, target_in(folder, name).open("wb") as sink:
                    size = 0
                    while chunk := source.read(CHUNK):
                        size += len(chunk)
                        total += len(chunk)
                        if size > FILE_LIMIT or total > TOTAL_LIMIT:
                            raise HTTPException(413, TOO_BIG)
                        sink.write(chunk)
                names.append(name)
    except zipfile.BadZipFile:
        raise HTTPException(400, "The zip file could not be read") from None
    archive.unlink()
    return names


def choose_config(names: list[str]) -> str:
    configs = [n for n in names if n.lower().endswith(CONFIG_SUFFIX)]
    if not configs:
        raise HTTPException(400, NO_CONFIG)
    return min(configs, key=lambda n: (n.count("/"), Path(n).name.lower() != "config.ocio", n.lower()))


@router.post("/api/ocio")
async def upload_config(request: Request):
    window_key.require(request)
    kind = request.headers.get("content-type", "")
    found = re.search(r'boundary="?([^";]+)"?', kind)
    if not kind.lower().startswith("multipart/form-data") or not found:
        raise HTTPException(400, NOT_MULTIPART)
    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > TOTAL_LIMIT + 4_000_000:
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
        names = upload.names
        if not names:
            raise HTTPException(400, NO_CONFIG)
        if len(names) == 1 and names[0].lower().endswith(ZIP_SUFFIX):
            names = await run_in_threadpool(unpack, folder, folder / names[0])
        config = choose_config(names)
    except BaseException:
        upload.close()
        shutil.rmtree(folder, ignore_errors=True)
        raise
    path = (folder / config).resolve()
    if not library.inside(path):
        shutil.rmtree(folder, ignore_errors=True)
        raise HTTPException(400, library.OUTSIDE)
    return {"id": entry, "path": str(path), "name": Path(config).name, "files": len(names)}


def served(raw: str) -> Path:
    if not raw or len(raw) > PATH_CHARS:
        raise HTTPException(400, "Name the path of an OpenColorIO config or one of its files")
    path = Path(raw)
    if not path.is_absolute():
        raise HTTPException(400, "Name the path of an OpenColorIO config or one of its files")
    base = root().resolve()
    try:
        inner = path.resolve().relative_to(base)
    except (OSError, ValueError):
        raise HTTPException(404, NOT_HERE) from None
    if not inner.parts or not library.inside(root() / inner):
        raise HTTPException(404, NOT_HERE)
    return base / inner


@router.get("/api/ocio/file")
async def config_file(request: Request, path: str = "") -> Response:
    window_key.require(request)
    file = served(path)
    try:
        info = await run_in_threadpool(file.stat)
    except OSError:
        raise HTTPException(404, "The file was not found") from None
    if not stat.S_ISREG(info.st_mode):
        raise HTTPException(404, "The path is not a file")
    if info.st_size > FILE_LIMIT:
        raise HTTPException(413, "The file is larger than 512 MiB")
    tag = f'"{info.st_size}-{info.st_mtime_ns}"'
    headers = {"Cache-Control": "no-cache", "ETag": tag}
    if request.headers.get("if-none-match") == tag:
        return Response(status_code=304, headers=headers)
    try:
        data = await run_in_threadpool(file.read_bytes)
    except OSError:
        raise HTTPException(404, "The file could not be read") from None
    return Response(content=data, media_type="application/octet-stream", headers=headers)
