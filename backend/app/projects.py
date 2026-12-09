import errno
import sys

from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import FileResponse

from app import project_library as library

router = APIRouter()


BLOCKED = (errno.EPERM, errno.EACCES)
MAC_PRIVACY = ("macOS keeps FormShot out of that folder: in System Settings > Privacy & Security > Files & Folders, turn on the "
               "folder for FormShot, then quit and reopen FormShot; or choose another Projects folder in Preferences > General.")
OTHER_PRIVACY = "FormShot may not write there: give it write access to that folder, or choose another Projects folder in Preferences > General."


def blocked_hint(error: OSError) -> str:
    if error.errno not in BLOCKED:
        return ""
    return " " + (MAC_PRIVACY if sys.platform == "darwin" else OTHER_PRIVACY)


def guarded(call, *args):
    try:
        return call(*args)
    except library.LibraryError as error:
        raise HTTPException(error.status, error.detail) from error
    except OSError as error:
        raise HTTPException(500, f"The project library in {library.PROJECTS} could not be changed: {error.strerror or error}.{blocked_hint(error)}") from error


async def body_object(request: Request) -> dict:
    try:
        body = await request.json()
    except ValueError as error:
        raise HTTPException(400, "Send a JSON object") from error
    if not isinstance(body, dict):
        raise HTTPException(400, "Send a JSON object")
    return body


async def receive(request: Request, partial, limit: int, too_big: str) -> int:
    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > limit:
        raise HTTPException(400, too_big)
    if not library.inside(partial):
        raise HTTPException(400, library.OUTSIDE)
    size = 0
    with partial.open("wb") as handle:
        async for chunk in request.stream():
            size += len(chunk)
            if size > limit:
                raise HTTPException(400, too_big)
            handle.write(chunk)
    return size


@router.get("/api/project-library")
def library_state():
    return {"counts": guarded(library.counts), "settings": guarded(library.read_settings)}


@router.post("/api/project-library/settings")
async def save_settings(request: Request):
    return guarded(library.write_settings, await body_object(request))


@router.get("/api/project-templates")
def list_templates():
    builtin = [{**t, "source": "builtin"} for t in library.TEMPLATES]
    return {"categories": library.TEMPLATE_CATEGORIES, "templates": builtin + [{**t, "source": "demo"} for t in library.demos()], "default": library.DEFAULT_TEMPLATE}


@router.get("/api/project-templates/demo/{demo}/thumb")
def demo_thumb(demo: str):
    return FileResponse(guarded(library.demo_thumb, demo), media_type="image/webp", headers={"Cache-Control": "no-cache"})


@router.get("/api/projects")
def list_projects(detail: int = 1):
    found = guarded(library.list_projects)
    return {"projects": found if detail else [p["id"] for p in found], "folder": str(library.PROJECTS)}


@router.post("/api/projects")
async def create_project(request: Request):
    body = await body_object(request)
    title = body.get("title") if isinstance(body.get("title"), str) else None
    template = body.get("template") if isinstance(body.get("template"), str) else None
    mesh = body.get("mesh") if isinstance(body.get("mesh"), str) else None
    return guarded(library.create, title, template, mesh)


@router.get("/api/projects/trash")
def list_trash():
    return {"projects": guarded(library.list_trash)}


@router.delete("/api/projects/trash")
def empty_trash():
    return {"ok": True, "removed": guarded(library.empty_trash)}


@router.post("/api/projects/trash/{entry}/restore")
def restore_project(entry: str):
    return guarded(library.restore, entry)


@router.delete("/api/projects/trash/{entry}")
def purge_project(entry: str):
    guarded(library.purge, entry)
    return {"ok": True}


@router.get("/api/projects/{name}")
def read_project(name: str):
    path = guarded(library.project_dir, name)
    return guarded(library.summary, path)


@router.delete("/api/projects/{name}")
def trash_project(name: str):
    return guarded(library.move_to_trash, name)


@router.post("/api/projects/{name}/duplicate")
def duplicate_project(name: str):
    return guarded(library.duplicate, name)


@router.put("/api/projects/{name}/info")
async def put_info(name: str, request: Request):
    return guarded(library.put_info, name, await body_object(request))


@router.post("/api/projects/{name}/opened")
def mark_opened(name: str):
    return guarded(library.mark_opened, name)


@router.put("/api/projects/{name}/thumb")
async def put_thumb(name: str, request: Request):
    declared = request.headers.get("content-length", "")
    if declared.isdigit() and int(declared) > library.THUMB_LIMIT:
        raise HTTPException(400, "A preview is an image of at most 2 MB")
    data = bytearray()
    async for chunk in request.stream():
        data.extend(chunk)
        if len(data) > library.THUMB_LIMIT:
            raise HTTPException(400, "A preview is an image of at most 2 MB")
    guarded(library.put_thumb, name, bytes(data))
    return {"ok": True}


@router.get("/api/projects/{name}/thumb")
def get_thumb(name: str):
    file, kind = guarded(library.thumb, name)
    return FileResponse(file, media_type=kind, headers={"Cache-Control": "no-cache"})


@router.put("/api/projects/{name}/file")
async def put_project_file(name: str, request: Request):
    path, target = guarded(library.project_target, name)
    partial = target.with_name(f"{target.name}.part")
    try:
        if await receive(request, partial, library.PROJECT_LIMIT, "The project is larger than 4 GB") == 0:
            raise HTTPException(400, "The project file is empty")
        return guarded(library.finish_project, path, target, partial)
    finally:
        partial.unlink(missing_ok=True)


@router.get("/api/projects/{name}/file")
def get_project_file(name: str):
    file = guarded(library.project_file, name)
    return FileResponse(file, media_type="application/octet-stream", headers={"Cache-Control": "no-store"})


@router.put("/api/projects/{name}/mesh")
async def put_mesh(name: str, request: Request, file: str = ""):
    path, target, original = guarded(library.mesh_target, name, file)
    partial = target.with_name(f"{target.name}.part")
    try:
        if await receive(request, partial, library.MESH_LIMIT, "The model is larger than 1 GB") == 0:
            raise HTTPException(400, "The model file is empty")
        return guarded(library.finish_mesh, path, target, partial, original)
    finally:
        partial.unlink(missing_ok=True)


@router.get("/api/projects/{name}/mesh")
def get_mesh(name: str):
    file, original = guarded(library.mesh, name)
    return FileResponse(file, media_type="application/octet-stream", headers={"X-Mesh-Name": original.encode("ascii", "replace").decode("ascii")})
