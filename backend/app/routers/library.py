"""The material library: preset thumbnails from the user cache (rendered by the engine when missing) and the index."""

import asyncio
import os
import re
import sys
import time
from pathlib import Path
from typing import Any

from fastapi import APIRouter, HTTPException, Query, Request, Response
from fastapi.responses import FileResponse
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from app.engine import EngineError, EngineUnavailable, engine
from app.routers.cad import cache_dir

router = APIRouter(prefix="/api/library", tags=["library"])

LIBRARY_ENV = "FORMSHOT_LIBRARY"
PRODUCT = "FormShot"
MIN_SIZE, MAX_SIZE, DEFAULT_SIZE = 64, 512, 128
WAIT = 60.0
POLL = 0.15
HASH = re.compile(r"^[0-9a-f]{64}$")
IMMUTABLE = "public, max-age=31536000, immutable"
REVALIDATE = "no-cache"
BUSY = ("queued", "rendering")


def bundled_library() -> Path | None:
    exe = Path(sys.executable).resolve().parent
    places = [exe.parent / "Resources" / "library", exe / "library", exe / "resources" / "library",
              exe.parent / "lib" / PRODUCT / "library", exe.parent / "lib" / PRODUCT.lower() / "library"]
    appdir = os.environ.get("APPDIR", "").strip()
    if appdir:
        places.append(Path(appdir) / "usr" / "lib" / PRODUCT / "library")
    places.append(Path("/usr/lib") / PRODUCT / "library")
    return next((p for p in places if (p / "materials" / "index.json").is_file()), None)


def point_engine_at_bundle() -> None:
    if os.environ.get(LIBRARY_ENV, "").strip() or not getattr(sys, "frozen", False):
        return
    found = bundled_library()
    if found is not None:
        os.environ[LIBRARY_ENV] = str(found)


point_engine_at_bundle()


def thumbs_dir() -> Path:
    return cache_dir() / "formshot" / "library" / "thumbs"


class Batch(BaseModel):
    ids: list[str] = Field(min_length=1, max_length=512)
    size: int = Field(DEFAULT_SIZE, ge=MIN_SIZE, le=MAX_SIZE)


async def call(name: str, args: dict[str, Any]):
    try:
        return await run_in_threadpool(engine.dispatch, name, args)
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        status = 404 if error.status == 422 and str(error).startswith(("no preset", "no user preset")) else error.status
        raise HTTPException(status, str(error)) from None


def etag(sha: str, size: int) -> str:
    return f'"{sha}-{size}"'


def picture(path: Path, sha: str, size: int, request: Request, cache: str) -> Response:
    tag = etag(sha, size)
    headers = {"ETag": tag, "Cache-Control": cache}
    if tag in [t.strip() for t in request.headers.get("if-none-match", "").split(",")]:
        return Response(status_code=304, headers=headers)
    return FileResponse(path, media_type="image/png", headers=headers)


@router.get("/thumbnail/{preset:path}")
async def thumbnail(preset: str, request: Request, size: int = Query(DEFAULT_SIZE, ge=MIN_SIZE, le=MAX_SIZE),
                    h: str = Query("", max_length=64)) -> Response:
    wanted = h.lower()
    if wanted and not HASH.match(wanted):
        raise HTTPException(400, "h is the preset's SHA-256 in hex, as library.list gives it")
    if wanted:
        cached = thumbs_dir() / f"{wanted}-{size}.png"
        if cached.is_file():
            return picture(cached, wanted, size, request, IMMUTABLE)
    deadline = time.monotonic() + WAIT
    reply = await call("library.thumbnail", {"id": preset, "size": size})
    while isinstance(reply, dict) and reply.get("state") in BUSY and time.monotonic() < deadline:
        await asyncio.sleep(POLL)
        reply = await call("library.thumbnail", {"id": preset, "size": size})
    if not isinstance(reply, dict):
        raise HTTPException(502, "The engine answered library.thumbnail without a thumbnail")
    state = reply.get("state")
    if state in BUSY:
        raise HTTPException(503, "The thumbnail is still being rendered", headers={"Retry-After": "2"})
    if state != "ready":
        raise HTTPException(500, f"The thumbnail could not be rendered: {reply.get('error') or 'unknown reason'}")
    sha = str(reply.get("sha256") or "")
    path = Path(str(reply.get("path") or ""))
    if not path.is_file():
        raise HTTPException(500, "The engine reported a thumbnail that is not in the cache")
    return picture(path, sha, size, request, IMMUTABLE if wanted == sha else REVALIDATE)


@router.get("/index")
async def index(category: str = Query("", max_length=40), query: str = Query("", max_length=200),
                shelf: str = Query("all", max_length=20)):
    args: dict[str, Any] = {"shelf": shelf}
    if category:
        args["category"] = category
    if query:
        args["query"] = query
    return await call("library.list", args)


@router.post("/thumbnails")
async def thumbnails(batch: Batch):
    return await call("library.thumbnails", {"ids": batch.ids, "size": batch.size})
