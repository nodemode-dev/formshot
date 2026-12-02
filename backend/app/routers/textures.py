"""Texture images a material uses: uploads from the window, kept beside the project (0.6.0)."""

import re
import secrets
import shutil
import unicodedata
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request

from app import project_library as library
from app import window_key

router = APIRouter()

FOLDER = ".textures"
ID = re.compile(r"^[a-f0-9]{16}\Z")
BAD = re.compile(r'[\x00-\x1f\x7f<>:"|?*]')
WINDOWS_NAMES = {"con", "prn", "aux", "nul", *(f"com{i}" for i in range(1, 10)), *(f"lpt{i}" for i in range(1, 10))}
IMAGE_SUFFIXES = {".png", ".jpg", ".jpeg", ".hdr", ".exr"}
IMAGE_WORDS = "PNG, JPEG, Radiance HDR and OpenEXR images"
NAME_LIMIT = 120
FILE_LIMIT = 512 << 20
HEADER_LIMIT = 16 * 1024
FIELD_LIMIT = 4096
TOO_BIG = "The image is too large: one texture may be at most 512 MB"
NOT_MULTIPART = "Send the image as multipart/form-data with one file part named image"


def root() -> Path:
    return library.PROJECTS / FOLDER


def clean_name(raw: str) -> str:
    parts = [p for p in re.split(r"[\\/]+", raw or "") if p not in ("", ".")]
    if not parts:
        raise HTTPException(400, "The image has no file name")
    if ".." in parts:
        raise HTTPException(400, f"The file name {raw!r} climbs out of its folder")
    text = unicodedata.normalize("NFC", parts[-1])
    text = BAD.sub("_", text).strip().lstrip(".").rstrip(". ")
    if not text:
        raise HTTPException(400, "The file name is empty after removing characters that cannot be in a file name")
    if len(text) > NAME_LIMIT:
        stem, dot, ext = text.rpartition(".")
        keep = f".{ext}" if dot and len(ext) <= 10 else ""
        text = text[: NAME_LIMIT - len(keep)].rstrip(". ") + keep
    if text.split(".")[0].lower() in WINDOWS_NAMES:
        text = f"_{text}"
    return text


def folder_for(entry: str) -> Path:
    if not isinstance(entry, str) or not ID.match(entry):
        raise HTTPException(404, "No such texture")
    path = root() / entry
    if path.is_symlink() or not path.is_dir() or not library.inside(path):
        raise HTTPException(404, "No such texture")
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
        self.name: str | None = None
        self.size = 0
        self.handle = None
        self.field: str | None = None
        self.value = b""

    def begin(self, field: str, filename: str | None) -> None:
        if filename is None:
            self.field = field
            self.value = b""
            return
        if self.name is not None:
            raise HTTPException(400, "Send one image per texture upload")
        name = clean_name(filename)
        kind = Path(name).suffix.lower()
        if kind not in IMAGE_SUFFIXES:
            raise HTTPException(400, f"FormShot does not read {kind or 'files without an extension'} as a texture; it reads {IMAGE_WORDS}")
        target = self.folder / name
        if not library.inside(target.parent):
            raise HTTPException(400, library.OUTSIDE)
        self.handle = target.open("wb")
        self.name = name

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
        if self.size > FILE_LIMIT:
            raise HTTPException(413, TOO_BIG)
        self.handle.write(data)

    def end(self) -> None:
        self.close()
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


@router.post("/api/textures")
async def create_texture(request: Request):
    window_key.require(request)
    kind = request.headers.get("content-type", "")
    found = re.search(r'boundary="?([^";]+)"?', kind)
    if not kind.lower().startswith("multipart/form-data") or not found:
        raise HTTPException(400, NOT_MULTIPART)
    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > FILE_LIMIT + 1_000_000:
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
        if upload.name is None:
            raise HTTPException(400, "The upload holds no image")
        if upload.size == 0:
            raise HTTPException(400, "The image is empty")
    except BaseException:
        upload.close()
        shutil.rmtree(folder, ignore_errors=True)
        raise
    path = (folder / upload.name).resolve()
    return {"id": entry, "path": str(path), "name": upload.name, "bytes": upload.size}


@router.delete("/api/textures/{entry}")
def delete_texture(entry: str, request: Request):
    window_key.require(request)
    shutil.rmtree(folder_for(entry))
    return {"ok": True}
