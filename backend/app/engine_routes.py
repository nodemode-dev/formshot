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


@router.get("/api/engine/mesh/{key}")
async def mesh(key: str, request: Request) -> Response:
    window_key.held_or_ticket(request)
    if not key.isdigit() or len(key) > MESH_KEY_DIGITS:
        raise HTTPException(400, "A mesh key is a decimal number from scene.meshes")
    reply = await run("scene.mesh_data", {"key": key})
    try:
        data = mesh_bytes(reply)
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
