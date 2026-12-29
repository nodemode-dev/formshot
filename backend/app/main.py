import asyncio
import logging
import mimetypes
import uuid
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request, WebSocket, WebSocketDisconnect
from fastapi.responses import FileResponse, JSONResponse
from starlette.concurrency import run_in_threadpool

from app import __version__, agent_key, engine_routes, keys, notices, plugins, projects, scripting, settings, window_key
from app.agent import agent_programs, consent, paths
from app.agent import config as agent_config
from app.agent import router as agent_router
from app.engine import EngineError, EngineUnavailable, engine
from app.local_guard import LocalGuard
from app.routers import cad, denoise, exchange, handoff, imports, library, mcp, output, packs, patina, textures, video

mimetypes.add_type("text/javascript", ".js")
mimetypes.add_type("text/javascript", ".mjs")
mimetypes.add_type("text/css", ".css")

NAME = "formshot"
VERSION = __version__
LOCAL_HOSTS = {"127.0.0.1", "::1", "localhost", "testclient"}
AGENT_HEADER = "x-formshot-agent"
AGENT_PATHS = ("/api/agent", "/mcp")
WINDOW = "window"


@asynccontextmanager
async def lifespan(app):
    async with agent_router.lifespan(app), scripting.lifespan(app), plugins.lifespan(app):
        try:
            await run_in_threadpool(keys.ensure)
        except keys.SecretsError as error:
            logging.getLogger("formshot").error("keys cannot be used: %s", error)
        agent_key.issue(agent_config.data_dir())
        window_key.restore(agent_config.data_dir())
        window_key.announce(agent_config.env("WINDOW_URL") or f"http://127.0.0.1:{agent_config.port()}")
        try:
            yield
        finally:
            agent_key.withdraw()
            await run_in_threadpool(engine.close)


app = FastAPI(title="FormShot service", version=VERSION, lifespan=lifespan)
app.include_router(agent_router.router)
app.include_router(engine_routes.router)
app.include_router(projects.router)
app.include_router(settings.router)
app.include_router(window_key.router)
app.include_router(notices.router)
app.include_router(mcp.router)
app.include_router(imports.router)
app.include_router(cad.router)
app.include_router(handoff.router)
app.include_router(library.router)
app.include_router(packs.router)
app.include_router(patina.router)
app.include_router(textures.router)
app.include_router(denoise.router)
app.include_router(output.router)
app.include_router(video.router)
app.include_router(exchange.router)
app.include_router(scripting.router)
app.include_router(plugins.router)


@app.middleware("http")
async def local_only(request: Request, call_next):
    if request.client and request.client.host not in LOCAL_HOSTS:
        return JSONResponse({"detail": "FormShot only answers this computer"}, status_code=403)
    if agent_programs.TOKEN_HEADER in request.headers and request.url.path not in AGENT_PATHS:
        return JSONResponse({"detail": "This route belongs to the FormShot window; an agent tab's token is not accepted here."}, status_code=403)
    return await call_next(request)


app.add_middleware(window_key.WindowKeyGuard)
app.add_middleware(LocalGuard, origins=agent_config.window_origins())


class Relay:
    def __init__(self) -> None:
        self.socket: WebSocket | None = None
        self.pending: dict[str, asyncio.Future] = {}

    async def send(self, command: str, args: dict, timeout: float) -> dict:
        if self.socket is None:
            raise HTTPException(409, "No FormShot window is linked. Open FormShot and turn on Agent link in the top bar.")
        key = uuid.uuid4().hex
        future = asyncio.get_running_loop().create_future()
        self.pending[key] = future
        try:
            await self.socket.send_json({"id": key, "command": command, "args": args})
            reply = await asyncio.wait_for(future, timeout)
        except asyncio.TimeoutError as error:
            raise HTTPException(504, f"The window did not answer {command} within {timeout:.0f} s") from error
        finally:
            self.pending.pop(key, None)
        if not reply.get("ok"):
            raise HTTPException(422, reply.get("error", "The window refused the command"))
        return reply.get("result", {})


relay = Relay()


@app.websocket("/api/live")
async def live(socket: WebSocket):
    host = socket.client.host if socket.client else ""
    if host not in LOCAL_HOSTS or agent_programs.TOKEN_HEADER in socket.headers:
        await socket.close(code=1008)
        return
    await socket.accept()
    if not await window_key.socket_admitted(socket):
        await socket.close(code=4403)
        return
    if relay.socket is not None:
        try:
            await relay.socket.close(code=1000)
        except RuntimeError:
            pass
    relay.socket = socket
    try:
        while True:
            message = await socket.receive_json()
            future = relay.pending.get(message.get("id", ""))
            if future and not future.done():
                future.set_result(message)
    except WebSocketDisconnect:
        pass
    finally:
        if relay.socket is socket:
            relay.socket = None


@app.post("/api/agent")
async def agent(request: Request):
    tab = request.headers.get(agent_programs.TOKEN_HEADER)
    if tab is not None and not agent_programs.valid(tab):
        raise HTTPException(403, agent_programs.CLOSED_REPLY)
    try:
        body = await request.json()
    except ValueError as error:
        raise HTTPException(400, "Send a JSON object") from error
    if not isinstance(body, dict):
        raise HTTPException(400, "Send a JSON object")
    command = body.get("command")
    if not isinstance(command, str) or not command:
        raise HTTPException(400, "Body needs a command name")
    args = body.get("args") or {}
    if not isinstance(args, dict):
        raise HTTPException(400, "args must be an object")
    try:
        timeout = max(1.0, min(float(body.get("timeout", 60)), 3600.0))
    except (TypeError, ValueError):
        raise HTTPException(400, "timeout is a number of seconds") from None
    target = body.get("target") or "engine"
    who = str(request.headers.get(AGENT_HEADER) or body.get("agent") or "")
    if target != WINDOW:
        args, refusal = await consent.outside(who, command, args, tab is not None)
    elif consent.blocked():
        refusal = consent.BLOCKED
    else:
        refusal = None if tab is not None else await consent.permit(who, f"run {command} in FormShot")
    if refusal:
        raise HTTPException(403, refusal)
    if target == WINDOW:
        return {"command": command, "result": await relay.send(command, args, timeout)}
    try:
        result = await run_in_threadpool(engine.dispatch_outside, command, args, "agent")
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None
    return {"command": command, "result": result}


@app.get("/api/health")
def health():
    return {"ok": True, "name": NAME, "version": VERSION, "data": str(agent_config.data_dir()), "projects": str(agent_config.projects_dir()),
            "window_linked": relay.socket is not None, "contract": agent_programs.CONTRACT, "headless": paths.headless()}


STATIC = Path(agent_config.env("STATIC") or agent_config.env("DIST") or agent_config.REPO_DIR / "frontend" / "dist").expanduser()


@app.get("/{path:path}", include_in_schema=False)
def frontend_files(path: str):
    if paths.headless() or path.startswith("api/") or not (STATIC / "index.html").is_file():
        raise HTTPException(404, "Not found")
    target = (STATIC / path).resolve()
    if path and target.is_file() and STATIC.resolve() in target.parents:
        return FileResponse(target)
    return FileResponse(STATIC / "index.html")
