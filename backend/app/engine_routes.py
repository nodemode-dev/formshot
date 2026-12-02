import json
from typing import Any

from fastapi import APIRouter, HTTPException, Request, Response
from pydantic import BaseModel, Field
from starlette.concurrency import run_in_threadpool

from app import window_key
from app.engine import EngineError, EngineUnavailable, engine, frame_bytes, mesh_bytes, snapshot_bytes

router = APIRouter()
MESH_KEY_DIGITS = 20


class Call(BaseModel):
    name: str = Field(min_length=1, max_length=120)
    args: dict[str, Any] = Field(default_factory=dict)


async def run(name: str, args: dict):
    try:
        return await run_in_threadpool(engine.dispatch, name, args)
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None


async def body_object(request: Request) -> dict:
    raw = await request.body()
    if not raw.strip():
        return {}
    try:
        body = await request.json()
    except ValueError as error:
        raise HTTPException(400, "Send a JSON object") from error
    if not isinstance(body, dict):
        raise HTTPException(400, "Send a JSON object")
    return body


@router.get("/api/engine/status")
async def status() -> dict:
    return await run_in_threadpool(engine.describe)


@router.get("/api/engine/catalogue")
async def catalogue():
    try:
        return await run_in_threadpool(engine.catalogue)
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None


@router.post("/api/engine/dispatch")
async def dispatch(call: Call, response: Response):
    try:
        result, meta = await run_in_threadpool(engine.dispatch_meta, call.name, call.args)
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None
    if isinstance(meta, dict):
        response.headers["X-Formshot-Meta"] = json.dumps(meta, separators=(",", ":"))
    return result


import base64  # noqa: E402
import binascii  # noqa: E402
import struct  # noqa: E402

MESH_FLAG_UV0 = 1
MESH_FLAG_TANGENTS = 2
MESH_SECTIONS = (("uv0_b64", MESH_FLAG_UV0, 8), ("tangents_b64", MESH_FLAG_TANGENTS, 16))


def mesh_block(reply) -> bytes:
    data = mesh_bytes(reply)
    vertices = struct.unpack_from("<I", data, 8)[0]
    flags, extra = 0, []
    for field, flag, stride in MESH_SECTIONS:
        raw = reply.get(field)
        if not raw:
            continue
        try:
            section = base64.b64decode(raw, validate=True)
        except (binascii.Error, ValueError, TypeError):
            raise EngineError(f"The engine answered scene.mesh_data with {field} that is not base64", 502) from None
        if len(section) != vertices * stride:
            raise EngineError(f"The engine answered scene.mesh_data with {field} of the wrong size", 502)
        flags |= flag
        extra.append(section)
    if not flags:
        return data
    version = struct.unpack_from("<I", data, 4)[0] | (flags << 16)
    return data[:4] + struct.pack("<I", version) + data[8:] + b"".join(extra)


@router.get("/api/engine/mesh/{key}")
async def mesh(key: str, request: Request) -> Response:
    window_key.held_or_ticket(request)
    if not key.isdigit() or len(key) > MESH_KEY_DIGITS:
        raise HTTPException(400, "A mesh key is a decimal number from scene.meshes")
    reply = await run("scene.mesh_data", {"key": key})
    try:
        data = mesh_block(reply)
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None
    return Response(content=data, media_type="application/octet-stream", headers={"Cache-Control": "no-store"})


@router.get("/api/engine/snapshot")
async def snapshot(request: Request) -> Response:
    window_key.held_or_ticket(request)
    reply = await run("file.snapshot", {})
    try:
        data = snapshot_bytes(reply)
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None
    headers = {"Cache-Control": "no-store", "X-Formshot-Content-Revision": str(reply.get("content_revision", ""))}
    return Response(content=data, media_type="application/octet-stream", headers=headers)


import stat
from pathlib import Path

TEXTURE_EMBEDDED = "fshot:"
TEXTURE_LIMIT = 512 << 20
TEXTURE_PATH_CHARS = 4096
TEXTURE_LISTS: dict[str, Any] = {"revision": None, "paths": frozenset()}


async def texture_paths() -> frozenset:
    summary = await run("scene.summary", {})
    revision = summary.get("content_revision") if isinstance(summary, dict) else None
    if revision is not None and TEXTURE_LISTS["revision"] == revision:
        return TEXTURE_LISTS["paths"]
    found: set[str] = set()
    for m in summary.get("materials") or [] if isinstance(summary, dict) else []:
        key = m.get("key") if isinstance(m, dict) else None
        if key is None:
            continue
        program = await run("material.program", {"key": key})
        for t in program.get("textures") or [] if isinstance(program, dict) else []:
            path = t.get("path") if isinstance(t, dict) else None
            if isinstance(path, str) and path and not path.startswith(TEXTURE_EMBEDDED):
                found.add(path)
    paths = frozenset(found)
    if revision is not None:
        TEXTURE_LISTS.update(revision=revision, paths=paths)
    return paths


@router.get("/api/engine/texture")
async def texture(request: Request, path: str = "") -> Response:
    window_key.require(request)
    if not path or len(path) > TEXTURE_PATH_CHARS or path.startswith(TEXTURE_EMBEDDED):
        raise HTTPException(400, "Name a texture file path the current document uses (embedded textures travel in the snapshot)")
    if path not in await texture_paths():
        raise HTTPException(404, "The current document samples no texture at that path")
    file = Path(path)
    try:
        info = await run_in_threadpool(file.stat)
    except OSError:
        raise HTTPException(404, "The texture file is not there any more") from None
    if not stat.S_ISREG(info.st_mode):
        raise HTTPException(404, "The texture path is not a file")
    if info.st_size > TEXTURE_LIMIT:
        raise HTTPException(413, "The texture file is larger than 512 MiB")
    tag = f'"{info.st_size}-{info.st_mtime_ns}"'
    headers = {"Cache-Control": "no-cache", "ETag": tag, "X-Formshot-Texture-Size": str(info.st_size), "X-Formshot-Texture-Mtime": str(info.st_mtime_ns)}
    if request.headers.get("if-none-match") == tag:
        return Response(status_code=304, headers=headers)
    try:
        data = await run_in_threadpool(file.read_bytes)
    except OSError:
        raise HTTPException(404, "The texture file could not be read") from None
    return Response(content=data, media_type="application/octet-stream", headers=headers)


@router.post("/api/render/start")
async def render_start(request: Request):
    return await run("render.start", await body_object(request))


@router.get("/api/render/status")
async def render_status(request: Request):
    return await run("render.status", dict(request.query_params))


@router.get("/api/render/frame")
async def render_frame(request: Request) -> Response:
    reply = await run("render.frame", dict(request.query_params))
    data = frame_bytes(reply)
    if data is None:
        return Response(status_code=204, headers={"Cache-Control": "no-store"})
    return Response(content=data, media_type="image/png", headers={"Cache-Control": "no-store"})


@router.post("/api/render/stop")
async def render_stop(request: Request):
    return await run("render.stop", await body_object(request))
