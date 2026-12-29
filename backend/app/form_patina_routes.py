"""The /api/patina routes, the same in every Form app that has FormMaterials.

A family file: the same bytes in FormSurface, FormSculpt, FormShot and FormCraft. The app gives its own guard, its own
sentence for systems without FormMaterials and its own event stream to `make_router`."""

from __future__ import annotations

import asyncio
import importlib
from typing import Annotated, Callable

from fastapi import APIRouter, Body, HTTPException, Query, Request
from fastapi.responses import FileResponse, JSONResponse
from starlette.concurrency import run_in_threadpool

patina = importlib.import_module((__package__ + "." if __package__ else "") + "form_patina")

Text = Annotated[str | None, Body()]
Name = Annotated[str, Body(max_length=120)]


async def _gone(request: Request) -> None:
    while (await request.receive())["type"] != "http.disconnect":
        continue


async def _long(request: Request, work: Callable, *args):
    """A drawing or a build: it stops when the window that asked for it goes away."""
    asked = object()

    def run():
        patina.OWNER.set(asked)
        return work(*args)

    task, gone = asyncio.ensure_future(_answer(run)), asyncio.ensure_future(_gone(request))
    try:
        await asyncio.wait({task, gone}, return_when=asyncio.FIRST_COMPLETED)
        while not task.done():
            await run_in_threadpool(patina.cancel, asked)
            await asyncio.wait({task}, timeout=1.0)
        return task.result()
    except asyncio.CancelledError:
        patina.cancel(asked)
        raise
    finally:
        gone.cancel()


async def _answer(work: Callable, *args, **named):
    try:
        return await run_in_threadpool(work, *args, **named)
    except patina.PatinaError as error:
        return JSONResponse({"detail": str(error), "diagnostics": error.diagnostics}, status_code=error.code)


def make_router(guard: Callable[[Request], None], unavailable: Callable[[], str] = lambda: "", publish: Callable[[dict], None] = lambda job: None) -> APIRouter:
    router = APIRouter(prefix="/api/patina", tags=["patina"])

    def allowed(request: Request) -> None:
        guard(request)
        reason = unavailable()
        if reason:
            raise HTTPException(409, reason)

    @router.get("/status")
    async def status() -> dict:
        reason = unavailable()
        now = await run_in_threadpool(patina.status)
        return {**now, "supported": False, "reason": reason} if reason else now

    @router.post("/install")
    async def install(request: Request):
        allowed(request)
        return await _answer(patina.start_install, publish)

    @router.post("/remove")
    async def remove(request: Request):
        allowed(request)
        await _answer(patina.cancel)
        done = await _answer(patina.remove)
        return done if isinstance(done, JSONResponse) else patina.status()

    @router.post("/stop")
    async def stop(request: Request) -> dict:
        allowed(request)
        return {"stopped": await run_in_threadpool(patina.cancel)}

    @router.get("/recipes")
    async def recipes() -> dict:
        if unavailable():
            return {"recipes": [], "kinds": [], "shapes": []}
        return {"recipes": await run_in_threadpool(patina.recipes), "kinds": await run_in_threadpool(patina.kinds), "shapes": await run_in_threadpool(patina.shapes)}

    @router.get("/recipe")
    async def recipe(id: str = Query(max_length=120)):
        return await _answer(patina.read_recipe, id)

    @router.get("/picture")
    async def picture(id: str = Query(max_length=120)):
        found = await _answer(patina.picture, id)
        return found if isinstance(found, JSONResponse) else FileResponse(found, media_type="image/webp" if found.suffix == ".webp" else "image/png", headers={"cache-control": "no-cache"})

    @router.get("/made/{key}/{name}")
    async def made(key: str, name: str):
        found = await _answer(patina.made_file, key, name)
        kind = {"png": "image/png", "json": "application/json", "glb": "model/gltf-binary"}[name.rsplit(".", 1)[-1]] if not isinstance(found, JSONResponse) else ""
        return found if isinstance(found, JSONResponse) else FileResponse(found, media_type=kind, headers={"cache-control": "private, max-age=31536000, immutable"})

    @router.post("/save")
    async def save(request: Request, name: Name, text: Annotated[str, Body()], id: Text = None):
        allowed(request)
        return await _answer(patina.save_recipe, name, text, id)

    @router.post("/rename")
    async def rename(request: Request, id: Annotated[str, Body(max_length=120)], name: Name):
        allowed(request)
        return await _answer(patina.rename_recipe, id, name)

    @router.get("/share")
    async def share(id: str = Query(max_length=120)):
        return await _answer(patina.share_recipe, id)

    @router.post("/take")
    async def take(request: Request, data: Annotated[str, Body(max_length=4_000_000)], name: Name):
        allowed(request)
        return await _answer(patina.take_recipe, data, name)

    @router.post("/delete")
    async def delete(request: Request, id: Annotated[str, Body(embed=True, max_length=120)]):
        allowed(request)
        done = await _answer(patina.delete_recipe, id)
        return done if isinstance(done, JSONResponse) else {"deleted": id}

    @router.post("/check")
    async def check(request: Request, id: Text = None, text: Text = None):
        allowed(request)
        return await _answer(patina.check, id, text)

    @router.post("/preview")
    async def preview(request: Request, id: Text = None, text: Text = None, sheet: Annotated[bool, Body()] = False):
        allowed(request)
        return await _long(request, patina.preview, id, text, sheet)

    @router.post("/render")
    async def render(request: Request, id: Text = None, text: Text = None, name: Text = None, size: Annotated[int, Body()] = 2048):
        allowed(request)
        return await _long(request, patina.make, id, text, name, size)

    @router.post("/remake")
    async def remake(request: Request, kind: str = Query(max_length=60), name: str = Query(max_length=120)):
        allowed(request)
        data = bytearray()
        async for block in request.stream():
            data.extend(block)
            if len(data) > patina.PICTURE_LIMIT:
                raise HTTPException(413, "Choose a PNG or JPEG picture of at most 64 MB.")
        return await _long(request, patina.remake, kind, name, bytes(data))

    @router.post("/compare")
    async def compare(request: Request, id: Annotated[str, Body(embed=True, max_length=120)]):
        allowed(request)
        return await _long(request, patina.compare, id)

    @router.post("/shape")
    async def shape(request: Request, id: Annotated[str, Body(max_length=60)], wear: Annotated[float, Body()] = 0.0):
        allowed(request)
        return await _long(request, patina.build_shape, id, wear)

    return router
